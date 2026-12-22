-- StandingBar: a progress bar drawn like the game's reputation and experience bar (the bar along the bottom
-- of the screen, Blizzard_StatusTrackingBar 12.1.7): its frame (UI-HUD-ExperienceBar-Frame, 571 x 17), its
-- dark background and a reputation fill (UI-HUD-ExperienceBar-Fill-Reputation-Faction-*, 563 x 9, 4 in from
-- the frame on every side). Like the game's bar it shows its text only while the mouse is over it, and an
-- addon can add a tooltip. Any width: the art stretches. For Fishing For Fun's rank bar on the fishing log.
--
--   local StandingBar = XpieUI:Lib("StandingBar", 1)
--   local bar = StandingBar:Create(parent)            -- 17 tall; set its width and place it
--   bar:SetProgress(value, max, color)                -- color: "green" (default), "blue", "yellow",
--                                                     -- "orange" or "red", the game's reputation fills
--   bar:SetText(text)                                 -- shown on the bar while hovered
--   bar:SetTooltip(function(tooltip) ... end)         -- fills GameTooltip on hover (owner set, shown after)
local StandingBar = {}

local FRAME_HEIGHT, INSET = 17, 4
local FILLS = {
	green = "UI-HUD-ExperienceBar-Fill-Reputation-Faction-Green",
	blue = "UI-HUD-ExperienceBar-Fill-Reputation-Faction-Blue",
	yellow = "UI-HUD-ExperienceBar-Fill-Reputation-Faction-Yellow",
	orange = "UI-HUD-ExperienceBar-Fill-Reputation-Faction-Orange",
	red = "UI-HUD-ExperienceBar-Fill-Reputation-Faction-Red",
}

local function SetProgress(bar, value, max, color)
	max = math.max(1, max or 1)
	bar.StatusBar:SetMinMaxValues(0, max)
	bar.StatusBar:SetValue(math.max(0, math.min(value or 0, max)))
	bar.StatusBar:SetStatusBarTexture(FILLS[color] or FILLS.green)
	bar.value, bar.max, bar.color = value, max, color or "green"
end

local function SetText(bar, text)
	bar.Text:SetText(text)
end

local function SetTooltip(bar, fill)
	bar.fillTooltip = fill
end

local function OnEnter(bar)
	bar.Text:Show()
	if bar.fillTooltip then
		GameTooltip:SetOwner(bar, "ANCHOR_TOP")
		bar.fillTooltip(GameTooltip)
		GameTooltip:Show()
	end
end

local function OnLeave(bar)
	bar.Text:Hide()
	if bar.fillTooltip then
		GameTooltip:Hide()
	end
end

function StandingBar:Create(parent)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(FRAME_HEIGHT)

	local status = CreateFrame("StatusBar", nil, bar)
	status:SetPoint("TOPLEFT", INSET, -INSET)
	status:SetPoint("BOTTOMRIGHT", -INSET, INSET)
	local background = status:CreateTexture(nil, "BACKGROUND")
	background:SetAtlas("UI-HUD-ExperienceBar-Background")
	background:SetAllPoints()
	bar.StatusBar, bar.Background = status, background

	-- The frame goes over the fill, as the game's container draws it (OVERLAY).
	local overlay = CreateFrame("Frame", nil, bar)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(status:GetFrameLevel() + 2)
	local frameTexture = overlay:CreateTexture(nil, "OVERLAY")
	frameTexture:SetAtlas("UI-HUD-ExperienceBar-Frame")
	frameTexture:SetAllPoints()
	bar.BarFrameTexture = frameTexture

	local text = overlay:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
	text:SetPoint("CENTER", 0, 1)
	text:Hide()
	bar.Text = text

	bar.SetProgress, bar.SetText, bar.SetTooltip = SetProgress, SetText, SetTooltip
	bar:EnableMouse(true)
	bar:SetScript("OnEnter", OnEnter)
	bar:SetScript("OnLeave", OnLeave)
	SetProgress(bar, 0, 1)
	return bar
end

XpieUI:RegisterLib("StandingBar", 1, StandingBar)
