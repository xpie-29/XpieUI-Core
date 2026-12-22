-- Notify: messages for the player, worded and shown the way the game shows its own. The family rule:
-- nothing in game names XpieUI or an addon, so no chat prefix and no addon title.
--   local Notify = XpieUI:Lib("Notify", 4)
--   Notify.Alert(L["Fishing mode on."])   -- yellow text in the middle of the screen, like the game's
--                                          -- own notices (UIErrorsFrame)
--   Notify.System(L["You stopped fishing. ..."])  -- a line in chat in the system message color,
--                                          -- like "You are now Away" (ChatTypeInfo.SYSTEM)
--   Notify.ItemToast(itemID, L["New personal best: %s"]:format(weight))   -- v2: the game's own loot
--                                          -- toast (bottom of the screen, like "You received"), with the
--                                          -- item's icon, name and quality, and the label in place of
--                                          -- "You received". For something worth celebrating.
--   Notify.AchievementToast({ title = L["Rank reached"], name = L["Seasoned Angler"], icon = 136245,
--       sound = SOUNDKIT.UI_PROFESSIONS_NEW_RECIPE_LEARNED_TOAST })   -- v3: the game's achievement popup
--                                          -- (banner, icon frame, glow and shine), bigger than the loot toast,
--                                          -- for a milestone. No points shield; clicking opens nothing.
--   Notify.SetToastsUnlocked(true, samples) / Notify.ResetToastPositions()   -- v4: the player moves where
--                                          -- toasts show (below)
-- Replies to a slash command go through addon:Print, which is Notify.System too (no prefix, Addon v3).
-- Debug output (addon:Debug, XpieUI.Warn) is the only chat that may name an addon: the player turns it on.
local Notify = {}

function Notify.Alert(text)
	local color = YELLOW_FONT_COLOR
	if UIErrorsFrame then
		UIErrorsFrame:AddMessage(text, color and color.r or 1, color and color.g or 1, color and color.b or 0)
	else
		Notify.System(text)
	end
end

function Notify.System(text)
	local info = ChatTypeInfo and ChatTypeInfo.SYSTEM
	local frame = DEFAULT_CHAT_FRAME
	if frame then
		frame:AddMessage(text, info and info.r or 1, info and info.g or 1, info and info.b or 0)
	else
		print(text)
	end
end

-- Toasts are the game's alert system (Blizzard_FrameXML/Mainline/AlertFrames.lua, 12.1.7): an addon may add its
-- own queue with one of the game's toast templates and its own set-up function, the way the game adds
-- LootAlertSystem. Two kinds:
--   "item"         LootWonAlertFrameTemplate with the game's own LootWonAlertFrame_SetUp (icon, name, quality
--                  border, glow, sound) and our label. Up to 6 at a time, like the loot toasts.
--   "achievement"  AchievementAlertFrameTemplate, set up by us (below). Up to 2 at a time.
-- Where they show (v4): until the player moves a kind, in the game's own toast stack (AlertFrame), as before.
-- Moved, in a holder of its own at the saved spot: a frame with the game's AlertContainerMixin, the same code
-- that places AlertFrame's toasts, so they still stack and animate as the game's do, and the game's own
-- toasts stay where they are. Saved family-wide: XpieUI_CoreDB.toasts[kind] = { x, y } (the bottom middle of
-- the first toast, from the bottom middle of the screen).
local KINDS = {
	item = { template = "LootWonAlertFrameTemplate", max = 6, queue = math.huge, width = 276, height = 96 },
	achievement = { template = "AchievementAlertFrameTemplate", max = 2, queue = 6, width = 300, height = 101 },
}
local queues = {}  -- [kind][holder] = the queue on that holder (AlertFrame, or our own)
local holders = {} -- [kind] = our own holder frame, made when first moved

local function Saved()
	local db = XpieUI_CoreDB
	if type(db) ~= "table" then
		return nil
	end
	db.toasts = type(db.toasts) == "table" and db.toasts or {}
	return db.toasts
end

local function SavedPosition(kind)
	local saved = Saved()
	local pos = saved and saved[kind]
	return type(pos) == "table" and tonumber(pos.x) and tonumber(pos.y) and pos or nil
end

local function PlaceHolder(holder, pos)
	holder:ClearAllPoints()
	holder:SetPoint("BOTTOM", UIParent, "BOTTOM", pos.x, pos.y)
end

