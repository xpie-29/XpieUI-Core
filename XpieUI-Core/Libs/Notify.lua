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

-- The game's queue puts its first toast 10 above its holder's top (AlertFrameQueueMixin:AdjustAnchors), so the
-- holder's top sits 10 below the saved spot.
local TOAST_GAP = 10
local function PlaceHolder(holder, pos)
	holder:ClearAllPoints()
	holder:SetPoint("TOP", UIParent, "BOTTOM", pos.x, pos.y - TOAST_GAP)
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

-- Moving toasts (v4.1). Unlocked: a picture of each kind stands where its first toast shows, and can be dragged;
-- letting go saves the spot. Locking, or closing Options, puts them away. Not saved: every session starts
-- locked.
-- The pictures are drawn from the toasts' own art (AlertFrameSystems.xml, 12.1.7: LootWonAlertFrameTemplate,
-- AchievementAlertFrameTemplate), not made from the templates: a template frame made outside the game's
-- queue ignores the parent it's given, so it stayed on screen, out of place (seen in game 2026-12-22).
-- Hovering or dragging one lights it with its toast's own glow.
--   Notify.SetToastsUnlocked(unlocked, samples)  samples: { item = { item, label },
--                                                 achievement = { title, name, icon } } (the addon's words)
--   Notify.AreToastsUnlocked()
--   Notify.ResetToastPositions()                  both kinds back in the game's toast stack
local movers = {}
local unlocked = false

-- Where a kind's first toast shows now, as { x, y } (its bottom middle, from the bottom middle of the screen):
-- its saved spot, or the game's stack (10 above AlertFrame; the achievement picture above the item one).
local function CurrentPosition(kind)
	local pos = SavedPosition(kind)
	if pos then
		return pos
	end
	local x, y = 0, 148
	if AlertFrame and AlertFrame.GetTop and AlertFrame:GetTop() and AlertFrame.GetCenter then
		local cx = AlertFrame:GetCenter()
		x, y = (cx or 0) - (UIParent:GetWidth() or 0) / 2, AlertFrame:GetTop() + TOAST_GAP
	end
	if kind == "achievement" and not SavedPosition("item") then
		y = y + KINDS.item.height + TOAST_GAP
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

local function Text(mover, font, width, height, justify)
	local text = mover:CreateFontString(nil, "ARTWORK", font)
	text:SetSize(width, height)
	if justify then
		text:SetJustifyH(justify)
	end
	return text
end

-- The item toast's art: LootToast background, the item in its quality border, the label and the item's name.
local function DrawItem(mover)
	local bg = mover:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\LootFrame\\LootToast")
	bg:SetTexCoord(0.28222656, 0.55175781, 0.578125, 0.953125)
	bg:SetSize(276, 96)
	bg:SetPoint("CENTER")
	local icon = mover:CreateTexture(nil, "BORDER")
	icon:SetSize(52, 52)
	icon:SetPoint("TOPLEFT", 22, -23)
	mover.Icon = icon
	local border = mover:CreateTexture(nil, "ARTWORK")
	border:SetTexture("Interface\\Common\\WhiteIconFrame")
	border:SetAllPoints(icon)
	mover.IconBorder = border
	mover.Label = Text(mover, "GameFontNormal", 167, 16, "LEFT")
	mover.Label:SetPoint("TOPLEFT", icon, "TOPRIGHT", 7, 0)
	mover.ItemName = Text(mover, "GameFontNormalMed3", 167, 33, "LEFT")
	mover.ItemName:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -19)
	local glow = mover:CreateTexture(nil, "OVERLAY")
	glow:SetAtlas("loottoast-glow")
	glow:SetBlendMode("ADD")
	glow:SetSize(286, 109)
	glow:SetPoint("CENTER")
	return glow
end

