-- StatsList: a scrolling list of collapsible sections with label/value rows, the way Blizzard's own
-- windows show stats. Moved from Fishing For Fun's fishing log.
--   - Section headers: the Reputation window's header art (Options_ListExpand_* left cap, stretched
--     middle, right cap with + when collapsed and - when open, as ReputationHeaderTemplate uses).
--   - Rows: like the Character window's stats pane (CharacterStatFrameTemplate, CharacterFrame.xml
--     12.1.7): "Label:" (StatsList.Label, Blizzard's STAT_FORMAT) and a faint
--     UI-Character-Info-Line-Bounce stripe behind every other row.
-- Checked against Blizzard's 12.1.7 UI source (Blizzard_UIPanels_Game ReputationFrame.xml,
-- CharacterFrame.xml).
--
--   local StatsList = XpieUI:Lib("StatsList", 1)
--   local list = StatsList:Create(parent, {
--     fonts = { header = fontObject, text = fontObject },  -- e.g. from Style:CreateFont
--     spacing = function() return 8 end,     -- px added to each line (a "line spacing" setting)
--     collapsed = function() return t end,   -- table: collapsed[sectionID] = true, kept by the caller
--     onToggle = function(sectionID) end,    -- after a header click changed collapsed (default: redraw)
--   })
--   list:SetSections({ { id = "session", title = "Session", rows = { row, ... } }, ... })
--   list:Redraw()          the last sections again (after a font or spacing change)
--   list:GetMetrics()      { header = px, row = px }: line heights for the fonts and spacing in use
-- A row is one of:
--   { left = text, right = text|nil }   text at the left, a value kept whole at the right (the left
--                                        text is shortened when it doesn't fit)
--   { left = StatsList.Label("Pole"), right = value, extra = "+5", stat = true }
--                                        "Label: value", the value left-justified after its label and
--                                        shortened when long; extra (a bonus, a timer) stays whole at
--                                        the right edge
--   { cells = { { left, right }, { left, right } } }   two "Label: value" columns split at the middle
-- Frames are named for tests: headers have .Name/.Left/.Middle/.Right, rows .Left/.Right/.Left2/
-- .Right2/.Extra/.Stripe.
local StatsList = {}
local ListMixin = {}

local ROW_INDENT = 18  -- rows start a character past their header's text (which sits 10 in)
local ROW_PAD = 4      -- right edge
local COLUMN_GAP = 12  -- between the two columns of a two-column row
local CAP_WIDTH = 12
local STRIPE_ATLAS, STRIPE_ALPHA = "UI-Character-Info-Line-Bounce", 0.3

-- A stat label, with Blizzard's own "%s:" (STAT_FORMAT) so it reads as a changing value.
function StatsList.Label(text)
	return (STAT_FORMAT or "%s:"):format(text)
end

-- Width of an atlas at its own size, so caps keep their shape when the header's height changes.
local function AtlasWidth(atlas)
	local info = C_Texture.GetAtlasInfo(atlas)
	return info and info.width or CAP_WIDTH
end

local function FontSize(font)
	return select(2, font:GetFont())
end

function ListMixin:GetMetrics()
	local spacing = self.opts.spacing and self.opts.spacing() or 8
	return {
		-- The Reputation window's 26 px headers at 12 pt and spacing 8.
		header = math.max(16, FontSize(self.opts.fonts.header) + spacing + 6),
		row = FontSize(self.opts.fonts.text) + spacing,
	}
end

local function InitHeader(list, header, data)
	if not header.Name then
		header.Left = header:CreateTexture(nil, "BACKGROUND")
		header.Left:SetAtlas("Options_ListExpand_Left")
		header.Left:SetPoint("TOPLEFT")
		header.Left:SetPoint("BOTTOMLEFT")
		header.Left:SetWidth(AtlasWidth("Options_ListExpand_Left"))
		header.Right = header:CreateTexture(nil, "BACKGROUND")
		header.Right:SetPoint("TOPRIGHT")
		header.Right:SetPoint("BOTTOMRIGHT")
		header.Highlight = header:CreateTexture(nil, "HIGHLIGHT")
		header.Highlight:SetAllPoints()
		header.Highlight:SetColorTexture(1, 1, 1, 0.06)
		header.Middle = header:CreateTexture(nil, "BACKGROUND")
		header.Middle:SetAtlas("_Options_ListExpand_Middle")
		header.Middle:SetPoint("TOPLEFT", header.Left, "TOPRIGHT")
		header.Middle:SetPoint("BOTTOMRIGHT", header.Right, "BOTTOMLEFT")
		header.Name = header:CreateFontString(nil, "OVERLAY")
		header.Name:SetFontObject(list.opts.fonts.header)
		header.Name:SetJustifyH("LEFT")
		header.Name:SetWordWrap(false)
		header.Name:SetPoint("LEFT", 10, 0)
		header.Name:SetPoint("RIGHT", header.Right, "LEFT")
		header:SetScript("OnClick", function(self)
			list:Toggle(self.sectionID)
		end)
	end
	header.sectionID = data.id
	header.Name:SetText(data.title)
	local cap = data.collapsed and "Options_ListExpand_Right" or "Options_ListExpand_Right_Expanded"
	header.Right:SetAtlas(cap)
	header.Right:SetWidth(AtlasWidth(cap))
end

local function RowText(list, row, justify)
	local text = row:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(list.opts.fonts.text)
	text:SetJustifyH(justify)
	text:SetWordWrap(false)
	return text
end

-- One label + value pair between two x offsets from the row's left and right edges (a value of
-- nil leaves the label the whole width). Stat rows (data.stat) keep the label whole and shorten a
-- long value; other rows keep the value whole and shorten the text on the left.
local function PlaceCell(row, label, value, data, leftAnchor, leftX, rightAnchor, rightX)
	label:ClearAllPoints()
	value:ClearAllPoints()
	label:SetText(data.left or "")
	value:SetText(data.right or "")
	label:SetPoint("LEFT", row, leftAnchor, leftX, 0)
	-- extra stays whole at the right edge; the value ends just left of it.
	local extra = row.Extra
	if extra then
		extra:ClearAllPoints()
		extra:SetText(data.extra or "")
		extra:SetShown(data.extra ~= nil)
		if data.extra then
			extra:SetPoint("RIGHT", row, rightAnchor, rightX, 0)
			extra:SetWidth((extra:GetUnboundedStringWidth() or 0) + 1)
		end
	end
	if data.extra and extra then
		value:SetPoint("RIGHT", extra, "LEFT", -8, 0)
	else
		value:SetPoint("RIGHT", row, rightAnchor, rightX, 0)
	end
	if data.stat and data.right then
		label:SetWidth((label:GetUnboundedStringWidth() or 0) + 1)
		value:SetPoint("LEFT", label, "RIGHT", 8, 0)
		value:SetJustifyH("LEFT")
	else
		value:SetJustifyH("RIGHT") -- frames are reused between row kinds
		label:SetWidth(0)
		label:SetPoint("RIGHT", value, "LEFT", data.right and -8 or 0, 0)
	end
	label:Show()
	value:Show()