-- Our holder for a kind, at its saved spot. The game's mixin enables a container after VARIABLES_LOADED,
-- PLAYER_ENTERING_WORLD and FIRST_FRAME_RENDERED; one made later (after those) is enabled here, as the game's
-- AlertFrame already is.
local function Holder(kind)
	local holder = holders[kind]
	if not holder then
		holder = CreateFrame("Frame", nil, UIParent)
		Mixin(holder, AlertContainerMixin)
		holder:OnLoad()
		holder:SetSize(KINDS[kind].width, 1)
		if AlertFrame and AlertFrame.AreAlertsEnabled and AlertFrame:AreAlertsEnabled() then
			holder:SetEnabledFlag("playerEnteredWorld", true)
			holder:SetEnabledFlag("variablesLoaded", true)
			holder:SetEnabledFlag("firstFrameRendered", true)
		end
		holders[kind] = holder
	end
	PlaceHolder(holder, SavedPosition(kind))
	return holder
end

-- The queue for a kind where it shows now; nil without the alert system.
local function Queue(kind, setUp)
	if not (AlertFrame and AlertFrame.AddQueuedAlertFrameSubSystem) then
		return nil
	end
	local holder = AlertFrame
	if SavedPosition(kind) and AlertContainerMixin and Mixin then
		holder = Holder(kind)
	end
	queues[kind] = queues[kind] or {}
	local def = KINDS[kind]
	queues[kind][holder] = queues[kind][holder] or holder:AddQueuedAlertFrameSubSystem(def.template, setUp, def.max, def.queue)
	return queues[kind][holder]
end

local function SetUpItemToast(frame, link, label)
	LootWonAlertFrame_SetUp(frame, link, 1)
	frame.Label:SetText(label)
end

local function ItemLink(item)
	local link = type(item) == "number" and select(2, C_Item.GetItemInfo(item)) or item
	if type(link) == "number" or not link then
		link = ("item:%d"):format(item) -- not cached yet: the toast still finds the item by ID
	end
	return link
end

function Notify.ItemToast(item, label)
	local queue = LootWonAlertFrame_SetUp and Queue("item", SetUpItemToast)
	if not queue then
		Notify.Alert(label)
		return
	end
	queue:AddAlert(ItemLink(item), label)
end

-- The achievement popup (AchievementAlertFrameTemplate), set up by us instead of AchievementAlertFrame_SetUp,
-- which needs a real achievement: the same art as the game's personal (non-guild) achievement, our two lines
-- and icon, no points shield (laid out as the game lays out an achievement with no points). frame.id stays
-- nil, so the template's click opens no achievement. The game plays its achievement sound from the event,
-- not the toast, and has no SOUNDKIT for it, so the caller picks one (none by default).
-- The template's shield runs AchievementShield_OnLoad, which lives in the achievement window
-- (Blizzard_AchievementUI, load on demand): like the game (AlertFrames.lua, ACHIEVEMENT_EARNED), load it first,
-- or the first popup warns "Unknown function AchievementShield_OnLoad".
local function SetUpAchievementToast(frame, info)
	frame.Background:SetAtlas("ui-achievement-alert-background", true)
	frame.Icon.Overlay:SetAtlas("ui-achievement-iconframe", true)
	frame.Unlocked:SetText(info.title or "")
	frame.Unlocked:SetPoint("TOP", 27, -23)
	frame.Name:SetText(info.name or "")
	frame.Shield.Points:Hide()
	frame.Shield.Icon:Hide()
	frame.GuildName:Hide()
	frame.GuildBorder:Hide()
	frame.GuildBanner:Hide()
	frame.Icon.Texture:SetTexture(info.icon)
	frame.id = nil
	if info.sound then
		PlaySound(info.sound)
	end
	return true
end

local function LoadAchievementUI()
	if not AchievementFrame and AchievementFrame_LoadUI then
		AchievementFrame_LoadUI()
	end
end

function Notify.AchievementToast(info)
	LoadAchievementUI()
	local queue = Queue("achievement", SetUpAchievementToast)
	if not queue then
		Notify.Alert(("%s: %s"):format(info.title or "", info.name or ""))
		return
	end
	queue:AddAlert(info)
end

