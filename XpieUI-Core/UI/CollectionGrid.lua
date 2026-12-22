-- CollectionGrid: a collection page's two halves, in the Toy Box style. Moved from Fishing For Fun's
-- journal (Collection page).
--   List column: the native profession recipe list's look (ProfessionsRecipeListTemplate,
--     Blizzard_Professions 12.1.7: Professions-background-summarylist in an InsetFrameTemplate), a
--     search box and filter dropdown in its top, then one row per group with its "caught/total" count.
--     Rows: Options_List_Active when selected, Options_List_Hover, and the stats pane's stripe
--     (UI-Character-Info-Line-Bounce) behind every other row.
--   Grid: collection slots on the Toy Box's tiled background (collections-background-tile in an
--     InsetFrameTemplate). A slot is an icon in collections-itemborder-collected / -uncollected (with
--     -uncollected-innerglow), a name of up to two lines and an optional second line under it.
--     Uncollected slots are a faded question mark with no name unless revealed.
-- Checked against Blizzard's 12.1.7 UI source (Blizzard_Collections ToyBox, Blizzard_Professions).
--
--   local CollectionGrid = XpieUI:Lib("CollectionGrid", 1)
--   local list = CollectionGrid:CreateList(parent, {
--     width = 274,
--     selected = function() return id end,            -- the selected group's id
--     onSelect = function(id) end,                    -- a row was clicked
--     onSearch = function(text) end,                  -- optional: a search box
--     filterMenu = function(dropdown, rootDescription) end,  -- optional: a filter dropdown (SetupMenu)
--     filterIsDefault = function() end, filterReset = function() end,  -- optional: its reset button
--   })
--   list:SetGroups({ { id, name, caught, total }, ... })   rows; every other one gets data.stripe
--   list.frame (the inset; place it), list.searchBox, list.filter
--
--   local grid = CollectionGrid:CreateGrid(parent, {
--     columns = 3, cellWidth = 206, cellHeight = 50, spacing = 4, iconSize = 40,
--     onEnter = function(cell, data) end, onClick = function(cell, data) end,  -- onLeave hides the tooltip
--   })
--   grid:SetItems({ { icon, name, sub, collected, revealed, selected }, ... })
--     name: nil while unknown; sub: a second line (or nil); revealed: an uncollected slot shows its icon
--     and name, faded. Other fields are kept: cell.data is the item.
--   grid.frame (the inset; place it)
--
-- Both lay themselves out again a frame after their scroll box gets a size: lists filled while their
-- window was still zero-sized (its first show) piled their rows up until the next redraw.
local CollectionGrid = {}

local QUESTION_MARK_ICON = 134400 -- INV_Misc_QuestionMark
local STRIPE_ATLAS, STRIPE_ALPHA = "UI-Character-Info-Line-Bounce", 0.3
local LIST_ROW_HEIGHT = 24

-- Redraws once, next frame, after the box gets a real size.
local function RedrawOnResize(box, redraw)
	local queued = false
	box:HookScript("OnSizeChanged", function(_, width, height)
		if queued or not (width and width > 0 and height and height > 0) then
			return
		end
		queued = true
		C_Timer.After(0, function()
			queued = false
			redraw()
		end)
	end)
end

---------------------------------------------------------------------------
-- List column
---------------------------------------------------------------------------

local ListMixin = {}

local function InitGroup(list, row, group)
	if not row.Name then
		row.Stripe = row:CreateTexture(nil, "BACKGROUND")
		row.Stripe:SetAllPoints()
		row.Stripe:SetAtlas(STRIPE_ATLAS)
		row.Stripe:SetAlpha(STRIPE_ALPHA)
		row.Background = row:CreateTexture(nil, "BACKGROUND", nil, 1)
		row.Background:SetAllPoints()
		row.Background:SetAtlas("Options_List_Active")
		row.Hover = row:CreateTexture(nil, "HIGHLIGHT")
		row.Hover:SetAllPoints()
		row.Hover:SetAtlas("Options_List_Hover")
		row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.Name:SetPoint("LEFT", 10, 0)
		row.Name:SetJustifyH("LEFT")
		row.Count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.Count:SetPoint("RIGHT", -8, 0)
		row.Name:SetPoint("RIGHT", row.Count, "LEFT", -6, 0)
		row:SetScript("OnClick", function(self)
			list.opts.onSelect(self.groupID)
		end)
	end
	row.groupID = group.id
	local selected = group.id == list.opts.selected()
	row.Stripe:SetShown(group.stripe == true)
	row.Background:SetShown(selected)
	row.Name:SetText(group.name)
	row.Name:SetFontObject(selected and "GameFontNormal" or "GameFontHighlight")
	row.Count:SetText(("%d/%d"):format(group.caught, group.total))
