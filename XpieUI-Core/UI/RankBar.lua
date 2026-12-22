-- RankBar: a profession's skill bar, Blizzard's own (ProfessionsRankBarTemplate, Blizzard_Professions
-- 12.1.7, the bar at the top of a profession's Journal page), showing whichever skill line you give it.
-- Moved from Fishing For Fun's journal.
--   - ownerManagesEvents: it shows our line, not the open profession window's; its own expansion arrow
--     is hidden.
--   - The template is frameStrata="BACKGROUND"; the native page lifts its bar to HIGH (crafting.xml),
--     and without the same lift the window's art covers it. So it takes its parent's strata, 10 levels
--     up.
--   - Blizzard's template loads with Blizzard_Professions. Without it (a window of our own, the
--     profession window never opened) the bar is a plain status bar with the same text.
--
--   local RankBar = XpieUI:Lib("RankBar", 1)
--   local bar = RankBar:Create(parent)       -- 453 x 18 when plain; place it
--   bar:ShowSkillLine(skillLineID)           -- fills it from C_TradeSkillUI.GetProfessionInfoBySkillLineID;
--                                            -- no data, an unlearned line (0/0) or nil: hidden,
--                                            -- returns false
local RankBar = {}

local function ShowSkillLine(bar, skillLineID)
	local info = skillLineID and C_TradeSkillUI.GetProfessionInfoBySkillLineID(skillLineID)
	-- An unlearned line answers 0/0. Blizzard's bar never shows one (the profession window lists learned lines
	-- only): at 0 its fill mask has no width and draws the whole fill, its flare off to the right (seen in game
	-- 2026-12-22, "Outland Fishing 0/0"). No bar, as the game would have none.
	if not info or not info.maxSkillLevel or info.maxSkillLevel <= 0 then
		bar:Hide()
		return false
	end
	bar:Show()
	if bar.Update then
		bar:Update(info)
	else
		bar.Bar:SetMinMaxValues(0, math.max(1, info.maxSkillLevel))
		bar.Bar:SetValue(info.skillLevel)
		bar.Text:SetText(("%s %d/%d"):format(info.professionName, info.skillLevel, info.maxSkillLevel))
	end
	return true
end

function RankBar:Create(parent)
	local bar
	if ProfessionsRankBarMixin then
		bar = CreateFrame("Frame", nil, parent, "ProfessionsRankBarTemplate")
		bar.ownerManagesEvents = true -- it shows our skill line, not the profession window's
		bar:SetFrameStrata(parent:GetFrameStrata())
		bar:SetFrameLevel(parent:GetFrameLevel() + 10)
		if bar.ExpansionDropdownButton then
			bar.ExpansionDropdownButton:Hide()
		end
	else
		bar = CreateFrame("Frame", nil, parent)
		bar:SetSize(453, 18)
		bar.Bar = CreateFrame("StatusBar", nil, bar)
		bar.Bar:SetAllPoints()
		bar.Bar:SetStatusBarTexture("ui-castingbar-filling-applyingcrafting")
		bar.Text = bar.Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		bar.Text:SetPoint("CENTER")
	end
	bar.ShowSkillLine = ShowSkillLine
	return bar
end

XpieUI:RegisterLib("RankBar", 1, RankBar)
