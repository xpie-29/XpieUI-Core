-- Notify: messages for the player, worded and shown the way the game shows its own. The family rule:
-- nothing in game names XpieUI or an addon, so no chat prefix and no addon title.
--   local Notify = XpieUI:Lib("Notify", 3)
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

-- Toasts are the game's alert system (AlertFrame, Blizzard_FrameXML/Mainline/AlertFrames.lua, 12.1.7):
-- an addon may add its own queue with one of the game's toast templates and its own set-up function,
-- the way the game adds LootAlertSystem. Ours uses LootWonAlertFrameTemplate and the game's own
-- LootWonAlertFrame_SetUp (icon, name, quality border, glow, sound), then swaps the label. It shows
-- up to 6 at a time, like the loot toasts, and queues the rest. Hover shows the item's tooltip.
local itemToasts

local function SetUpItemToast(frame, link, label)
	LootWonAlertFrame_SetUp(frame, link, 1)
	frame.Label:SetText(label)
end

function Notify.ItemToast(item, label)
	if not (AlertFrame and AlertFrame.AddQueuedAlertFrameSubSystem and LootWonAlertFrame_SetUp) then
		Notify.Alert(label)
		return
	end
	itemToasts = itemToasts
		or AlertFrame:AddQueuedAlertFrameSubSystem("LootWonAlertFrameTemplate", SetUpItemToast, 6, math.huge)
	local link = type(item) == "number" and select(2, C_Item.GetItemInfo(item)) or item
	if type(link) == "number" or not link then
		link = ("item:%d"):format(item) -- not cached yet: the toast still finds the item by ID
	end
	itemToasts:AddAlert(link, label)
end

-- The achievement popup (AchievementAlertFrameTemplate), set up by us instead of AchievementAlertFrame_SetUp,
-- which needs a real achievement: the same art as the game's personal (non-guild) achievement, our two lines
-- and icon, no points shield (laid out as the game lays out an achievement with no points). frame.id stays
-- nil, so the template's click opens no achievement. The game plays its achievement sound from the event,
-- not the toast, and has no SOUNDKIT for it, so the caller picks one (none by default).
-- The template's shield runs AchievementShield_OnLoad, which lives in the achievement window
-- (Blizzard_AchievementUI, load on demand): like the game (AlertFrames.lua, ACHIEVEMENT_EARNED), load it first,
-- or the first popup warns "Unknown function AchievementShield_OnLoad".
local achievementToasts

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

function Notify.AchievementToast(info)
	if not (AlertFrame and AlertFrame.AddQueuedAlertFrameSubSystem) then
		Notify.Alert(("%s: %s"):format(info.title or "", info.name or ""))
		return
	end
	if not AchievementFrame and AchievementFrame_LoadUI then
		AchievementFrame_LoadUI()
	end
	achievementToasts = achievementToasts
		or AlertFrame:AddQueuedAlertFrameSubSystem("AchievementAlertFrameTemplate", SetUpAchievementToast, 2, 6)
	achievementToasts:AddAlert(info)
end

XpieUI:RegisterLib("Notify", 3, Notify)
