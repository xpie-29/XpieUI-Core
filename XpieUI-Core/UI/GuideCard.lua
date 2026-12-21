-- GuideCard: a field-guide page in a window of its own, opened beside another window (Fishing For Fun's
-- journal cards). Moved from Fishing For Fun's journal and given its look there.
--   - The frame is ButtonFrameTemplate (title bar, portrait circle, close button); Escape closes it.
--   - The page is a quest parchment: Blizzard's questbg-* atlases (UiTextureAtlasMember, 12.1.7), the
--     ones the quest frame themes profession quests with (questbg-fishing, questbg-cooking, ...).
--   - Text uses the quest frame's fonts (QuestTitleFont, QuestFont, QuestFontNormalSmall) and its
--     "Parchment" text and title colors (GetMaterialTextColors, Blizzard_Colors 12.1.7).
--   - The page scrolls with the mouse wheel when it's taller than the window.
--
--   local GuideCard = XpieUI:Lib("GuideCard", 1)
--   local card = GuideCard:Create("MyAddon_Card", 320)  -- hidden until Place
--   card:SetPage({
--     title = "Raw Loch Frenzy", icon = fileID,         -- window title and portrait; title also heads the page
--     background = "questbg-fishing",                   -- optional parchment atlas (default questbg-parchment)
--     status = "Not caught yet.",                       -- optional, muted, under the page heading
--     sections = {                                      -- blocks in order; heading optional
--       { lines = { "Caught 3 times." } },
--       { heading = "Personal best", lines = { "1.94 lb in Elwynn Forest", { text = "By Xpie", muted = true } } },
--     },
--   })
--   card:Place(otherFrame)                              -- shown to its right, as tall as it
-- card.rows: the page's shown font strings, in order (for tests).
local GuideCard = {}

local DEFAULT_BACKGROUND = "questbg-parchment"
local PAD = 16          -- page margin
local LINE_GAP = 4      -- between lines of a section
local SECTION_GAP = 14  -- before a section heading
local MUTED_ALPHA = 0.7
local SCROLL_STEP = 40

-- Parchment colors, from the game when it has them. The fallbacks are 12.1.7's values.
local function ParchmentColors()
	if GetMaterialTextColors then
		local text, title = GetMaterialTextColors("Parchment")
		if text and title then
			return text, title
		end
	end
	return { 0.18, 0.12, 0.06 }, { 0, 0, 0 }
end

local function Font(name)
	return _G[name] and name or "GameFontHighlight"
end

-- Font strings are reused from page to page; the ones a shorter page doesn't need are hidden.
local function Row(card, index, font)
	local row = card.pool[index]
	if not row then
		row = card.content:CreateFontString(nil, "OVERLAY")
		row:SetJustifyH("LEFT")
		row:SetJustifyV("TOP")
		card.pool[index] = row
	end
	row:SetFontObject(Font(font))
	row:ClearAllPoints()
	row:Show()
	return row
end

local function SetPage(card, page)
	local textColor, titleColor = ParchmentColors()
	card:SetTitle(page.title or "")
	card:SetPortraitToAsset(page.icon or 134400)
	card.background = page.background or DEFAULT_BACKGROUND
	card.Page:SetAtlas(card.background)

	local width = card.scroll:GetWidth() - PAD * 2
	if width <= 0 then
		width = card:GetWidth() - 30 - PAD * 2
	end
	local rows, y = {}, PAD
	local function Add(text, font, color, alpha, gapBefore)
		local row = Row(card, #rows + 1, font)
		y = y + (#rows > 0 and gapBefore or 0)
		row:SetPoint("TOPLEFT", PAD, -y)
		row:SetWidth(width)
		row:SetTextColor(color[1], color[2], color[3], alpha or 1)
		row:SetText(text)
		y = y + row:GetStringHeight()
		rows[#rows + 1] = row
		return row
	end

	Add(page.title or "", "QuestTitleFont", titleColor)
	if page.status then
		Add(page.status, "QuestFontNormalSmall", textColor, MUTED_ALPHA, LINE_GAP)
	end
	for _, section in ipairs(page.sections or {}) do
		local first = true
		if section.heading then
			Add(section.heading, "QuestTitleFont", titleColor, 1, SECTION_GAP)
			first = false
		end
		for _, line in ipairs(section.lines or {}) do
			local text, muted = line, false
			if type(line) == "table" then
				text, muted = line.text, line.muted
			end
			Add(text, muted and "QuestFontNormalSmall" or "QuestFont", textColor,
				muted and MUTED_ALPHA or 1, first and SECTION_GAP or LINE_GAP)
			first = false
		end
	end
	for i = #rows + 1, #card.pool do
		card.pool[i]:Hide()
	end
	card.rows = rows
	card.content:SetSize(width + PAD * 2, y + PAD)
	card.scroll:SetVerticalScroll(0)
end

local function Place(card, anchor)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
	card:SetHeight(anchor:GetHeight())
	card:Show()
end

function GuideCard:Create(name, width)
	local card = CreateFrame("Frame", name, UIParent, "ButtonFrameTemplate")
	card:SetSize(width or 320, 420)
	card:SetFrameStrata("HIGH")
	card:SetToplevel(true)
	card:Hide()
	ButtonFrameTemplate_HideButtonBar(card)
	if name then
		table.insert(UISpecialFrames, name)
	end

	-- The parchment fills the inset; the page scrolls over it.
	card.Page = card.Inset:CreateTexture(nil, "BACKGROUND", nil, 1)
	card.Page:SetPoint("TOPLEFT", 3, -3)
	card.Page:SetPoint("BOTTOMRIGHT", -3, 3)

	card.scroll = CreateFrame("ScrollFrame", nil, card.Inset)
	card.scroll:SetPoint("TOPLEFT", 3, -3)
	card.scroll:SetPoint("BOTTOMRIGHT", -3, 3)
	card.content = CreateFrame("Frame", nil, card.scroll)
	card.content:SetSize(1, 1)
	card.scroll:SetScrollChild(card.content)
	card.scroll:EnableMouseWheel(true)
	card.scroll:SetScript("OnMouseWheel", function(scroll, delta)
		local max = math.max(0, card.content:GetHeight() - scroll:GetHeight())
		scroll:SetVerticalScroll(math.min(max, math.max(0, scroll:GetVerticalScroll() - delta * SCROLL_STEP)))
	end)

	card.pool, card.rows = {}, {}
	card.SetPage = SetPage
	card.Place = Place
	return card
end

XpieUI:RegisterLib("GuideCard", 1, GuideCard)
