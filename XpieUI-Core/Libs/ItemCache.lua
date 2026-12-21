-- ItemCache: item names arrive from the server after a request. One listener for the family.
--   ItemCache:Name(itemID)            the name, or nil (and the server is asked for it)
--   ItemCache:Name(itemID, callback)  also calls callback(name, itemID) once it arrives
--                                     (at once if it's already cached)
--   addon:On("core.ITEMS_LOADED", fn) fn(addon, itemIDs): items that arrived, batched to one
--                                     message per 0.2 s, for windows that redraw when names land
local BATCH_DELAY = 0.2

local ItemCache = { waiting = {} }  -- itemID -> list of callbacks
local arrived, queued = {}, false

function ItemCache:Name(itemID, callback)
	local name = C_Item.GetItemNameByID(itemID)
	if name then
		if callback then
			callback(name, itemID)
		end
		return name
	end
	if callback then
		self.waiting[itemID] = self.waiting[itemID] or {}
		table.insert(self.waiting[itemID], callback)
	end
	C_Item.RequestLoadItemDataByID(itemID)
	return nil
end

local function Flush()
	queued = false
	local list = {}
	for itemID in pairs(arrived) do
		list[#list + 1] = itemID
	end
	arrived = {}
	table.sort(list)
	XpieUI:FireFamily("core.ITEMS_LOADED", list)
end

function ItemCache:OnItemInfo(itemID, success)
	local callbacks = self.waiting[itemID]
	if callbacks and success then
		self.waiting[itemID] = nil
		local name = C_Item.GetItemNameByID(itemID)
		for _, callback in ipairs(callbacks) do
			callback(name, itemID)
		end
	end
	arrived[itemID] = true
	if not queued then
		queued = true
		C_Timer.After(BATCH_DELAY, Flush)
	end
end

-- C_Item.RequestLoadItemDataByID answers with ITEM_DATA_LOAD_RESULT (Blizzard's AsyncCallbackSystem
-- pairs the two, Blizzard_ObjectAPI 12.1.7); GET_ITEM_INFO_RECEIVED comes from other lookups such as
-- GetItemInfo. On a fresh client start the names asked for here arrive as ITEM_DATA_LOAD_RESULT (seen
-- in game by Fishing For Fun); after /reload they're cached and no event comes.
local frame = CreateFrame("Frame")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
frame:SetScript("OnEvent", function(_, _, itemID, success)
	ItemCache:OnItemInfo(itemID, success)
end)

XpieUI:RegisterLib("ItemCache", 1, ItemCache)