end

function ListMixin:SetGroups(groups)
	self.groups = groups
	for i, group in ipairs(groups) do
		group.stripe = i % 2 == 0
	end
	self.view:SetDataProvider(CreateDataProvider(groups), ScrollBoxConstants.RetainScrollPosition)
end

function ListMixin:Redraw()
	if self.groups then
		self:SetGroups(self.groups)
	end
end

function CollectionGrid:CreateList(parent, opts)
	assert(opts and opts.selected and opts.onSelect, "CollectionGrid:CreateList: opts.selected and opts.onSelect")
	local list = setmetatable({ opts = opts }, { __index = ListMixin })
	local frame = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
	frame:SetWidth(opts.width or 274)
	local background = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
	background:SetAtlas("Professions-background-summarylist")
	background:SetAllPoints()
	list.frame = frame

	local top = -35 -- below the search box and filter; rows start higher without them
	if opts.filterMenu then
		local filter = CreateFrame("DropdownButton", nil, frame, "WowStyle1FilterDropdownTemplate")
		filter:SetPoint("TOPRIGHT", -8, -9)
		filter:SetupMenu(opts.filterMenu)
		if opts.filterIsDefault and filter.SetIsDefaultCallback then
			filter:SetIsDefaultCallback(opts.filterIsDefault)
			filter:SetDefaultCallback(opts.filterReset)
		end
		list.filter = filter
	end
	if opts.onSearch then
		local searchBox = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
		searchBox:SetHeight(20)
		searchBox:SetAutoFocus(false)
		searchBox:SetPoint("TOPLEFT", 13, -8)
		if list.filter then
			searchBox:SetPoint("RIGHT", list.filter, "LEFT", -4, 0)
		else
			searchBox:SetPoint("RIGHT", -8, 0)
		end
		-- The template has its own OnTextChanged (clear button, instructions): hook, don't replace.
		searchBox:HookScript("OnTextChanged", function(box)
			opts.onSearch(box:GetText() or "")
		end)
		list.searchBox = searchBox
	end
	if not (opts.filterMenu or opts.onSearch) then
		top = -8
	end

	local box = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
	box:SetPoint("TOPLEFT", 8, top)
	box:SetPoint("BOTTOMRIGHT", -20, 5)
	local bar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 0, 0)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 0, 0)
	bar:SetHideIfUnscrollable(true)
	local view = CreateScrollBoxListLinearView()
	view:SetElementExtent(LIST_ROW_HEIGHT)
	view:SetElementInitializer("Button", function(row, group) InitGroup(list, row, group) end)
	ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
	list.scrollBox, list.view = box, view
	RedrawOnResize(box, function() list:Redraw() end)
	return list
end

---------------------------------------------------------------------------
-- Grid
---------------------------------------------------------------------------

local GridMixin = {}