end

local function InitRow(list, row, data)
	if not row.Left then
		row.Left, row.Right = RowText(list, row, "LEFT"), RowText(list, row, "RIGHT")
		row.Left2, row.Right2 = RowText(list, row, "LEFT"), RowText(list, row, "RIGHT")
		row.Extra = RowText(list, row, "RIGHT")
		row.Stripe = row:CreateTexture(nil, "BACKGROUND")
		row.Stripe:SetAtlas(STRIPE_ATLAS)
		row.Stripe:SetAlpha(STRIPE_ALPHA)
		row.Stripe:SetAllPoints()
	end
	row.Stripe:SetShown(data.stripe == true)
	if data.cells then
		-- Two columns split at the middle, each "Label: value" left-justified.
		for i, cell in ipairs(data.cells) do
			local text = i == 1 and row.Left or row.Left2
			local unused = i == 1 and row.Right or row.Right2
			PlaceCell(row, text, unused, { left = cell.right and (cell.left .. " " .. cell.right) or cell.left },
				i == 1 and "LEFT" or "CENTER", i == 1 and ROW_INDENT or COLUMN_GAP / 2,
				i == 1 and "CENTER" or "RIGHT", i == 1 and -COLUMN_GAP / 2 or -ROW_PAD)
			unused:Hide()
		end
		row.Extra:Hide()
	else
		PlaceCell(row, row.Left, row.Right, data, "LEFT", ROW_INDENT, "RIGHT", -ROW_PAD)
		row.Left2:Hide()
		row.Right2:Hide()
	end
end

function ListMixin:Collapsed()
	return self.opts.collapsed and self.opts.collapsed() or self.ownCollapsed
end

function ListMixin:Toggle(sectionID)
	local collapsed = self:Collapsed()
	collapsed[sectionID] = not collapsed[sectionID] or nil
	if self.opts.onToggle then
		self.opts.onToggle(sectionID)
	else
		self:Redraw()
	end
end

function ListMixin:SetSections(sections)
	self.sections = sections
	local collapsed = self:Collapsed()
	local elements = {}
	for _, section in ipairs(sections) do
		local isCollapsed = collapsed[section.id] == true
		elements[#elements + 1] = { header = true, id = section.id, title = section.title, collapsed = isCollapsed }
		if not isCollapsed then
			for i, row in ipairs(section.rows) do
				elements[#elements + 1] = { left = row.left, right = row.right, extra = row.extra, cells = row.cells,
					stat = row.stat, stripe = i % 2 == 0 }
			end
		end
	end
	self.view:SetDataProvider(CreateDataProvider(elements), ScrollBoxConstants.RetainScrollPosition)
end

function ListMixin:Redraw()
	if self.sections then
		self:SetSections(self.sections)
	end
end

-- Builds the list inside parent (a window's Inset, say), with Blizzard's minimal scroll bar.
function StatsList:Create(parent, opts)
	assert(opts and opts.fonts and opts.fonts.header and opts.fonts.text, "StatsList:Create: opts.fonts.header and .text")
	local list = setmetatable({ opts = opts, ownCollapsed = {} }, { __index = ListMixin })

	local scrollBox = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
	scrollBox:SetPoint("TOPLEFT", 4, -4)
	scrollBox:SetPoint("BOTTOMRIGHT", -22, 4)
	local scrollBar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, -2)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 2)
	scrollBar:SetHideIfUnscrollable(true)

	local view = CreateScrollBoxListLinearView(6, 6, 6, 4, 3)
	view:SetElementFactory(function(factory, data)
		-- Headers and rows need different templates: the list recycles frames per template, and a
		-- header's Left (a texture) must never come back as a row's Left (text).
		if data.header then
			factory("Button", function(frame, d) InitHeader(list, frame, d) end)
		else
			factory("Frame", function(frame, d) InitRow(list, frame, d) end)
		end
	end)
	view:SetElementExtentCalculator(function(_, data)
		local m = list:GetMetrics()
		return data.header and m.header or m.row
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)

	list.scrollBox, list.scrollBar, list.view = scrollBox, scrollBar, view
	return list
end

XpieUI:RegisterLib("StatsList", 1, StatsList)
