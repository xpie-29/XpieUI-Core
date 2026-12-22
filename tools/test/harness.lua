-- Fake WoW API for running XpieUI addons outside the game. Lives in XpieUI-Core so every addon
-- tests against the same fakes: a fix to a fake helps the whole family.
--
-- Usage (from any XpieUI repo; core-path.lua finds Core):
--   local H = dofile(core .. "/tools/test/harness.lua")
--   H.Load({ { dir = "XpieUI-FishingForFun" }, { dir = "XpieUI-FishingForFun-Classic" } })
-- H.Load loads XpieUI-Core first, then each addon's TOC files in order, sending each its
-- ADDON_LOADED right after its files like the game, then PLAYER_LOGIN and PLAYER_ENTERING_WORLD.
-- Saved variables (globals) survive a reload, so calling H.Load again is a /reload.
--
-- Addon test files can extend H (fake frames of their own, helpers): see H.frameHooks.
local H = {
	clock = 1000000, gtime = 0,
	bindings = {}, timers = {}, tickers = {}, frames = {},
	chat = {}, logText = nil,
	-- H.frameHooks[frameName] = function(frame, shown): called when a named frame shows or hides
	frameHooks = {},
	mv = { swim = false, fly = false },
	pos = { y = 0, x = 0, instance = 0 },
	cvars = { SoftTargetInteract = "1", SoftTargetInteractRange = "10" },
	map = 37,          -- C_Map.GetBestMapForUnit("player")
	lootItem = 6303,   -- item in loot slot 1 (slot 2 is coins)
	lootQty = 1,
	enchants = {},     -- [inventorySlot] = TemporaryItemEnchantInfo
	skills = {},       -- [skillLineID] = ProfessionInfo
}
H.FISHING_TOOL_SLOT = 28

-- Fake client item data: [itemID] = { classID, subclassID }.
-- 6303 Raw Slitherskin Mackerel and 6291 Raw Brilliant Smallfish are cooking trade goods
-- (and in the Classic pack); 45198 Weeds is junk; 41812 Barrelhead Goby is a fish no
-- loaded pack knows.
H.itemClass = { [6303] = { 7, 8 }, [6291] = { 7, 8 }, [45198] = { 15, 0 }, [41812] = { 7, 8 }, [2589] = { 7, 5 } }

-- Fake maps: 469 New Tinkertown (micro) sits in 27 Dun Morogh (zone) in 13 Eastern Kingdoms.
-- 947 Azeroth (world) holds the continents 13 Eastern Kingdoms, 12 Kalimdor and 948 The Maelstrom (207 Deepholm).
H.maps = {
	[947] = { mapType = 1, parentMapID = 946, name = "Azeroth" },
	[13] = { mapType = 2, parentMapID = 947, name = "Eastern Kingdoms" },
	[12] = { mapType = 2, parentMapID = 947, name = "Kalimdor" },
	[948] = { mapType = 2, parentMapID = 947, name = "The Maelstrom" },
	[207] = { mapType = 3, parentMapID = 948, name = "Deepholm" },
	[1] = { mapType = 3, parentMapID = 12, name = "Durotar" },
	[27] = { mapType = 3, parentMapID = 13, name = "Dun Morogh" },
	[469] = { mapType = 5, parentMapID = 27, name = "New Tinkertown" },
	[37] = { mapType = 3, parentMapID = 13, name = "Elwynn Forest" },
	[48] = { mapType = 3, parentMapID = 13, name = "Loch Modan" },
}

local function noop() end
-- Child fields addon code sets on its frames: nil until set (every other key is a no-op method).
local CHILD_FIELDS = {}
for _, k in ipairs({ "Name", "Left", "Right", "Middle", "Inset", "Icon", "Border", "Glow", "Highlight", "Selected",
	"Sub", "Background", "Hover", "Count", "Status", "Text", "Stripe", "Bar", "resizeButton", "Extra", "searchBox", "filter",
	"ExpansionDropdownButton", "ShowSkillLine", "Update", "xuiHeader", "xuiLeaf", "Label", "Right", "Lit", "node",
	"treeNode", "customClickHandler", "collapsedShown", "xuiRow", "element", "fontString" }) do
	CHILD_FIELDS[k] = true