-- Moving toasts (v4). Unlocked: a sample of each kind (the real template, set up with sample text) stands
-- where that kind shows, and can be dragged there; letting go saves the spot. Locking hides the samples.
-- Not saved: every session starts locked.
--   Notify.SetToastsUnlocked(unlocked, samples)  samples: { item = { item, label },
--                                                 achievement = { title, name, icon } } (the addon's words)
--   Notify.AreToastsUnlocked()
--   Notify.ResetToastPositions()                  both kinds back in the game's toast stack
local movers = {}
local unlocked = false

-- Where a kind shows now, as { x, y } from the bottom middle of the screen: its saved spot, or the game's
-- stack (the bottom of AlertFrame; the achievement sample a toast's height above the item one).
local function CurrentPosition(kind)
	local pos = SavedPosition(kind)
	if pos then
		return pos
	end
	local x, y = 0, 128
	if AlertFrame and AlertFrame.GetBottom and AlertFrame:GetBottom() and AlertFrame.GetCenter then
		local cx = AlertFrame:GetCenter()
		x, y = (cx or 0) - (UIParent:GetWidth() or 0) / 2, AlertFrame:GetBottom()
	end
	if kind == "achievement" then
		y = y + KINDS.item.height + 10
	end
	return { x = x, y = y }
end

local function SaveMover(mover)
	local saved = Saved()
	local cx, bottom = mover:GetCenter(), mover:GetBottom()
	if not (saved and cx and bottom) then
		return
	end
	saved[mover.kind] = { x = math.floor(cx - UIParent:GetWidth() / 2 + 0.5), y = math.floor(bottom + 0.5) }
	if holders[mover.kind] then
		PlaceHolder(holders[mover.kind], saved[mover.kind])
	end
end

local function Mover(kind)
	local mover = movers[kind]
	if mover then
		return mover
	end
	local def = KINDS[kind]
	mover = CreateFrame("Frame", nil, UIParent)
	mover.kind = kind
	mover:SetSize(def.width, def.height)
	mover:SetFrameStrata("FULLSCREEN_DIALOG")
	mover:SetMovable(true)
	mover:SetClampedToScreen(true)
	mover:EnableMouse(true)
	mover:RegisterForDrag("LeftButton")
	mover:SetScript("OnDragStart", mover.StartMoving)
	mover:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SaveMover(self)
	end)
	-- The sample: the real template, mouse off (the mover takes the drag, the template's clicks never run).
	local ok, sample = pcall(CreateFrame, "ContainedAlertFrame", nil, mover, def.template)
	if ok and sample then
		sample:SetAllPoints()
		sample:EnableMouse(false)
		mover.Sample = sample
	end
	-- A gold outline while it can be moved, like the game's Edit Mode selection.
	local outline = CreateFrame("Frame", nil, mover, "TooltipBackdropTemplate")
	outline:SetAllPoints()
	outline:SetFrameLevel(mover:GetFrameLevel() + 20)
	if outline.SetBackdropColor then
		outline:SetBackdropColor(0, 0, 0, 0)
		outline:SetBackdropBorderColor(1, 0.82, 0)
	end
	mover.Outline = outline
	mover:Hide()
	movers[kind] = mover
	return mover
end

local function ShowMover(kind, sample)
	local mover = Mover(kind)
	local pos = CurrentPosition(kind)
	mover:ClearAllPoints()
	mover:SetPoint("BOTTOM", UIParent, "BOTTOM", pos.x, pos.y)
	if mover.Sample and sample then
		if kind == "item" and LootWonAlertFrame_SetUp then
			pcall(SetUpItemToast, mover.Sample, ItemLink(sample.item), sample.label)
		elseif kind == "achievement" then
			pcall(SetUpAchievementToast, mover.Sample, { title = sample.title, name = sample.name, icon = sample.icon })
		end
		mover.Sample:Show()
		mover.Sample:SetAlpha(1)
	end
	mover:Show()
end

function Notify.SetToastsUnlocked(on, samples)
	unlocked = on and true or false
	samples = samples or {}
	if unlocked then
		LoadAchievementUI()
		for kind in pairs(KINDS) do
			ShowMover(kind, samples[kind])
		end
	else
		for _, mover in pairs(movers) do
			mover:Hide()
		end
	end
end

function Notify.AreToastsUnlocked()
	return unlocked
end

function Notify.ResetToastPositions()
	local saved = Saved()
	if saved then
		saved.item, saved.achievement = nil, nil
	end
	if unlocked then
		for kind, mover in pairs(movers) do
			local pos = CurrentPosition(kind)
			mover:ClearAllPoints()
			mover:SetPoint("BOTTOM", UIParent, "BOTTOM", pos.x, pos.y)
		end
	end
end

XpieUI:RegisterLib("Notify", 4, Notify)
