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
--   local AS = XpieUI:Lib("AchievementStyle", 2)
--   local panel = AS:CreatePanel(parent)              -- place and size it; put content inside panel.Content
--   local header = AS:CreateHeader(parent, text)      -- 20 tall; header.Title, header.Right (right-aligned)
--   local bar = AS:CreateBar(parent, height)          -- bar.Label (left), bar.Text (right)
--   bar:SetProgress(value, max)
--   local row = AS:CreateRow(parent, height)          -- row.Icon, row.Name, row.Description, row.Date,
--                                                     -- row.Shield, row.ShieldText, row.ShieldSubText,
--                                                     -- row.Progress (a small Bar, hidden until used)
--   row:SetEarned(earned)                             -- full color, or the not-earned look
--   row:SetShieldAtlas(atlas, width, height)          -- default: ui-achievement-shield-nopoints, 34 x 32;
--                                                     -- width and height set its shape: the shield fills
--                                                     -- the row's height (6 clear above and below) (v2)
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

-- The small bar under a not-earned row's description: the skills bar fill on a dark track, its text centered.
local function CreateSmallBar(parent)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetSize(200, 11)
	bar:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
	bar:SetStatusBarColor(0, 0.6, 0)
	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(0, 0, 0, 0.6)
	track:SetAllPoints()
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

-- The shield fills the row's height, 6 clear above and below (Jeremy: not small and low in the corner).
local SHIELD_PAD = 6
local function SetShieldAtlas(row, atlas, width, height)
	row.shieldAtlas = atlas
	row.Shield:SetAtlas(atlas)
	local h = row.rowHeight - 2 * SHIELD_PAD
	row.Shield:SetSize(h * (width or 34) / (height or 32), h)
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

function AS:CreateRow(parent, height)
	height = height or 60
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

	local iconSize = math.floor(height * 0.75)
	local icon = row:CreateTexture(nil, "ARTWORK", nil, 1)
	icon:SetSize(iconSize, iconSize)
	icon:SetPoint("LEFT", 8, 0)
	row.Icon = icon
	local iconFrame = row:CreateTexture(nil, "OVERLAY")
	iconFrame:SetAtlas("ui-achievement-iconframe")
	iconFrame:SetPoint("CENTER", icon, "CENTER", -1, 2)
	iconFrame:SetSize(iconSize * 74 / 52, iconSize * 74 / 52) -- the frame's ring is 74 around a 52 icon
	row.IconFrame = iconFrame

	local shield = row:CreateTexture(nil, "ARTWORK", nil, 1)
	shield:SetPoint("RIGHT", -10, 0)
	row.Shield = shield
	local shieldText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	shieldText:SetPoint("CENTER", shield, "CENTER", 0, 4)
	row.ShieldText = shieldText
	local shieldSub = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	shieldSub:SetPoint("TOP", shieldText, "BOTTOM", 0, 0)
	row.ShieldSubText = shieldSub
	-- The date: low on the right, over the shield's foot, as the window shows it.
	local date = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	date:SetPoint("BOTTOM", shield, "BOTTOM", 0, 2)
	row.Date = date

	local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	name:SetPoint("TOP", titleBar, "TOP", 0, -5)
	name:SetPoint("LEFT", icon, "RIGHT", 10, 0)
	name:SetPoint("RIGHT", shield, "LEFT", -10, 0)
	name:SetWordWrap(false)
	row.Name = name
	local description = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	description:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -6)
	description:SetPoint("TOPRIGHT", name, "BOTTOMRIGHT", 0, -6)
	description:SetWordWrap(false)
	row.Description = description
	local progress = CreateSmallBar(row)
	progress:SetPoint("TOP", description, "BOTTOM", 0, -3)
	row.Progress = progress

	row.Highlight = CreateHighlight(row)
	row:SetScript("OnEnter", RowOnEnter)
	row:SetScript("OnLeave", RowOnLeave)
	row.SetEarned, row.SetShieldAtlas, row.SetProgress = SetEarned, SetShieldAtlas, SetRowProgress
	SetShieldAtlas(row, "ui-achievement-shield-nopoints")
	SetEarned(row, true)
	return row
end

XpieUI:RegisterLib("AchievementStyle", 2, AS)
