-- AchievementStyle: pieces drawn like the game's achievement window (Blizzard_AchievementUI 12.1.7), for an
-- addon's own milestones page. Only the game's own art, and none of the achievement window's templates or code:
-- those load with Blizzard_AchievementUI (load on demand), so each piece here is built from the same texture
-- files and atlases the window uses, which are always there.
--   Panel     the window's wood frame (atlases achievement-wood-nineslice-*) around the summary page's
--             parchment (Interface\AchievementFrame\UI-Achievement-AchievementBackground, top half).
--   Header    the summary page's header band, as behind "Recent Achievements" (UI-Achievement-RecentHeader).
--   Bar       the summary page's progress bar, as "Achievements Earned" (UI-Achievement-Header ends and middle,
--             the skills bar fill, a dark track), at any height.
--   Row       an achievement row (AchievementTemplate's look): horizontal parchment, title band, red border;
--             unearned: the desaturated parchment and band, grey border, greyed icon and shield, as the
--             window's Desaturate does. An icon in the achievement icon frame, a shield on the right.
--
--   local AS = XpieUI:Lib("AchievementStyle", 3)
--   local panel = AS:CreatePanel(parent)              -- place and size it; put content inside panel.Content
--   local header = AS:CreateHeader(parent, text)      -- 20 tall; header.Title, header.Right (right-aligned)
--   local bar = AS:CreateBar(parent, height)          -- bar.Label (left), bar.Text (right)
--   bar:SetProgress(value, max)
--   local row = AS:CreateRow(parent, height)          -- height: 84 by default, the window's row (v2);
--                                                     -- row.Icon, row.Name, row.Description, row.Date,
--                                                     -- row.Shield, row.ShieldText, row.ShieldSubText,
--                                                     -- row.Progress (a small Bar, hidden until used)
--   row:SetEarned(earned)                             -- full color, or the not-earned look
--   row:SetShieldAtlas(atlas, width, height)          -- default: ui-achievement-shield-nopoints, 60 x 56 (v2)
--   Laid out as the window's row (AchievementTemplate, Blizzard_AchievementUI.xml 12.1.7, v2): the icon top left,
--   the shield top right with the date under it, the name in the title band, the description under it.
--   local row = AS:CreateRow(parent, 62, "compact")  -- v3: a badge row (Jeremy's Legendary trophy row): no title
--                                                     -- band; 6 | icon ring 48 | 6 | name and description | 4 |
--                                                     -- badge 56 (the shield on top, the date under it) | 6.
--                                                     -- The name takes up to two lines, then "...".
--   row:CenterText()                                  -- compact: after setting the name and description, centers
--                                                     -- them together on the row's height
--   row.onEnter, row.onLeave = fn, fn                 -- called on hover (v2): the row shows the window's
--                                                     -- hover border itself, so don't set its OnEnter/OnLeave
--   row:SetProgress(value, max, text)                 -- the small bar under the description; nil hides it
local AS = {}
local Style = XpieUI:Lib("Style", 2)

local DIR = "Interface\\AchievementFrame\\"
-- Border colors from Blizzard_AchievementUI.lua (ACHIEVEMENT_RED_BORDER_COLOR, the Desaturate grey): its
-- globals only exist once that addon loads, so the values are copied.
local RED_BORDER = { 0.7, 0.15, 0.05 }
local GREY_BORDER = { 0.5, 0.5, 0.5 }
local PARCHMENT_INSET = 8

local WOOD = {
	TopLeftCorner = { atlas = "achievement-wood-nineslice-cornertopleft" },
	TopRightCorner = { atlas = "achievement-wood-nineslice-cornertopright" },
	BottomLeftCorner = { atlas = "achievement-wood-nineslice-cornerbottomleft" },
	BottomRightCorner = { atlas = "achievement-wood-nineslice-cornerbottomright" },
	TopEdge = { atlas = "_achievement-wood-nineslice-edgetop" },
	BottomEdge = { atlas = "_achievement-wood-nineslice-edgebottom" },
	LeftEdge = { atlas = "!achievement-wood-nineslice-edgeleft" },
	RightEdge = { atlas = "!achievement-wood-nineslice-edgeright" },
}

function AS:CreatePanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	local parchment = panel:CreateTexture(nil, "BACKGROUND")
	parchment:SetTexture(DIR .. "UI-Achievement-AchievementBackground")
	parchment:SetTexCoord(0, 1, 0, 0.5) -- the summary page shows the top half
	parchment:SetPoint("TOPLEFT", PARCHMENT_INSET, -PARCHMENT_INSET)
	parchment:SetPoint("BOTTOMRIGHT", -PARCHMENT_INSET, PARCHMENT_INSET)
	panel.Background = parchment
	local border = CreateFrame("Frame", nil, panel)
	border:SetAllPoints()
	border:SetFrameLevel(panel:GetFrameLevel() + 5)
	if NineSliceUtil then
		NineSliceUtil.ApplyLayout(border, WOOD)
	end
	panel.Border = border
	local content = CreateFrame("Frame", nil, panel)
	content:SetPoint("TOPLEFT", PARCHMENT_INSET, -PARCHMENT_INSET)
	content:SetPoint("BOTTOMRIGHT", -PARCHMENT_INSET, PARCHMENT_INSET)
	content:SetFrameLevel(border:GetFrameLevel() + 1)
	panel.Content = content
	return panel
end

function AS:CreateHeader(parent, text)
	local header = CreateFrame("Frame", nil, parent)
	header:SetHeight(20)
	local band = header:CreateTexture(nil, "BACKGROUND")
	band:SetTexture(DIR .. "UI-Achievement-RecentHeader")
	band:SetTexCoord(0, 1, 0, 0.71875)
	band:SetPoint("TOPLEFT", -20, 0)
	band:SetPoint("BOTTOMRIGHT", 20, 0)
	header.Band = band
	local title = header:CreateFontString(nil, "OVERLAY")
	Style:ApplyFont(title, "header")
	title:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
	title:SetPoint("CENTER")
	title:SetText(text)
	header.Title = title
	local right = header:CreateFontString(nil, "OVERLAY")
	Style:ApplyFont(right, "small")
	right:SetPoint("RIGHT", -28, 0)
	right:SetJustifyH("RIGHT")
	header.Right = right
	return header
end

local function SetProgress(bar, value, max)
	max = math.max(1, max or 1)
	bar:SetMinMaxValues(0, max)
	bar:SetValue(math.max(0, math.min(value or 0, max)))
	bar.value, bar.max = value, max
end

-- The summary bar is 21 tall in the window; its end caps scale with the height asked for.
function AS:CreateBar(parent, height)
	height = height or 21
	local scale = height / 21
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetHeight(height)
	bar:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
	bar:SetStatusBarColor(0, 1, 0)
	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(0, 0, 0, 0.5)
	track:SetAllPoints()
	bar.Track = track
	local left = bar:CreateTexture(nil, "OVERLAY")
	left:SetTexture(DIR .. "UI-Achievement-Header")
	left:SetTexCoord(0.423828125, 0.486, 0.56640625, 0.75)
	left:SetSize(32 * scale, 48 * scale)
	left:SetPoint("TOPLEFT", -15 * scale, 16 * scale)
	local right = bar:CreateTexture(nil, "OVERLAY")
	right:SetTexture(DIR .. "UI-Achievement-Header")
	right:SetTexCoord(0.486, 0.423828125, 0.56640625, 0.75)
	right:SetSize(32 * scale, 48 * scale)
	right:SetPoint("TOPRIGHT", 15 * scale, 16 * scale)
	local middle = bar:CreateTexture(nil, "OVERLAY")
	middle:SetTexture(DIR .. "UI-Achievement-Header")
	middle:SetTexCoord(0.889224609375, 0.486, 0.56640625, 0.75)
	middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
	middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
	bar.BorderLeft, bar.BorderRight, bar.BorderMiddle = left, right, middle
	local label = bar:CreateFontString(nil, "OVERLAY")
	Style:ApplyFont(label, height >= 30 and "header" or "body")
	label:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
	label:SetPoint("LEFT", 6 * scale, 0)
	bar.Label = label
	local text = bar:CreateFontString(nil, "OVERLAY")
	Style:ApplyFont(text, height >= 30 and "header" or "body")
	text:SetTextColor(HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	text:SetPoint("RIGHT", -5 * scale, 0)
	bar.Text = text
	bar.SetProgress = SetProgress
	SetProgress(bar, 0, 1)
	return bar
end

-- The small bar under a not-earned row's description, as the window's AchievementProgressBarTemplate
-- (Blizzard_AchievementUI.xml 12.1.7): 212 x 14, the 0.6 green UI-StatusBar fill on a 40% black track, framed by
-- UI-Achievement-ProgressBar-Border in three pieces (6 out at the sides, 5 above and below), the text centered.
local PROGRESS_BORDER = DIR .. "UI-Achievement-ProgressBar-Border"
local function CreateSmallBar(parent)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetSize(212, 14)
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar:SetStatusBarColor(0, 0.6, 0, 1)
	local fill = bar:GetStatusBarTexture()
	if fill and fill.SetDrawLayer then
		fill:SetDrawLayer("BORDER")
	end
	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(0, 0, 0, 0.4)
	track:SetAllPoints()
	bar.Track = track
	local left = bar:CreateTexture(nil, "ARTWORK")
	left:SetTexture(PROGRESS_BORDER)
	left:SetTexCoord(0, 0.0625, 0, 0.75)
	left:SetWidth(16)
	left:SetPoint("TOPLEFT", -6, 5)
	left:SetPoint("BOTTOMLEFT", -6, -5)
	local right = bar:CreateTexture(nil, "ARTWORK")
	right:SetTexture(PROGRESS_BORDER)
	right:SetTexCoord(0.812, 0.8745, 0, 0.75)
	right:SetWidth(16)
	right:SetPoint("TOPRIGHT", 6, 5)
	right:SetPoint("BOTTOMRIGHT", 6, -5)
	local center = bar:CreateTexture(nil, "ARTWORK")
	center:SetTexture(PROGRESS_BORDER)
	center:SetTexCoord(0.0625, 0.812, 0, 0.75)
	center:SetPoint("TOPLEFT", left, "TOPRIGHT")
	center:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
	bar.BorderLeft, bar.BorderRight, bar.BorderCenter = left, right, center
	local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetPoint("CENTER", 0, 0)
	bar.Text = text
	bar.SetProgress = SetProgress
	bar:Hide()
	return bar
end

local function SetEarned(row, earned)
	row.earned = earned and true or false
	if earned then
		row.Background:SetTexture(DIR .. "UI-Achievement-Parchment-Horizontal")
		row.TitleBar:SetTexCoord(0, 1, 0.66015625, 0.73828125)
		row:SetBackdropBorderColor(unpack(RED_BORDER))
		row.Name:SetTextColor(1, 1, 1)
		row.Description:SetTextColor(0, 0, 0, 1)
		row.Description:SetShadowOffset(0, 0)
	else
		row.Background:SetTexture(DIR .. "UI-Achievement-Parchment-Horizontal-Desaturated")
		row.TitleBar:SetTexCoord(0, 1, 0.91796875, 0.99609375)
		row:SetBackdropBorderColor(unpack(GREY_BORDER))
		row.Name:SetTextColor(0.65, 0.65, 0.65)
		row.Description:SetTextColor(1, 1, 1, 1)
		row.Description:SetShadowOffset(1, -1)
	end
	row.Icon:SetDesaturated(not earned)
	row.IconFrame:SetDesaturated(not earned)
	if row.shieldAtlas == "ui-achievement-shield-nopoints" or row.shieldAtlas == "ui-achievement-shield-nopoints-desaturated" then
		row.shieldAtlas = earned and "ui-achievement-shield-nopoints" or "ui-achievement-shield-nopoints-desaturated"
		row.Shield:SetAtlas(row.shieldAtlas)
	else
		row.Shield:SetDesaturated(not earned)
	end
end

local function SetShieldAtlas(row, atlas, width, height)
	row.shieldAtlas = atlas
	row.Shield:SetAtlas(atlas)
	row.Shield:SetSize(width or 60, height or 56)
end

-- The achievement window's hover border (AchievementTemplate's Highlight, Blizzard_AchievementUI.xml 12.1.7): the
-- reputation bar's highlight in 8 pieces, added, just outside the row's edge.
local HIGHLIGHT = "Interface\\PaperDollInfoFrame\\UI-Character-ReputationBar-Highlight"
local HIGHLIGHT_PIECES = {
	TopLeft = { 16, 16, "TOPLEFT", -1, 2, 0.06640625, 0, 0.4375, 0.65625 },
	BottomLeft = { 16, 16, "BOTTOMLEFT", -1, -2, 0.06640625, 0, 0.65625, 0.4375 },
	TopRight = { 16, 16, "TOPRIGHT", 1, 2, 0, 0.06640625, 0.4375, 0.65625 },
	BottomRight = { 16, 16, "BOTTOMRIGHT", 1, -2, 0, 0.06640625, 0.65625, 0.4375 },
}
local function CreateHighlight(row)
	local highlight = CreateFrame("Frame", nil, row)
	highlight:SetAllPoints()
	highlight:EnableMouse(false)
	highlight:SetFrameLevel(row:GetFrameLevel() + 5)
	highlight:Hide()
	local pieces = {}
	local function Piece(coords)
		local t = highlight:CreateTexture(nil, "OVERLAY")
		t:SetTexture(HIGHLIGHT)
		t:SetBlendMode("ADD")
		t:SetTexCoord(unpack(coords))
		return t
	end
	for key, def in pairs(HIGHLIGHT_PIECES) do
		local t = Piece({ def[6], def[7], def[8], def[9] })
		t:SetSize(def[1], def[2])
		t:SetPoint(def[3], def[4], def[5])
		pieces[key] = t
	end
	local function Span(coords, a, aPoint, b, bPoint)
		local t = Piece(coords)
		t:SetPoint("TOPLEFT", a, aPoint)
		t:SetPoint("BOTTOMRIGHT", b, bPoint)
	end
	Span({ 0, 0.015, 0.4375, 0.65625 }, pieces.TopLeft, "TOPRIGHT", pieces.TopRight, "BOTTOMLEFT")
	Span({ 0, 0.015, 0.65625, 0.4375 }, pieces.BottomLeft, "TOPRIGHT", pieces.BottomRight, "BOTTOMLEFT")
	Span({ 0.06640625, 0, 0.65625, 0.6 }, pieces.TopLeft, "BOTTOMLEFT", pieces.BottomLeft, "TOPRIGHT")
	Span({ 0, 0.06640625, 0.65625, 0.6 }, pieces.TopRight, "BOTTOMLEFT", pieces.BottomRight, "TOPRIGHT")
	return highlight
end

local function RowOnEnter(row)
	row.Highlight:Show()
	if row.onEnter then
		row.onEnter(row)
	end
end

local function RowOnLeave(row)
	row.Highlight:Hide()
	if row.onLeave then
		row.onLeave(row)
	end
end

local function SetRowProgress(row, value, max, text)
	if value == nil then
		row.Progress:Hide()
		return
	end
	row.Progress:SetProgress(value, max)
	row.Progress.Text:SetText(text or ("%d / %d"):format(value, max))
	row.Progress:Show()
end

-- The compact layout (v3), from the window's pieces: everything the row already has, placed again.
local COMPACT_SIDE, COMPACT_GAP, COMPACT_RING, COMPACT_BADGE = 6, 6, 48, 56
local function CenterText(row)
	local nameH = row.Name:GetStringHeight() or 0
	local descH = row.Description:GetText() and row.Description:GetText() ~= "" and (row.Description:GetStringHeight() or 0) or 0
	local block = nameH + (descH > 0 and 2 + descH or 0)
	local top = -math.floor((row.rowHeight - block) / 2 + 0.5)
	row.Name:ClearAllPoints()
	row.Name:SetPoint("TOPLEFT", COMPACT_SIDE + COMPACT_RING + COMPACT_GAP, top)
	row.Name:SetPoint("TOPRIGHT", -(COMPACT_SIDE + COMPACT_BADGE + 4), top)
end

local function Compact(row)
	row.TitleBar:Hide()
	row.IconHolder:ClearAllPoints()
	row.IconHolder:SetSize(COMPACT_RING, COMPACT_RING)
	row.IconHolder:SetPoint("LEFT", COMPACT_SIDE, 0)
	-- the window's 50 icon in its 72 ring, at 48
	row.Icon:SetSize(COMPACT_RING * 50 / 72, COMPACT_RING * 50 / 72)
	row.Icon:SetPoint("CENTER", 0, 2 * COMPACT_RING / 72)
	row.IconFrame:SetSize(COMPACT_RING, COMPACT_RING)
	row.IconFrame:SetPoint("CENTER", -COMPACT_RING / 72, 2 * COMPACT_RING / 72)
	row.ShieldHolder:ClearAllPoints()
	row.ShieldHolder:SetSize(COMPACT_BADGE, row.rowHeight)
	row.ShieldHolder:SetPoint("RIGHT", -COMPACT_SIDE, 0)
	row.Shield:ClearAllPoints()
	row.Shield:SetPoint("TOP", 0, -3)
	row.Date:ClearAllPoints()
	row.Date:SetPoint("BOTTOM", 0, 4)
	row.Name:SetFontObject("GameFontHighlight")
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(true)
	row.Name:SetMaxLines(2)
	row.Description:ClearAllPoints()
	row.Description:SetPoint("TOPLEFT", row.Name, "BOTTOMLEFT", 0, -2)
	row.Description:SetPoint("TOPRIGHT", row.Name, "BOTTOMRIGHT", 0, -2)
	row.Description:SetJustifyH("LEFT")
	row.Description:SetWordWrap(false)
	row.Description:SetMaxLines(1)
	row.CenterText = CenterText
	CenterText(row)
end

function AS:CreateRow(parent, height, style)
	height = height or 84 -- ACHIEVEMENTBUTTON_COLLAPSEDHEIGHT
	local row = CreateFrame("Button", nil, parent, "TooltipBorderBackdropTemplate")
	row:SetHeight(height)
	row.rowHeight = height
	local background = row:CreateTexture(nil, "BACKGROUND")
	background:SetPoint("TOPLEFT", 3, -3)
	background:SetPoint("BOTTOMRIGHT", -3, 3)
	background:SetTexCoord(0, 1, math.max(0, 1 - height / 256), 1) -- UpdateBackgroundForHeight
	row.Background = background
	local titleBar = row:CreateTexture(nil, "ARTWORK")
	titleBar:SetTexture(DIR .. "UI-Achievement-Borders")
	titleBar:SetHeight(24)
	titleBar:SetPoint("TOPLEFT", 5, -4)
	titleBar:SetPoint("TOPRIGHT", -5, -4)
	titleBar:SetAlpha(0.8)
	row.TitleBar = titleBar

	-- The icon: AchievementIconFrameTemplate's 60 square at 8, -9, a 50 icon in the 72 ring.
	local iconHolder = CreateFrame("Frame", nil, row)
	row.IconHolder = iconHolder
	iconHolder:SetSize(60, 60)
	iconHolder:SetPoint("TOPLEFT", 8, -9)
	local icon = iconHolder:CreateTexture(nil, "ARTWORK", nil, 1)
	icon:SetSize(50, 50)
	icon:SetPoint("CENTER", 0, 3)
	row.Icon = icon
	local iconFrame = iconHolder:CreateTexture(nil, "OVERLAY")
	iconFrame:SetAtlas("ui-achievement-iconframe")
	iconFrame:SetSize(72, 72)
	iconFrame:SetPoint("CENTER", -1, 2)
	row.IconFrame = iconFrame

	-- The shield: the window's 64 square at -6, 0, the art 6 down inside it; the points in its middle, the
	-- date under it (DateCompleted: its top 6 up into the square's bottom).
	local shieldHolder = CreateFrame("Frame", nil, row)
	row.ShieldHolder = shieldHolder
	shieldHolder:SetSize(64, 64)
	shieldHolder:SetPoint("TOPRIGHT", -6, 0)
	local shield = shieldHolder:CreateTexture(nil, "ARTWORK", nil, 1)
	shield:SetPoint("TOP", 0, -6)
	row.Shield = shield
	local shieldText = shieldHolder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	shieldText:SetPoint("CENTER", shield, "CENTER", 0, 2)
	row.ShieldText = shieldText
	local shieldSub = shieldHolder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	shieldSub:SetPoint("TOP", shieldText, "BOTTOM", 0, 0)
	row.ShieldSubText = shieldSub
	local date = shieldHolder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	date:SetSize(100, 14)
	date:SetPoint("TOP", shieldHolder, "BOTTOM", -2, 6)
	row.Date = date

	-- The name in the title band; the description 30 from the top, between the icon and the shield.
	local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium")
	name:SetPoint("TOP", titleBar, "TOP", 0, -2)
	name:SetPoint("LEFT", iconHolder, "RIGHT", 10, 0)
	name:SetPoint("RIGHT", shieldHolder, "LEFT", -10, 0)
	name:SetWordWrap(false)
	row.Name = name
	local description = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	description:SetPoint("TOP", 0, -30)
	description:SetPoint("LEFT", iconHolder, "RIGHT", 10, 0)
	description:SetPoint("RIGHT", shieldHolder, "LEFT", -10, 0)
	description:SetWordWrap(true)
	description:SetMaxLines(2)
	row.Description = description
	local progress = CreateSmallBar(row)
	progress:SetPoint("TOP", description, "BOTTOM", 0, -8) -- the border sits 5 above the bar
	row.Progress = progress

	row.Highlight = CreateHighlight(row)
	row:SetScript("OnEnter", RowOnEnter)
	row:SetScript("OnLeave", RowOnLeave)
	row.SetEarned, row.SetShieldAtlas, row.SetProgress = SetEarned, SetShieldAtlas, SetRowProgress
	SetShieldAtlas(row, "ui-achievement-shield-nopoints")
	SetEarned(row, true)
	row.CenterText = function() end
	if style == "compact" then
		Compact(row)
	end
	return row
end

XpieUI:RegisterLib("AchievementStyle", 3, AS)