local function InitCell(grid, cell, data)
	local o = grid.opts
	if not cell.Icon then
		cell.Icon = cell:CreateTexture(nil, "ARTWORK")
		cell.Icon:SetSize(o.iconSize, o.iconSize)
		cell.Icon:SetPoint("LEFT", 6, 0)
		cell.Border = cell:CreateTexture(nil, "OVERLAY")
		cell.Glow = cell:CreateTexture(nil, "OVERLAY", nil, 1)
		cell.Glow:SetAtlas("collections-itemborder-uncollected-innerglow", true)
		cell.Glow:SetPoint("CENTER", cell.Icon)
		cell.Glow:SetAlpha(0.18)
		cell.Highlight = cell:CreateTexture(nil, "HIGHLIGHT")
		cell.Highlight:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
		cell.Highlight:SetBlendMode("ADD")
		cell.Highlight:SetAllPoints(cell.Icon)
		-- Under the border (just above the icon): the icon is larger than the border's window, so above it the
		-- glow's square painted over the border's uneven rim (Jeremy). The border frames it instead.
		cell.Selected = cell:CreateTexture(nil, "ARTWORK", nil, 1)
		cell.Selected:SetTexture("Interface\\Buttons\\CheckButtonHilight")
		cell.Selected:SetBlendMode("ADD")
		cell.Selected:SetAllPoints(cell.Icon)
		cell.Name = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall2")
		cell.Name:SetJustifyH("LEFT")
		cell.Name:SetMaxLines(2)
		cell.Sub = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		cell.Sub:SetPoint("TOPLEFT", cell.Name, "BOTTOMLEFT", 0, -6)
		cell.Sub:SetPoint("RIGHT", -2, 0)
		cell.Sub:SetJustifyH("LEFT")
		cell:SetScript("OnEnter", function(self)
			if o.onEnter then o.onEnter(self, self.data) end
		end)
		cell:SetScript("OnLeave", GameTooltip_Hide)
		cell:SetScript("OnClick", function(self)
			if o.onClick then o.onClick(self, self.data) end
		end)
	end
	cell.data = data
	-- Names get two lines, centered on the icon when there's no second line under them.
	cell.Name:ClearAllPoints()
	if data.sub then
		cell.Name:SetPoint("TOPLEFT", cell.Icon, "TOPRIGHT", 8, -3)
	else
		cell.Name:SetPoint("LEFT", cell.Icon, "RIGHT", 8, 0)
	end
	cell.Name:SetWidth(grid.nameWidth)
	cell.Sub:SetText(data.sub or "")
	cell.Sub:SetShown(data.sub ~= nil)
	cell.Selected:SetShown(data.selected == true)
	local size = o.iconSize
	if data.collected then
		cell.Icon:SetTexture(data.icon)
		cell.Icon:SetDesaturated(false)
		cell.Icon:SetAlpha(1)
		-- The collected border's window sits 1.15 art pixels above the art's middle (measured on its texture,
		-- 984826): Blizzard's collection button puts its 42 icon 1 up from the border's center
		-- (Blizzard_CollectionTemplates.xml). So the border goes 1 (at 42) below the icon's center.
		cell.Border:SetAtlas("collections-itemborder-collected")
		cell.Border:SetSize(size * 56 / 42, size * 56 / 42)
		cell.Border:ClearAllPoints()
		cell.Border:SetPoint("CENTER", cell.Icon, "CENTER", 0, -size / 42)
		cell.Glow:Hide()
		cell.Name:SetFontObject("GameFontNormalSmall2")
		cell.Name:SetText(data.name or "")
	else
		-- Hidden: a faded question mark and no name. Revealed: its own icon and name, faded.
		local shown = data.revealed == true
		cell.Icon:SetTexture(shown and data.icon or QUESTION_MARK_ICON)
		cell.Icon:SetDesaturated(true)
		cell.Icon:SetAlpha(shown and 0.5 or 0.35)
		-- Its soft frame is even all round (as Blizzard's icon and border share one offset): centered.
		cell.Border:SetAtlas("collections-itemborder-uncollected")
		cell.Border:SetSize(size * 50 / 42, size * 50 / 42)
		cell.Border:ClearAllPoints()
		cell.Border:SetPoint("CENTER", cell.Icon, "CENTER", 0, 0)
		cell.Glow:Show()
		cell.Name:SetFontObject("GameFontDisableSmall2")
		cell.Name:SetText(shown and (data.name or "") or "")
	end
end

function GridMixin:SetItems(items)
	self.items = items
	self.view:SetDataProvider(CreateDataProvider(items), ScrollBoxConstants.RetainScrollPosition)
end

function GridMixin:Redraw()
	if self.items then
		self:SetItems(self.items)
	end
end

function CollectionGrid:CreateGrid(parent, opts)
	opts = opts or {}
	opts.columns, opts.spacing = opts.columns or 3, opts.spacing or 4
	opts.cellWidth, opts.cellHeight, opts.iconSize = opts.cellWidth or 206, opts.cellHeight or 50, opts.iconSize or 40
	local grid = setmetatable({ opts = opts }, { __index = GridMixin })
	-- A slot's name: from the icon's right edge (6 + icon + 8) to 2 short of the slot's. A fixed width,
	-- not anchored to the slot's right edge: a recycled slot can be filled in before it has its size,
	-- and a long name measured then lost its second line (seen in game 2026-12-21, fresh client start).
	grid.nameWidth = opts.cellWidth - 6 - opts.iconSize - 8 - 2

	local frame = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
	local tile = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	tile:SetAtlas("collections-background-tile", true)
	tile:SetHorizTile(true)
	tile:SetVertTile(true)
	tile:SetPoint("TOPLEFT", 3, -3)
	tile:SetPoint("BOTTOMRIGHT", -3, 3)
	grid.frame = frame

	local box = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
	box:SetPoint("TOPLEFT", 10, -10)
	box:SetPoint("BOTTOMRIGHT", -20, 10)
	local bar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 4, 0)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 4, 0)
	bar:SetHideIfUnscrollable(true)
	local view = CreateScrollBoxListGridView(opts.columns, 0, 0, 0, 0, opts.spacing, opts.spacing)
	view:SetElementSize(opts.cellWidth, opts.cellHeight)
	view:SetElementInitializer("Button", function(cell, data) InitCell(grid, cell, data) end)
	ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
	grid.scrollBox, grid.view = box, view
	RedrawOnResize(box, function() grid:Redraw() end)
	return grid
end

XpieUI:RegisterLib("CollectionGrid", 1, CollectionGrid)