end
local function NewFrame(_, name, parent, template)
	local f = { events = {}, scripts = {}, shown = true, name = name, parent = parent or false, level = 1 }
	function f:GetParent() return self.parent or nil end
	function f:SetFrameStrata(strata) self.strata = strata end
	function f:GetFrameStrata() return rawget(self, "strata") or "MEDIUM" end
	function f:SetFrameLevel(n) self.level = n end
	function f:RegisterEvent(e) self.events[e] = true end
	f.RegisterUnitEvent = f.RegisterEvent
	function f:UnregisterEvent(e) self.events[e] = nil end
	function f:SetScript(k, fn) self.scripts[k] = fn end
	f.hooks = {}
	-- As in game, every hook runs, in the order they were added.
	function f:HookScript(k, fn)
		local previous = self.hooks[k]
		self.hooks[k] = previous and function(...) previous(...); fn(...) end or fn
	end
	f.attrs = {}
	function f:SetAttribute(k, v) self.attrs[k] = v end
	function f:GetAttribute(k) return self.attrs[k] end
	function f:GetName() return name end
	function f:Show()
		self.shown = true
		if name and H.frameHooks[name] then H.frameHooks[name](self, true) end
		if self.scripts.OnShow then self.scripts.OnShow(self) end
	end
	function f:Hide()
		self.shown = false
		if name and H.frameHooks[name] then H.frameHooks[name](self, false) end
		if self.scripts.OnHide then self.scripts.OnHide(self) end
		if self.hooks.OnHide then self.hooks.OnHide(self) end
	end
	function f:IsShown() return self.shown end
	-- As in game: OnShow / OnHide run only when it actually changes.
	function f:SetShown(v)
		if v and not self.shown then self:Show() elseif not v and self.shown ~= false then self:Hide() end
	end
	function f:IsVisible() return self.shown end
	-- Check buttons: .checked, set by SetChecked or by a test before calling OnClick.
	function f:SetChecked(v) self.checked = v end
	function f:GetChecked() return self.checked == true end
	function f:CreateFontString()
		local fs = {}
		function fs:SetText(t) self.text = t; H.logText = t end
		function fs:GetText() return self.text end
		function fs:SetFontObject(o) self.fontObject = o end
		function fs:GetFontObject() return self.fontObject end
		function fs:GetStringHeight() return 100 end
		-- fs.points[point] = { relativeTo, relativePoint }
		fs.points = {}
		function fs:SetPoint(point, rel, relPoint) self.points[point] = { rel, relPoint } end
		function fs:ClearAllPoints() self.points = {} end
		function fs:SetJustifyH(j) self.justify = j end
		function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
		function fs:SetShown(v) self.shown = v and true or false end
		function fs:Show() self.shown = true end
		function fs:Hide() self.shown = false end
		return setmetatable(fs, { __index = function() return noop end })
	end
	-- Textures answer any call except text ones, so a texture used as a font string errors like in game.
	-- tex.atlas, tex.shown (nil until shown or hidden) and tex.blend are what it was last given.
	-- tex.layer, tex.sublevel: the draw layer and sublevel it was created in.
	function f:CreateTexture(_, layer, _, sublevel)
		local tex = { isTexture = true, layer = layer, sublevel = sublevel or 0 }
		function tex:SetAtlas(atlas) self.atlas = atlas end
		function tex:Show() self.shown = true end
		function tex:Hide() self.shown = false end
		function tex:SetShown(v) self.shown = v and true or false end
		function tex:IsShown() return self.shown ~= false end
		function tex:SetBlendMode(mode) self.blend = mode end
		function tex:SetTexture(file) self.file = file; self.atlas = nil end
		function tex:SetTexCoord(l, r, t, b) self.texCoord = { l, r, t, b } end
		function tex:SetSize(w, h) self.width, self.height = w, h end
		-- tex.anchor: the last SetPoint, { point, relativeTo, relativePoint, x, y }.
		function tex:SetPoint(point, rel, relPoint, x, y) self.anchor = { point, rel, relPoint, x, y } end
		function tex:ClearAllPoints() self.anchor = nil end
		return setmetatable(tex, { __index = function(_, k)
			if k == "SetText" or k == "SetFontObject" then return nil end
			return noop
		end })
	end
	-- Buttons: f.fontString (SetFontString), its text (SetText), f.normalFont and f.highlightFont.
	function f:SetFontString(fs) self.fontString = fs end
	function f:SetText(t)
		self.buttonText = t
		if rawget(self, "fontString") then self.fontString:SetText(t) end
	end
	function f:SetNormalFontObject(o) self.normalFont = o end
	function f:SetHighlightFontObject(o) self.highlightFont = o end
	function f:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
	function f:GetFrameLevel() return self.level end
	function f:GetWidth() return 300 end
	function f:GetHeight() return 400 end
	if template == "ButtonFrameTemplate" then
		f.Inset = NewFrame()
		local border = NewFrame(nil, nil, f)
		border.level = 510
		f.CloseButton = NewFrame(nil, nil, border)
		f.CloseButton.level = 512
	end
	f.template = template
	function f:SetupMenu(fn) self.menu = fn end
	-- Blizzard's profession skill bar: H.rankBarInfo is the last profession info it showed.
	if template == "ProfessionsRankBarTemplate" then
		function f:Update(info) H.rankBarInfo = info end
		f.ExpansionDropdownButton = NewFrame()
	end
	-- A scroll box list: ScrollToElementData(elementData, alignment, offset, noInterpolation) as in 12.1.7, whose offset
	-- must be a number (the game does arithmetic on it). f.scrolledTo is the last element data scrolled to.
	if template == "WowScrollBoxList" then
		function f:ScrollToElementData(data, alignment, offset, noInterpolation)
			assert(offset == nil or type(offset) == "number",
				"ScrollBox.lua:850: attempt to perform arithmetic on local 'offset' (a " .. type(offset) .. " value)")
			self.scrolledTo = data
		end
	end
	-- The game's list header (ListHeaderVisualTemplate, ListTemplates.xml): its title and collapse button.
	-- f.titleColors[hovered] and f.collapsedShown are what it shows.
	if template == "ListHeaderVisualTemplate" then
		f.ButtonText = f:CreateFontString()
		f.CollapseButton = NewFrame(nil, nil, f)
		f.titleColors = {}
		function f:SetHeaderText(text) self.ButtonText:SetText(text) end
		function f:SetTitleColor(hovered, color) self.titleColors[hovered] = color end
		function f:UpdateCollapsedState(collapsed) self.collapsedShown = collapsed end
	end
	H.frames[#H.frames + 1] = f
	if name then _G[name] = f end -- named frames are globals, as in game
	-- Child fields addon code sets itself (and Inset, which only ButtonFrameTemplate has) start out nil.
	return setmetatable(f, { __index = function(_, k)
		if CHILD_FIELDS[k] then return nil end
		return noop
	end })
end

_G.CreateFrame = NewFrame
_G.UIParent = {}
_G.time = function() return H.clock end
_G.GetTime = function() return H.gtime end
_G.C_AddOns = { GetAddOnMetadata = function() return "@project-version@" end,
	-- H.loadedOnDemand: the Blizzard addons asked for, in order.
	LoadAddOn = function(name) table.insert(H.loadedOnDemand, name); return true end }
H.loadedOnDemand = {}
_G.C_Spell = { GetSpellName = function(id) return (id == 131474 or id == 131476 or id == 999) and "Fishing" or "Other" end }
_G.C_Map = {
	GetBestMapForUnit = function() return H.map end,
	GetMapInfo = function(id)
		local m = H.maps[id]
		return m and { mapID = id, mapType = m.mapType, parentMapID = m.parentMapID, name = m.name }
	end,
	-- H.mapPos = { x, y } (0-1 on any map asked), or nil: no position (instances)
	GetPlayerMapPosition = function(_, unit)
		local p = unit == "player" and H.mapPos
		return p and { x = p[1], y = p[2], GetXY = function(v) return v.x, v.y end } or nil
	end,
	-- H.areas[areaID] = name (AreaTable, in the client's language)
	GetAreaInfo = function(id) return H.areas[id] end,
}
_G.C_Item = {
	GetItemInfoInstant = function(item)
		local id = type(item) == "number" and item or tonumber(item:match("item:(%d+)"))
		local class = H.itemClass[id] or { 15, 0 }
		return id, "", "", "", 134400, class[1], class[2]
	end,
	-- 11th return: vendor sell price (H.sellPrice[id], else 0).
	GetItemInfo = function(id)
		return "Fish" .. id, "|Hitem:" .. id .. "|h[Fish" .. id .. "]|h", nil, nil, nil, nil, nil, nil, nil, nil, H.sellPrice[id] or 0
	end,
	GetItemIconByID = function() return 134400 end,
	GetItemNameByID = function(id) return "Fish" .. id end,
	GetItemQualityByID = function(id) return H.quality[id] or 1 end,
	RequestLoadItemDataByID = noop,
	GetItemCount = function(id) return H.bags[id] or 0 end,
	IsEquippableItem = function(id) return H.equippable[id] == true end,
}
-- Auto-lure fakes: H.bags[itemID] = count, H.equipped[slot] = itemID, H.cooldowns[itemID] = { start, duration }.
H.bags, H.equipped, H.equippable, H.cooldowns = {}, {}, {}, {}
H.areas = { [87] = "Crystal Lake", [69] = "Lakeshire" }
H.quality, H.sellPrice = {}, {}
-- The game's color picker: H.colorPicker is the info it was opened with; H.PickColor(r, g, b) picks.
_G.ColorPickerFrame = {
	SetupColorPickerAndShow = function(_, info) H.colorPicker = info end,
	GetColorRGB = function() return H.pickedColor[1], H.pickedColor[2], H.pickedColor[3] end,
}
function H.PickColor(r, g, b)
	H.pickedColor = { r, g, b }
	H.colorPicker.swatchFunc()
end
_G.GetInventoryItemID = function(_, slot) return H.equipped[slot] end
_G.C_Container = { GetItemCooldown = function(id) local c = H.cooldowns[id] or { 0, 0 }; return c[1], c[2], true end }
-- A named frame made by the addon, or nil.
function H.FindFrame(name)
	for _, f in ipairs(H.frames) do
		if f.name == name then return f end
	end
end
-- A click on a button: its PreClick hook for key down, then key up (secure actions aren't simulated).
function H.Press(button)
	if button.hooks.PreClick then button.hooks.PreClick(button, "LeftButton", true) end
	if button.hooks.PreClick then button.hooks.PreClick(button, "LeftButton", false) end
end
-- Item quality colors and names (Common .. Legendary), as the game defines them.
_G.ITEM_QUALITY_COLORS = {
	[0] = { hex = "|cff9d9d9d" }, [1] = { hex = "|cffffffff" }, [2] = { hex = "|cff1eff00" },
	[3] = { hex = "|cff0070dd" }, [4] = { hex = "|cffa335ee" }, [5] = { hex = "|cffff8000" },
}
_G.ITEM_QUALITY0_DESC, _G.ITEM_QUALITY1_DESC, _G.ITEM_QUALITY2_DESC = "Poor", "Common", "Uncommon"
_G.ITEM_QUALITY3_DESC, _G.ITEM_QUALITY4_DESC, _G.ITEM_QUALITY5_DESC = "Rare", "Epic", "Legendary"
_G.C_Timer = {
	After = function(_, fn) H.timers[#H.timers + 1] = fn end,
	NewTicker = function(interval, fn)
		local t = { fn = fn, interval = interval }
		function t:Cancel() self.cancelled = true end
		H.tickers[#H.tickers + 1] = t
		return t
	end,
}
_G.Enum = { LootSlotType = { Item = 1 }, UIMapType = { Zone = 3 }, TooltipDataType = { Item = 0 },
	ItemClass = { Weapon = 2 }, ItemWeaponSubclass = { Fishingpole = 20 } }
_G.TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) H.tooltipPostCall = fn end }
_G.UnitFullName = function() return "Tester", "TestRealm" end
_G.UnitName = function() return "Tester", nil end
_G.INVSLOT_MAINHAND = 16
_G.C_PaperDollInfo = {
	GetInventorySlotInfo = function(name)
		if name == "FishingToolSlot" then return H.FISHING_TOOL_SLOT end
		error("unknown slot " .. name)
	end,
	GetTemporaryEnchantmentInfo = function(slot) return H.enchants[slot] end,
}
-- UI plumbing the windows use; the tests read window data through FFF functions instead.
local function Stub() return setmetatable({}, { __index = function() return noop end }) end
-- A list view that runs the real element factory and initializers, recycling frames per template
-- last-in-first-out like Blizzard's pools. H.listRows: { extent, frame } of the last data set.
_G.CreateScrollBoxListLinearView = function()
	local view, pools, used = {}, {}, {}
	function view:SetElementFactory(fn) self.factory = fn end
	-- One template for every row: the same as a factory that always picks it.
	function view:SetElementInitializer(template, init)
		self.factory = function(factory) factory(template, init) end
	end
	function view:SetElementExtent(extent) self.extent = function() return extent end end
	function view:SetElementExtentCalculator(fn) self.extent = fn end
	function view:SetDataProvider(provider)
		for _, entry in ipairs(used) do
			table.insert(pools[entry.template], entry.frame)
		end
		used = {}
		H.listRows = {}
		for i, data in ipairs(provider.rows) do
			self.factory(function(template, init)
				pools[template] = pools[template] or {}
				local frame = table.remove(pools[template]) or NewFrame(nil, nil, nil, template)
				init(frame, data)
				used[#used + 1] = { template = template, frame = frame }
				H.listRows[i] = { extent = self.extent(i, data), frame = frame, data = data }
			end, data)
		end
	end
	return setmetatable(view, { __index = function() return noop end })
end
-- A grid view: H.gridCells holds { frame, data } of its last data set (frames recycled, like the list).
-- H.gridStride: columns of the last grid made; H.gridCellSize: { w, h }; H.gridSpacing: { h, v }.
_G.CreateScrollBoxListGridView = function(stride, _, _, _, _, hSpacing, vSpacing)
	H.gridStride, H.gridSpacing = stride, { hSpacing, vSpacing }
	local view, pool, used = {}, {}, {}
	function view:SetElementSize(w, h) H.gridCellSize = { w, h } end
	function view:SetElementInitializer(_, init) self.init = init end
	function view:SetDataProvider(provider)
		for _, frame in ipairs(used) do pool[#pool + 1] = frame end
		used = {}
		H.gridCells = {}
		for i, data in ipairs(provider.rows) do
			local frame = table.remove(pool) or NewFrame()
			self.init(frame, data)
			used[#used + 1] = frame
			H.gridCells[i] = { frame = frame, data = data }
		end
	end
	return setmetatable(view, { __index = function() return noop end })
end
-- Tree lists (TreeList): CreateTreeDataProvider nodes, and a tree view that lays out the open nodes, running the
-- real factory and initializers and recycling frames per template like the list view. Collapsing a node lays
-- the view out again, as the game's provider does. H.treeRows: { frame, node, data, depth, extent } of the last
-- layout, top to bottom.
local function NewTreeNode(provider, data, parent)
	local node = { data = data, children = {}, parent = parent, collapsed = false, provider = provider }
	function node:GetData() return self.data end
	function node:Insert(childData)
		local child = NewTreeNode(self.provider, childData, self)
		table.insert(self.children, child)
		return child
	end
	function node:GetDepth()
		local depth, p = 0, self.parent
		while p do depth, p = depth + 1, p.parent end
		return depth
	end
	function node:IsCollapsed() return self.collapsed end
	function node:SetCollapsed(collapsed)
		self.collapsed = collapsed and true or false
		self.provider:Invalidate()
	end
	function node:ToggleCollapsed() self:SetCollapsed(not self.collapsed) end
	return node
end
_G.CreateTreeDataProvider = function()
	local provider = { views = {} }
	provider.root = NewTreeNode(provider, {}, nil)
	function provider:GetRootNode() return self.root end
	function provider:Insert(data) return self.root:Insert(data) end
	function provider:Invalidate()
		for view in pairs(self.views) do view:Layout() end
	end
	return provider
end
_G.CreateScrollBoxListTreeListView = function(indent)
	local view, pools, used = { indent = indent or 10 }, {}, {}
	function view:SetElementFactory(fn) self.factory = fn end
	function view:SetElementExtentCalculator(fn) self.extent = fn end
	function view:Layout()
		for _, entry in ipairs(used) do
			table.insert(pools[entry.template], entry.frame)
		end
		used = {}
		H.treeRows = {}
		local function Walk(parent)
			for _, child in ipairs(parent.children) do
				self.factory(function(template, init)
					pools[template] = pools[template] or {}
					local frame = table.remove(pools[template]) or NewFrame(nil, nil, nil, template)
					init(frame, child)
					used[#used + 1] = { template = template, frame = frame }
					H.treeRows[#H.treeRows + 1] = { frame = frame, node = child, data = child:GetData(),
						depth = child:GetDepth(), extent = self.extent and self.extent(#H.treeRows + 1, child) }
				end, child)
				if not child.collapsed then Walk(child) end
			end
		end
		Walk(self.provider.root)
	end
	function view:SetDataProvider(provider)
		local old = rawget(self, "provider")
		if old then old.views[self] = nil end
		self.provider = provider
		provider.views[self] = true
		self:Layout()
	end
	return setmetatable(view, { __index = function() return noop end })
end
-- The game's list header code (ListTemplates.lua): the click handler is all the tests need.
_G.ListHeaderMixin = {
	OnLoad = noop, OnEnter = noop, OnLeave = noop, OnMouseDown = noop, OnMouseUp = noop,
	OnClick = function(self, button) if self.customClickHandler then self.customClickHandler(self, button) end end,
	SetClickHandler = function(self, handler) self.customClickHandler = handler end,
}
_G.ScrollUtil = { InitScrollBoxListWithScrollBar = noop }
-- hooksecurefunc(table, method, fn): fn runs after the method, with the same arguments.
_G.hooksecurefunc = function(t, name, fn)
	local original = t[name]
	t[name] = function(...)
		local a, b, c, d = original(...)
		fn(...)
		return a, b, c, d
	end
end
-- GameTooltip: H.tooltip holds the lines of the last tooltip shown.
_G.GameTooltip = setmetatable({
	SetOwner = function() H.tooltip = {} end,
	SetText = function(_, text) H.tooltip = { text } end,
	AddLine = function(_, text) H.tooltip[#H.tooltip + 1] = text end,
	AddDoubleLine = function(_, left, right) H.tooltip[#H.tooltip + 1] = left .. ": " .. right end,
	SetItemByID = function(_, id) H.tooltip = { "item:" .. id } end,
}, { __index = function() return noop end })
_G.GameTooltip_Hide = noop
H.loadedAddons = {}
C_AddOns.IsAddOnLoaded = function(name) return H.loadedAddons[name] == true end

-- The game's Fishing window (ProfessionsFrame), loaded on demand: enough of its tab system for
-- the Collection tab. H.professionID is the profession it shows (Fishing's child line by default).
function H.MakeProfessionsFrame()
	_G.ProfessionsRankBarMixin = {} -- Blizzard_ProfessionsTemplates loads with the window
	local pf = NewFrame(nil, "ProfessionsFrame")
	pf.shown = false
	pf.tabs, pf.elements, pf.tabShown, pf.recipesTabID, pf.tab = {}, {}, {}, 1, false
	pf.CraftingPage = NewFrame()
	function pf.CraftingPage:GetDesiredPageWidth() return 942 end
	pf.TabSystem = {
		SetTabShown = function(_, id, shown) pf.tabShown[id] = shown end,
		Layout = noop,
	}
	function pf:AddNamedTab(name, page)
		self.tabs[#self.tabs + 1] = name
		self.elements[#self.tabs] = page
		return #self.tabs + 1 -- tab 1 is Blizzard's Journal
	end
	function pf:GetTab() return self.tab or nil end
	function pf:SetTab(id)
		-- Blizzard's SetTab returns early mid tab change (ProfessionsMixin:SetTab, 12.1.7).
		if rawget(self, "changingTabs") then return end
		self.tab = id
		for tabID, page in pairs(self.elements) do
			if tabID + 1 == id then page:Show() else page:Hide() end
		end
		local page = self.elements[id - 1]
		self.width = page and page:GetDesiredPageWidth() or self.CraftingPage:GetDesiredPageWidth()
	end
	-- H.professionUnknown: the first moments of the first open, before the window has its data. The
	-- game answers professionID 0 then (Professions.GetProfessionInfo, Blizzard_Professions 12.1.7).
	function pf:GetProfessionInfo()
		if H.professionUnknown then return { professionID = 0 } end
		return { professionID = H.professionID or 2592, parentProfessionID = (H.professionID or 2592) == 2592 and 356 or nil }
	end
	function pf:UpdateTabs()
		if not self.shown then return end
		for id in pairs(self.elements) do self.tabShown[id + 1] = true end
		self:SetTab(self.tab or self.recipesTabID)
	end
	return pf
end
_G.CreateDataProvider = function(t) return { rows = t } end
-- The game's values (ScrollBox.lua, 12.1.7).
_G.ScrollBoxConstants = { UpdateQueued = false, UpdateImmediately = true, NoScrollInterpolation = true,
	RetainScrollPosition = true, DiscardScrollPosition = false, AlignBegin = 0, AlignCenter = 0.5, AlignEnd = 1, AlignNearest = -1 }
-- H.atlasInfo[name]: what GetAtlasInfo returns for an atlas (nil for any other, as when the art is unknown).
H.atlasInfo = {}
_G.C_Texture = { GetAtlasInfo = function(name) return H.atlasInfo[name] end }
_G.ButtonFrameTemplate_HideButtonBar = noop
-- H.templateInfo[name]: what C_XMLUtil.GetTemplateInfo returns (nil: the game has no such template).
H.templateInfo = {}
_G.C_XMLUtil = { GetTemplateInfo = function(name) return H.templateInfo[name] end }
-- Fonts: font objects keep their file, size and flags. H.fonts[name] records the last SetFont size of
-- a named font object.
H.fonts = {}
local function FakeFont(name, path, size, flags)
	local font = { name = name, path = path or "Fonts\\FRIZQT__.TTF", size = size or 12, flags = flags or "" }
	function font:GetFont() return self.path, self.size, self.flags end
	function font:SetFont(p, s, f)
		self.path, self.size, self.flags = p, s, f
		if name then H.fonts[name] = s end
	end
	function font:CopyFontObject(other)
		if type(other) == "string" then other = _G[other] end
		self.path, self.size, self.flags = other:GetFont()
		self.copied = other
	end
	if name then _G[name] = font end
	return font
end
H.FakeFont = FakeFont
FakeFont("GameFontNormal", nil, 12)
FakeFont("GameFontHighlight", nil, 12)
FakeFont("GameFontNormalLarge", nil, 16)
FakeFont("GameFontHighlightSmall", nil, 10)
FakeFont("NumberFontNormal", "Fonts\\ARIALN.TTF", 14, "OUTLINE")
-- The quest frame's fonts and parchment colors (Blizzard_UIPanels_Game, Blizzard_Colors), for GuideCard.
FakeFont("QuestTitleFont", nil, 18)
FakeFont("QuestFont", nil, 13)
FakeFont("QuestFontNormalSmall", nil, 12)
_G.GetMaterialTextColors = function(material)
	if material == "Parchment" then return { 0.18, 0.12, 0.06 }, { 0, 0, 0 } end
	return { 1, 1, 1 }, { 1, 0.82, 0 }
end
_G.CreateFont = function(name) return FakeFont(name) end
_G.NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
_G.HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1 }
H.locale = "enUS"
_G.GetLocale = function() return H.locale end
-- Settings API. H.settings[variable] = { get, set, default, kind ("checkbox", "slider", "dropdown") };
-- every category is { name, parent, subcategories, layout, GetID }, its layout's initializers in
-- layout.initializers. H.addOnCategories: what RegisterAddOnCategory got, in order (the last one is
-- also H.settingsCategory). H.settingsPages: subcategory names in creation order.
H.settings = {}
_G.MinimalSliderWithSteppersMixin = { Label = { Right = 2 } }
_G.CreateSettingsListSectionHeaderInitializer = function(name) return { header = name } end
H.settingsButtons = {}
-- H.settingsButtonText[name]: the button's text, or the function that gives it.
H.settingsButtonText = {}
_G.CreateSettingsButtonInitializer = function(name, text, click)
	H.settingsButtons[name], H.settingsButtonText[name] = click, text
	return { button = name }
end
-- Blizzard's key binding rows (Blizzard_Keybindings.lua): H.bindingActions lists the Bindings.xml actions
-- the game knows (a test adds its own); a row records its action.
H.bindingActions = {}
_G.C_KeyBindings = { GetBindingIndex = function(action)
	for i, a in ipairs(H.bindingActions) do if a == action then return i end end
end }
_G.GetBindingName = function(action) return _G["BINDING_NAME_" .. action] or action end
_G.GetBindingText = function(key) return key end
_G.NOT_BOUND = "Not Bound"
_G.CreateKeybindingEntryInitializer = function(index)
	return { binding = H.bindingActions[index], AddSearchTags = function() end }
end
-- Key chords like the game's: modifiers alone are ignored, held ones (H.modifiers) prefix the key.
_G.GetConvertedKeyOrButton = function(input)
	local buttons = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
	return buttons[input] or input
end
_G.IsKeyPressIgnoredForBinding = function(key)
	return key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT"
end
H.modifiers = ""
_G.CreateKeyChordStringUsingMetaKeyState = function(key) return H.modifiers .. key end
-- Game messages: H.alerts (UIErrorsFrame, middle of the screen); system chat lines join H.chat and
-- are also listed, with their color, in H.systemLines ({ text, r, g, b }).
H.alerts, H.systemLines = {}, {}
-- Toasts (Notify.ItemToast): the game's alert queue runs the set-up function on a fake toast, and
-- H.toasts lists what showed ({ template, item, label }).
H.toasts = {}
H.sounds = {}
_G.SOUNDKIT = { UI_EPICLOOT_TOAST = 31578, UI_LEGENDARY_LOOT_TOAST = 63971, UI_PROFESSIONS_NEW_RECIPE_LEARNED_TOAST = 73919 }
_G.PlaySound = function(id) H.sounds[#H.sounds + 1] = id end
-- A toast queue on a holder (the game's AlertFrame, or one made with AlertContainerMixin): each toast is
-- recorded in H.toasts with its holder.
local function AddQueuedAlertFrameSubSystem(holder, template, setUp)
	return { AddAlert = function(_, ...)
		local frame = CreateFrame("Frame")
		frame.Label = frame:CreateFontString()
		if template == "AchievementAlertFrameTemplate" then
			-- The achievement popup's parts (AlertFrameSystems.xml): two lines, icon, shield, guild art.
			frame.Unlocked, frame.Name, frame.GuildName = frame:CreateFontString(), frame:CreateFontString(), frame:CreateFontString()
			frame.Background, frame.GuildBorder, frame.GuildBanner = frame:CreateTexture(), frame:CreateTexture(), frame:CreateTexture()
			frame.Icon = { Texture = { SetTexture = function(t, icon) t.icon = icon end }, Overlay = frame:CreateTexture() }
			frame.Shield = { Points = frame:CreateFontString(), Icon = frame:CreateTexture() }
		end
		setUp(frame, ...)
		local toast = { template = template, item = rawget(frame, "item"), label = frame.Label.text, holder = holder }
		if template == "AchievementAlertFrameTemplate" then
			toast.title, toast.name, toast.icon, toast.id = frame.Unlocked.text, frame.Name.text, frame.Icon.Texture.icon, rawget(frame, "id")
		end
		H.toasts[#H.toasts + 1] = toast
	end }
end
_G.AlertFrame = { AddQueuedAlertFrameSubSystem = AddQueuedAlertFrameSubSystem, AreAlertsEnabled = function() return true end }
_G.AlertContainerMixin = { OnLoad = noop, SetEnabledFlag = noop, AddQueuedAlertFrameSubSystem = AddQueuedAlertFrameSubSystem }
_G.Mixin = _G.Mixin or function(object, ...)
	for _, mixin in ipairs({ ... }) do
		for k, v in pairs(mixin) do object[k] = v end
	end
	return object
end
_G.CreateFromMixins = _G.CreateFromMixins or function(...) return Mixin({}, ...) end
-- The game's map canvas (Blizzard_MapCanvas), enough for MapView: H.mapCanvas is the last canvas made; its
-- .mapID, .providers, .pins (acquired, in order), .pannedTo ({ x, y }). Pins are fake frames with the pin
-- template's mixin, OnLoad and OnAcquired run as AcquirePin does.
_G.MapCanvasMixin = {
	OnLoad = function(self)
		-- As in game (EvaluateLockReasons, from OnLoad): the canvas needs a BorderFrame child.
		assert(rawget(self, "BorderFrame"), "Blizzard_MapCanvas.lua:1021: attempt to index field 'BorderFrame' (a nil value)")
		self.providers, self.pins = {}, {}
		self.levels = { AddFrameLevel = noop }
		H.mapCanvas = self
	end,
	OnUpdate = noop, OnShow = noop, OnHide = noop, OnEvent = noop,
	SetShouldZoomInOnClick = noop, SetShouldPanOnClick = noop, SetShouldNavigateOnClick = noop,
	SetShouldZoomInstantly = noop, OnFrameSizeChanged = noop,
	GetPinFrameLevelsManager = function(self) return self.levels end,
	SetMapID = function(self, mapID) self.mapID = mapID end,
	AddDataProvider = function(self, provider)
		table.insert(self.providers, provider)
		provider:OnAdded(self)
	end,
	AcquirePin = function(self, template, ...)
		local pin = NewFrame(nil, nil, self, template)
		Mixin(pin, _G[template:gsub("Template$", "Mixin")] or {})
		pin:OnLoad()
		pin:OnAcquired(...)
		table.insert(self.pins, pin)
		return pin
	end,
	RemoveAllPinsByTemplate = function(self) self.pins = {} end,
	PanTo = function(self, x, y) self.pannedTo = { x, y } end,
}
_G.MapCanvasDataProviderMixin = {
	OnAdded = function(self, map) self.owningMap = map end,
	GetMap = function(self) return self.owningMap end,
	RefreshAllData = noop, RemoveAllData = noop,
}
_G.MapCanvasPinMixin = {
	SetScalingLimits = noop, UseFrameLevelType = noop,
	SetPosition = function(self, x, y) self.x, self.y = x, y end,
}
-- The player's arrow provider: .sizes[unit] = pin size.
_G.GroupMembersDataProviderMixin = CreateFromMixins(MapCanvasDataProviderMixin, {
	SetUnitPinSize = function(self, unit, size)
		self.sizes = rawget(self, "sizes") or {}
		self.sizes[unit] = size
	end,
})
_G.LootWonAlertFrame_SetUp = function(frame, link)
	frame.item = link
	frame.Label:SetText("You received")
end
_G.YELLOW_FONT_COLOR = { r = 1, g = 1, b = 0 }
_G.ChatTypeInfo = { SYSTEM = { r = 1, g = 1, b = 0 } }
_G.UIErrorsFrame = { AddMessage = function(_, text) H.alerts[#H.alerts + 1] = text end }
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text, r, g, b)
	H.chat[#H.chat + 1] = text
	H.systemLines[#H.systemLines + 1] = { text = text, r = r, g = g, b = b }
end }
H.nextCategoryID = 77
local function NewCategory(name, parent)
	local id = H.nextCategoryID
	if parent then
		H.settingsPages = H.settingsPages or {}
		H.settingsPages[#H.settingsPages + 1] = name
		id = 100 + #H.settingsPages
		table.insert(parent.subcategories, name)
	else
		H.nextCategoryID = H.nextCategoryID + 1
	end
	local layout = { initializers = {} }
	function layout:AddInitializer(init) self.initializers[#self.initializers + 1] = init end
	local category = { name = name, parent = parent, subcategories = {}, layout = layout, GetID = function() return id end }
	H.categoriesByID[id] = category
	return category, layout
end
H.categoriesByID = {}
local function Control(kind)
	return function(_, variable, options)
		H.settings[variable].kind = kind
		if kind == "dropdown" then
			-- H.settingsOptions[variable]: the dropdown's choices, as { value, label }
			H.settingsOptions = H.settingsOptions or {}
			H.settingsOptions[variable] = options()
			-- H.settingsChoices[variable](): the choices as the dropdown would show them now (they can change)
			H.settingsChoices = H.settingsChoices or {}
			H.settingsChoices[variable] = options
		elseif kind == "slider" then
			H.settings[variable].options = options
		end
		-- AddModifyPredicate: H.settings[variable].enabled() is false while the game would grey it out
		return { control = kind, variable = variable, AddModifyPredicate = function(_, fn) H.settings[variable].enabled = fn end }
	end
end
_G.Settings = {
	VarType = { Boolean = "boolean", Number = "number", String = "string" },
	CreateDropdown = Control("dropdown"),
	CreateControlTextContainer = function()
		local data = {}
		return { Add = function(_, value, label) data[#data + 1] = { value = value, label = label } end, GetData = function() return data end }
	end,
	RegisterVerticalLayoutCategory = function(name) return NewCategory(name) end,
	RegisterVerticalLayoutSubcategory = function(parent, name) return NewCategory(name, parent) end,
	RegisterProxySetting = function(_, variable, _, _, default, get, set)
		assert(not H.settings[variable], "setting variable registered twice: " .. variable)
		H.settings[variable] = { get = get, set = set, default = default }
		return variable
	end,
	CreateCheckbox = Control("checkbox"),
	CreateSlider = Control("slider"),
	CreateSliderOptions = function(low, high, step)
		local options = { low = low, high = high, step = step }
		function options:SetLabelFormatter(_, fn) self.format = fn end
		return options
	end,
	RegisterAddOnCategory = function(category)
		H.addOnCategories[#H.addOnCategories + 1] = category
		H.settingsCategory = category
	end,
	OpenToCategory = function(id) H.openedCategory = id end,
}
H.addOnCategories = {}
-- H.spellsKnown[spell]: known spells (recipes); H.recipesLearned[spell]: learned per the Cooking window.
H.spellsKnown, H.recipesLearned = {}, {}
_G.C_SpellBook = { IsSpellKnown = function(spell) return H.spellsKnown[spell] == true end }
_G.C_TradeSkillUI = {
	GetProfessionInfoBySkillLineID = function(line) return H.skills[line] end,
	GetRecipeInfo = function(spell) return { recipeID = spell, learned = H.recipesLearned[spell] == true } end,
	-- Opening loads the window code (ADDON_LOADED) the first time, then shows it.
	OpenTradeSkill = function(line)
		H.openedTradeSkill = line
		if H.noFishing then return false end
		if not _G.ProfessionsFrame then
			_G.ProfessionsFrame = H.MakeProfessionsFrame()
			H.loadedAddons.Blizzard_Professions = true
			H.Event("ADDON_LOADED", "Blizzard_Professions")
		end
		local opening = not ProfessionsFrame.shown
		ProfessionsFrame.shown = true
		if opening and ProfessionsFrame.hooks.OnShow then ProfessionsFrame.hooks.OnShow(ProfessionsFrame) end
		ProfessionsFrame:UpdateTabs()
		return true
	end,
	CloseTradeSkill = function() ProfessionsFrame:Hide() end,
}
_G.date = os.date
_G.UISpecialFrames = {}
_G.InCombatLockdown = function() return H.combat == true end
_G.ClearOverrideBindings = function() H.bindings = {} end
-- The player's own bindings and action bars: H.actionButtons = { { action = slot, bindingAction = cmd } },
-- H.actions[slot] = { type, id }, H.macroSpells[index] = spellID, H.keyBindings[cmd] = { key1, key2 }.
H.actionButtons, H.actions, H.macroSpells, H.keyBindings = {}, {}, {}, {}
_G.ActionBarButtonEventsFrame = { ForEachFrame = function(_, fn) for _, b in ipairs(H.actionButtons) do fn(b) end end }
_G.GetActionInfo = function(slot) local a = H.actions[slot]; if a then return a[1], a[2] end end
_G.GetMacroSpell = function(index) return H.macroSpells[index] end
_G.GetBindingKey = function(cmd) local k = H.keyBindings[cmd]; if k then return k[1], k[2] end end
_G.GetNumBindings = function() local n = 0; for _ in pairs(H.keyBindings) do n = n + 1 end; return n end
_G.GetBinding = function(i)
	local n = 0
	for cmd, k in pairs(H.keyBindings) do
		n = n + 1
		if n == i then return cmd, "CAT", k[1], k[2] end
	end
end
_G.SetOverrideBindingClick = function(_, _, key, btn) H.bindings[key] = "CLICK " .. btn end
_G.SetOverrideBinding = function(_, _, key, cmd) H.bindings[key] = cmd end
H.subzone = "Lakeshire"
_G.GetSubZoneText = function() return H.subzone end
_G.GetZoneText = function() return "Redridge" end
_G.IsFishingLoot = function() return true end
_G.GetNumLootItems = function() return 2 end
_G.GetLootSlotType = function(i) return i == 1 and 1 or 2 end
_G.GetLootSlotLink = function() return "|Hitem:" .. H.lootItem .. "::|h[x]|h" end
_G.GetLootSlotInfo = function() return nil, nil, H.lootQty end
_G.GetLootSourceInfo = function() return "GameObject-0-1-2-3-35591-0001" end
_G.GetCVar = function(n) return H.cvars[n] end
_G.C_CVar = { GetCVar = function(n) return H.cvars[n] end, SetCVar = function(n, v) H.cvars[n] = v end }
_G.IsSwimming = function() return H.mv.swim end
_G.IsFlying = function() return H.mv.fly end
_G.UnitPosition = function()
	if H.pos.none then return nil end
	return H.pos.y, H.pos.x, 0, H.pos.instance
end
_G.SlashCmdList = {}
_G.strsplit = function(sep, s)
	local out = {}
	for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%-", "%%-")) do out[#out + 1] = part end
	return unpack(out)
end
_G.print = function(...)
	local line = table.concat({ ... }, " ")
	H.chat[#H.chat + 1] = line
	if H.verbose then io.write(line, "\n") end
end

-- Where this harness lives: <Core repo>/tools/test/harness.lua.
local here = (debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/"):match("^(.*)/") or ".")
H.CORE_REPO = here .. "/../.."
H.CORE_DIR = H.CORE_REPO .. "/XpieUI-Core"

-- An addon's files in TOC order.
function H.ReadToc(path)
	local list = {}
	for line in io.lines(path) do
		line = line:gsub("\r$", "")
		if line ~= "" and not line:find("^##") and not line:find("^#") then
			list[#list + 1] = (line:gsub("\\", "/"))
		end
	end
	return list
end

local function IsFakeFrame(v)
	return type(v) == "table" and rawget(v, "scripts") ~= nil and rawget(v, "events") ~= nil
end

-- Loads one addon folder like the game: every file in TOC order with (folderName, namespace), then
-- its ADDON_LOADED. Returns the namespace.
function H.LoadAddon(dir, name)
	name = name or dir:gsub("[/\\]+$", ""):match("([^/\\]+)$")
	local ns = {}
	for _, f in ipairs(H.ReadToc(dir .. "/" .. name .. ".toc")) do
		-- XML files are the game's to read; the harness has no XML (fakes stand in for their templates).
		if not f:find("%.xml$") then
			assert(loadfile(dir .. "/" .. f))(name, ns)
		end
	end
	H.ns[name] = ns
	H.loadedAddons[name] = true
	H.Event("ADDON_LOADED", name)
	return ns
end

-- Loads (or reloads, keeping saved variables) XpieUI-Core and then the given addons, like a login or
-- /reload. addons: list of { dir = path, name = folder name (default: the dir's last part) }.
-- opts.noCore skips Core (to test an addon's "Dependency missing" path by hand).
function H.Load(addons, opts)
	opts = opts or {}
	H.frames, H.bindings, H.timers, H.tickers = {}, {}, {}, {}
	H.ns = {}
	-- Globals start empty after a reload: frames, the family global, slash commands.
	for k, v in pairs(_G) do
		if type(k) == "string" and IsFakeFrame(v) then _G[k] = nil end
	end
	_G.XpieUI, _G.SlashCmdList = nil, {}
	_G.ProfessionsFrame, H.loadedAddons, _G.ProfessionsRankBarMixin, H.rankBarInfo = nil, {}, nil, nil
	H.settings, H.settingsPages, H.settingsOptions, H.settingsButtons = {}, nil, nil, {}
	H.settingsButtonText = {}
	H.addOnCategories, H.categoriesByID, H.settingsCategory, H.nextCategoryID = {}, {}, nil, 77
	H.openedCategory = nil
	if not opts.noCore then
		H.LoadAddon(H.CORE_DIR, "XpieUI-Core")
	end
	for _, addon in ipairs(addons or {}) do
		H.LoadAddon(addon.dir, addon.name)
	end
	H.Event("PLAYER_LOGIN")
	H.Event("PLAYER_ENTERING_WORLD")
	H.RunTimers()
	return H.ns
end

-- Sends a game event to every frame registered for it, in the order the frames were made.
function H.Event(ev, ...)
	local list = {}
	for _, f in ipairs(H.frames) do
		if f.events[ev] and f.scripts.OnEvent then list[#list + 1] = f end
	end
	for _, f in ipairs(list) do
		f.scripts.OnEvent(f, ev, ...)
	end
end
function H.RunTimers() local t = H.timers; H.timers = {}; for _, fn in ipairs(t) do fn() end end
function H.Xui(msg) SlashCmdList.XPIEUI(msg) end

-- Advances game time by n * 0.2 s and runs live tickers whose interval has elapsed.
function H.Step(n)
	for _ = 1, n or 1 do
		H.gtime = H.gtime + 0.2
		for _, t in ipairs(H.tickers) do
			if not t.cancelled then
				t.acc = (t.acc or 0) + 0.2
				if t.acc + 1e-9 >= t.interval then
					t.acc = 0
					t.fn()
				end
			end
		end
	end
end

-- Seconds of wall clock and ticker time together.
function H.Wait(seconds)
	for _ = 1, math.floor(seconds / 0.2 + 0.5) do
		H.clock = H.clock + 0.2
		H.Step(1)
	end
end

function H.LastChat() return H.chat[#H.chat] or "" end

-- A tiny test runner: H.check(cond, msg) counts passes and stops at the first failure.
H.passed = 0
function H.check(cond, msg)
	if not cond then error("FAIL: " .. msg, 2) end
	H.passed = H.passed + 1
end

return H