-- The achievement popup's art, laid out as SetUpAchievementToast lays it out (no points shield).
local function DrawAchievement(mover)
	local bg = mover:CreateTexture(nil, "BACKGROUND")
	bg:SetAtlas("ui-achievement-alert-background", true)
	bg:SetPoint("CENTER")
	local holder = CreateFrame("Frame", nil, mover)
	holder:SetSize(78, 75)
	holder:SetPoint("TOPLEFT", -4, -15)
	local icon = holder:CreateTexture(nil, "ARTWORK")
	icon:SetSize(52, 52)
	icon:SetPoint("CENTER")
	mover.Icon = icon
	local overlay = holder:CreateTexture(nil, "OVERLAY")
	overlay:SetAtlas("ui-achievement-iconframe", true)
	overlay:SetPoint("CENTER", -1, 2)
	mover.Unlocked = Text(mover, "GameFontBlackTiny", 200, 12)
	mover.Unlocked:SetPoint("TOP", 27, -23)
	mover.Name = Text(mover, "GameFontHighlight", 155, 36)
	mover.Name:SetPoint("TOP", mover.Unlocked, "BOTTOM")
	if mover.Name.SetMaxLines then
		mover.Name:SetMaxLines(2)
	end
	local glow = mover:CreateTexture(nil, "OVERLAY")
	glow:SetAtlas("ui-achievement-alert-glow-glow", true)
	glow:SetBlendMode("ADD")
	glow:SetPoint("CENTER")
	return glow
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
	mover.Glow = (kind == "item" and DrawItem or DrawAchievement)(mover)
	mover.Glow:SetAlpha(0.6)
	mover.Glow:Hide()
	mover:SetScript("OnEnter", function(self) self.Glow:Show() end)
	mover:SetScript("OnLeave", function(self)
		if not self.dragging then
			self.Glow:Hide()
		end
	end)
	mover:SetScript("OnDragStart", function(self)
		self.dragging = true
		self:StartMoving()
	end)
	mover:SetScript("OnDragStop", function(self)
		self.dragging = nil
		self:StopMovingOrSizing()
		SaveMover(self)
		if not self:IsMouseOver() then
			self.Glow:Hide()
		end
	end)
	mover:Hide()
	movers[kind] = mover
	return mover
end

local function FillMover(mover, sample)
	sample = sample or {}
	if mover.kind == "item" then
		local item = sample.item
		mover.Icon:SetTexture(item and C_Item.GetItemIconByID(item) or 134400)
		local name, _, quality = nil, nil, nil
		if item then
			name, _, quality = C_Item.GetItemInfo(item)
		end
		mover.ItemName:SetText(name or "")
		local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		if color and color.r then
			mover.ItemName:SetTextColor(color.r, color.g, color.b)
			mover.IconBorder:SetVertexColor(color.r, color.g, color.b)
		end
		mover.Label:SetText(sample.label or "")
	else
		mover.Icon:SetTexture(sample.icon or 134400)
		mover.Unlocked:SetText(sample.title or "")
		mover.Name:SetText(sample.name or "")
	end
end

local function PlaceMover(mover)
	local pos = CurrentPosition(mover.kind)
	mover:ClearAllPoints()
	mover:SetPoint("BOTTOM", UIParent, "BOTTOM", pos.x, pos.y)
end

-- Closing Options locks them: nothing is left on screen.
local optionsHooked
local function HookOptions()
	if SettingsPanel and not optionsHooked then
		optionsHooked = true
		SettingsPanel:HookScript("OnHide", function()
			if unlocked then
				Notify.SetToastsUnlocked(false)
			end
		end)
	end
end

function Notify.SetToastsUnlocked(on, samples)
	unlocked = on and true or false
	if unlocked then
		HookOptions()
		for kind in pairs(KINDS) do
			local mover = Mover(kind)
			FillMover(mover, samples and samples[kind])
			PlaceMover(mover)
			mover:Show()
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
	for _, mover in pairs(movers) do
		PlaceMover(mover)
	end
end

XpieUI:RegisterLib("Notify", 4, Notify)
