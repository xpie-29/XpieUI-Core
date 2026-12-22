-- TreeList: a nested navigation list in the look of the Auction House's category list (its Buy tab's left side:
-- Weapons > One-Handed > One-Handed Axes), for any page's sidebar. Made for Fishing For Fun's Atlas
-- (landmass > zone > fishing area). Version 2: version 1 had the profession recipe list's look (Jeremy: "modeled
-- after the left side panel navigation on the auction house").
-- Checked against Blizzard's 12.1.7 UI source (Gethe/wow-ui-source, live = 12.1.7 (71586)), Blizzard_AuctionHouseUI:
--   AuctionCategoryButtonTemplate and AuctionHouseFilterButton_SetUp (Mainline/Shared CategoriesList) live in a
--   load-on-demand addon that only loads at an auctioneer, so the art and measurements are copied, not inherited:
--   List: AuctionHouseCategoriesListTemplate, an InsetFrameTemplate with auctionhouse-background-categories at 3,-3;
--     a WowScrollBoxList 3,-6 to -25,2 and a MinimalScrollBar 6 to its right; CreateScrollBoxListLinearView with
--     left padding 3 and no spacing; rows 21 tall (the template's size).
--   Level 1 (category): auctionhouse-nav-button (TOPLEFT -2,0, 4 wider than the row, 32 tall), -select (ADD) and
--     -highlight (BLEND) the row's size; GameFontNormalSmall (gold), text at 8.
--   Level 2 (subCategory): auctionhouse-nav-button-secondary (TOPLEFT 1,0, 1 wider, 32 tall), -secondary-select and
--     -secondary-highlight from 10 to the right edge; GameFontHighlightSmall (white), text at 18.
--   Level 3 (subSubCategory): no button art; the tree line auctionhouse-nav-button-tertiary-filterline (atlas size,
--     LEFT 18,3); auctionhouse-ui-row-select and -row-highlight (ADD) from 16 to the right edge, 18 tall, 2 down;
--     GameFontHighlightSmall, text at 26.
--   All levels: HighlightFont GameFontHighlightSmall (white on hover), text shadow 1,-1, no pushed offset, the text
--   nudged 1,-1 while the mouse is down. A row is "selected" when it or a row under it is (as the Auction House
--   lights Weapons while One-Handed is picked). No expand buttons: clicking a row with rows under it opens or
--   closes it.
--   The art is drawn at twice its shown size. The bars and their select and highlight art are drawn in three pieces
--   (ends measured from the art), so in a list wider than the Auction House's (168) only their plain middles
--   stretch; level 3's soft row art stretches whole.
--
--   local TreeList = XpieUI:Lib("TreeList", 2)
--   local tree = TreeList:Create(parent, {
--     width = 274,
--     search = true,                         -- optional: a search box above the rows; filtering is built in
--     title = "Zones", titleRight = "9 / 31",          -- optional: a line above the rows (SetTitle changes it)
--     onClick = function(node) end,           -- a row was clicked (rows with children also open or close)
--     onToggle = function(node, collapsed) end,          -- a row opened or closed by the player
--     onEnter = function(row, node) end, onLeave = function(row, node) end,
--   })
--   tree:SetNodes({
--     { id = "ek", text = "Eastern Kingdoms", right = "9 / 28", collapsed = false, children = {
--       { id = 37, text = "Elwynn Forest", right = "2 / 4", icon = "atlas", children = { ... } },
--     } },
--   })
--     The level is the depth (1 to 3; deeper rows look like level 3). A node with a children table opens and
--     closes (even an empty one). Optional fields: right (text at the right edge), color (nil: the level's own;
--     "gold", "white" or "grey"), icon (an atlas at the right, before the right text), iconColor ({ r, g, b }),
--     collapsed, search (the text the search box matches; default text; false: never matches, so hidden while
--     searching), tooltip (a line on hover). Other fields are kept: the callbacks get the node table.
--   tree:SetSelected(id)          the selected row (it and the rows above it show the select art)
--   tree:ScrollToID(id)           scrolls a shown row into view
--   tree:SetHighlighted(id)       lights a row as if hovered (another view pointing at it); nil clears
--   tree:SetTitle(left, right)    the title line
--   tree:GetSearchText()          "" when not searching
--   tree.frame (the inset; place it), tree.searchBox, tree.scrollBox
-- Searching: a node shows if its search text contains the typed text (case ignored), or a node under it does;
-- while searching every row is open. Clearing the search brings back each row's own open or closed state.
local TreeList = {}

local ROW_HEIGHT = 21
local BAR_HEIGHT = 32 -- a bar's art, shown: the bar and its shadow
local BAR_CUT = ROW_HEIGHT / BAR_HEIGHT -- where a bar meets the next row
local LEFT_PAD = 3
local ICON_SIZE = 14

-- Per level: the button art, the select and highlight art with their places, the text's font and inset.
local LEVELS = {
	{ -- category
		normal = "auctionhouse-nav-button", normalLeft = -2, normalRight = 2, normalCaps = { 16, 16 },
		select = "auctionhouse-nav-button-select", highlight = "auctionhouse-nav-button-highlight", selectCaps = { 24, 24 },
		selectLeft = 0, selectTop = 0, selectHeight = ROW_HEIGHT, highlightBlend = "BLEND",
		font = "GameFontNormalSmall", textLeft = 8,
	},
	{ -- subCategory
		normal = "auctionhouse-nav-button-secondary", normalLeft = 1, normalRight = 2, normalCaps = { 32, 16 },
		select = "auctionhouse-nav-button-secondary-select", highlight = "auctionhouse-nav-button-secondary-highlight",
		selectCaps = { 24, 24 },
		selectLeft = 10, selectTop = 0, selectHeight = ROW_HEIGHT, highlightBlend = "BLEND",
		font = "GameFontHighlightSmall", textLeft = 18,
	},
	{ -- subSubCategory
		lines = true,
		select = "auctionhouse-ui-row-select", highlight = "auctionhouse-ui-row-highlight",
		selectLeft = 16, selectTop = -2, selectHeight = 18, highlightBlend = "ADD",
		font = "GameFontHighlightSmall", textLeft = 26,
	},
}
local COLOR_FONTS = { gold = "GameFontNormalSmall", white = "GameFontHighlightSmall", grey = "GameFontDisableSmall" }

local TreeMixin = {}

local function Matches(node, text)
	if text == "" then
		return true
	end
	local search = node.search
	if search == nil then
		search = node.text
	end
	return search ~= false and search ~= nil and tostring(search):lower():find(text, 1, true) ~= nil
end

-- The nodes that show for this search: a match, or anything above a match (and everything under a match).
local function Filter(nodes, text)
	if text == "" then
		return nodes
	end
	local out = {}
	for _, node in ipairs(nodes) do
		local selfMatch = Matches(node, text)
		local children = node.children and (selfMatch and node.children or Filter(node.children, text)) or nil
		if selfMatch or (children and #children > 0) then
			out[#out + 1] = setmetatable({ children = children, source = node }, { __index = node })
		end
	end
	return out
end

local function Source(node)
	return rawget(node, "source") or node
end

-- Whether the selected id is this node or under it.
local function HoldsSelection(node, id)
	if id == nil then
		return false
	end
	if node.id == id then
		return true
	end
	for _, child in ipairs(node.children or {}) do
		if HoldsSelection(child, id) then
			return true
		end
	end
	return false
end

local function ShowTooltip(row, node)
	if node.tooltip then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(node.text, 1, 1, 1)
		GameTooltip:AddLine(node.tooltip, nil, nil, nil, true)
		GameTooltip:Show()
	end
end

-- A bar drawn in three pieces from one atlas: its ends at their own size, only the plain middle stretched, so it
-- keeps the Auction House's shape at any list width. Every piece's texture coordinates are set here, from the atlas's
-- info, so a row reused for another level never keeps the last one's. piece.atlas, piece.shown and piece.blend are
-- what it was last given. Without the atlas's info (GetAtlasInfo) the middle shows the whole atlas, stretched.
local PieceMixin = {}

local function CreatePiece(row, layer, sublevel)
	local piece = Mixin({ row = row }, PieceMixin)
	piece.Left = row:CreateTexture(nil, layer, nil, sublevel)
	piece.Middle = row:CreateTexture(nil, layer, nil, sublevel)
	piece.Right = row:CreateTexture(nil, layer, nil, sublevel)
	-- Rows sit 21 apart, not a whole number of screen pixels, so pieces snapped to the pixel grid can land a pixel
	-- apart where a bar meets the shadow above it (a faint light line in some gaps). Unsnapped, they meet exactly.
	for _, tex in ipairs({ piece.Left, piece.Middle, piece.Right }) do
		tex:SetSnapToPixelGrid(false)
		tex:SetTexelSnappingBias(0)
	end
	return piece
end

-- caps: { left, right } in the atlas's own pixels (nil: none, the whole art stretches). top, bottom: the part of
-- the art's height to show (0 to 1; default all of it).
function PieceMixin:SetAtlas(atlas, caps, top, bottom)
	self.atlas = atlas
	caps, top, bottom = caps or { 0, 0 }, top or 0, bottom or 1
	local info = C_Texture.GetAtlasInfo(atlas)
	local rawW = info and (info.rawSize and info.rawSize.x or info.width)
	local rawH = info and (info.rawSize and info.rawSize.y or info.height)
	if not (rawW and rawW > 0 and rawH and rawH > 0) then
		self.Middle:SetAtlas(atlas, false)
		self.caps = nil
		return
	end
	local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
	local uL, uR = l + (r - l) * caps[1] / rawW, r - (r - l) * caps[2] / rawW
	local vT, vB = t + (b - t) * top, t + (b - t) * bottom
	local file = info.file or info.filename
	for _, tex in ipairs({ self.Left, self.Middle, self.Right }) do
		tex:SetTexture(file)
	end
	self.Left:SetTexCoord(l, uL, vT, vB)
	self.Middle:SetTexCoord(uL, uR, vT, vB)
	self.Right:SetTexCoord(uR, r, vT, vB)
	self.caps = { caps[1], caps[2], rawH * (bottom - top) }
end

-- Fills the row from left to right (offsets from its TOPLEFT and TOPRIGHT), height tall.
function PieceMixin:Place(left, right, top, height)
	local caps = self.caps
	self.Middle:ClearAllPoints()
	self.Left:ClearAllPoints()
	self.Right:ClearAllPoints()
	if caps then
		local scale = height / caps[3]
		self.Left:SetPoint("TOPLEFT", self.row, "TOPLEFT", left, top)
		self.Left:SetSize(math.max(caps[1] * scale, 0.001), height)
		self.Right:SetPoint("TOPRIGHT", self.row, "TOPRIGHT", right, top)
		self.Right:SetSize(math.max(caps[2] * scale, 0.001), height)
		self.Middle:SetPoint("TOPLEFT", self.Left, "TOPRIGHT")
		self.Middle:SetPoint("BOTTOMRIGHT", self.Right, "BOTTOMLEFT")
	else
		self.Middle:SetPoint("TOPLEFT", self.row, "TOPLEFT", left, top)
		self.Middle:SetPoint("TOPRIGHT", self.row, "TOPRIGHT", right, top)
		self.Middle:SetHeight(height)
	end
	self:SetShown(self.shown ~= false)
end

function PieceMixin:SetShown(shown)
	self.shown = shown and true or false
	local caps = self.caps
	self.Middle:SetShown(self.shown)
	self.Left:SetShown(self.shown and caps ~= nil and caps[1] > 0)
	self.Right:SetShown(self.shown and caps ~= nil and caps[2] > 0)
end
function PieceMixin:Show() self:SetShown(true) end
function PieceMixin:Hide() self:SetShown(false) end
function PieceMixin:IsShown() return self.shown ~= false end

function PieceMixin:SetBlendMode(mode)
	self.blend = mode
	for _, tex in ipairs({ self.Left, self.Middle, self.Right }) do
		tex:SetBlendMode(mode)
	end
end

-- A row's frame: the art of every level, set up for one in InitRow.
local function BuildRow(tree, row)
	row.xuiRow = true
	row:SetHeight(ROW_HEIGHT)
	row:SetPushedTextOffset(0, 0)
	row.Lines = row:CreateTexture(nil, "BACKGROUND")
	row.Lines:SetAtlas("auctionhouse-nav-button-tertiary-filterline", true)
	row.Lines:SetPoint("LEFT", 18, 3)
	row.NormalTexture = CreatePiece(row, "BACKGROUND")
	row.Shadow = CreatePiece(row, "BACKGROUND", 1) -- the bar above's shadow, over this row's bar
	row.HighlightTexture = CreatePiece(row, "BORDER")
	row.HighlightTexture:Hide()
	row.SelectedTexture = CreatePiece(row, "ARTWORK")
	row.SelectedTexture:SetBlendMode("ADD")
	row.Text = row:CreateFontString(nil, "OVERLAY")
	row.Text:SetJustifyH("LEFT")
	row.Text:SetWordWrap(false)
	row.Text:SetShadowOffset(1, -1)
	row.Text:SetShadowColor(0, 0, 0)
	row:SetFontString(row.Text)
	row.Right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.Right:SetPoint("RIGHT", -6, 0)
	row.Icon = row:CreateTexture(nil, "OVERLAY")
	row.Icon:SetSize(ICON_SIZE, ICON_SIZE)
	row:SetScript("OnEnter", function(self)
		self.HighlightTexture:Show()
		if tree.opts.onEnter then tree.opts.onEnter(self, self.node) end
		ShowTooltip(self, self.node)
	end)
	row:SetScript("OnLeave", function(self)
		self.HighlightTexture:SetShown(tree.highlighted ~= nil and tree.highlighted == self.node.id)
		GameTooltip:Hide()
		if tree.opts.onLeave then tree.opts.onLeave(self, self.node) end
	end)
	row:SetScript("OnMouseDown", function(self)
		if self.Text.AdjustPointsOffset then self.Text:AdjustPointsOffset(1, -1) end
	end)
	row:SetScript("OnMouseUp", function(self)
		if self.Text.AdjustPointsOffset then self.Text:AdjustPointsOffset(-1, 1) end
	end)
	row:SetScript("OnClick", function(self)
		-- The node first: opening or closing redraws the list, and this frame may then show another row.
		local node = self.node
		if node.children then
			tree:Toggle(node)
		end
		if tree.opts.onClick then tree.opts.onClick(node) end
	end)
end

local function InitRow(tree, row, element)
	if not row.xuiRow then
		BuildRow(tree, row)
	end
	local node, level = element.node, LEVELS[math.min(element.depth, #LEVELS)]
	row.node, row.element = Source(node), element

	-- A bar's art is 32 tall: the bar (about 20.5) and a soft shadow below it, over the next row's top. Where rows
	-- overlap, the Auction House's upper bar is drawn over the lower one, its shadow dimming the lower bar's bright top
	-- edge. Reused row frames don't keep a fixed order, so each bar stops at its row's bottom (the last one keeps its
	-- shadow) and each row draws the shadow of the bar above it over its own top: every gap comes out the same.
	if level.normal then
		row.NormalTexture:SetAtlas(level.normal, level.normalCaps, 0, element.last and 1 or BAR_CUT)
		row.NormalTexture:Show()
		row.NormalTexture:Place(level.normalLeft, level.normalRight, 0, element.last and BAR_HEIGHT or ROW_HEIGHT)
	else
		row.NormalTexture:Hide()
	end
	local above = element.shadowFrom and LEVELS[element.shadowFrom]
	if above then
		row.Shadow:SetAtlas(above.normal, above.normalCaps, BAR_CUT, 1)
		row.Shadow:Show()
		row.Shadow:Place(above.normalLeft, above.normalRight, 0, BAR_HEIGHT - ROW_HEIGHT)
	else
		row.Shadow:Hide()
	end
	row.Lines:SetShown(level.lines == true)
	for _, piece in ipairs({ row.SelectedTexture, row.HighlightTexture }) do
		piece:SetAtlas(piece == row.SelectedTexture and level.select or level.highlight, level.selectCaps)
		piece:Place(level.selectLeft, 0, level.selectTop, level.selectHeight)
	end
	row.HighlightTexture:SetBlendMode(level.highlightBlend)

	row:SetNormalFontObject(COLOR_FONTS[node.color] or level.font)
	row:SetHighlightFontObject("GameFontHighlightSmall")
	row:SetText(node.text or "")

	-- The right side: the count at the edge, the icon before it.
	row.Right:SetText(node.right or "")
	row.Icon:ClearAllPoints()
	if node.icon then
		row.Icon:SetAtlas(node.icon)
		local c = node.iconColor
		row.Icon:SetVertexColor(c and c[1] or 1, c and c[2] or 1, c and c[3] or 1)
		if node.right and node.right ~= "" then
			row.Icon:SetPoint("RIGHT", row.Right, "LEFT", -3, 0)
		else
			row.Icon:SetPoint("RIGHT", -6, 0)
		end
		row.Icon:Show()
	else
		row.Icon:Hide()
	end
	row.Text:ClearAllPoints()
	row.Text:SetPoint("LEFT", level.textLeft, 0)
	row.Text:SetPoint("RIGHT", node.icon and row.Icon or row.Right, "LEFT", -4, 0)

	row.SelectedTexture:SetShown(HoldsSelection(row.node, tree.selected))
	row.HighlightTexture:SetShown(tree.highlighted ~= nil and tree.highlighted == row.node.id)
end

function TreeMixin:Toggle(node)
	node = Source(node)
	if self:GetSearchText() ~= "" then
		return -- everything is open while searching
	end
	node.collapsed = not node.collapsed
	if self.opts.onToggle then self.opts.onToggle(node, node.collapsed) end
	self:Refresh()
end

-- The rows that show, in order: { node, depth, id }, filtered by the search; closed rows hide what's under them.
function TreeMixin:Refresh()
	local text = self:GetSearchText()
	local rows = {}
	self.elements = {}
	local function Add(nodes, depth)
		for _, node in ipairs(nodes) do
			local element = { node = node, depth = depth, id = Source(node).id }
			rows[#rows + 1] = element
			if element.id ~= nil then
				self.elements[element.id] = element
			end
			if node.children and (text ~= "" or not node.collapsed) then
				Add(node.children, depth + 1)
			end
		end
	end
	Add(Filter(self.nodes or {}, text), 1)
	-- Each row draws the shadow of the bar above it (see InitRow); the last row keeps its own.
	for i, element in ipairs(rows) do
		local above = rows[i - 1]
		element.shadowFrom = above and LEVELS[math.min(above.depth, #LEVELS)].normal and math.min(above.depth, #LEVELS) or nil
		element.last = i == #rows
	end
	self.view:SetDataProvider(CreateDataProvider(rows), ScrollBoxConstants.RetainScrollPosition)
end

function TreeMixin:SetNodes(nodes)
	self.nodes = nodes
	self:Refresh()
end

function TreeMixin:SetSelected(id)
	self.selected = id
	self:Refresh()
end

function TreeMixin:SetHighlighted(id)
	if self.highlighted == id then
		return
	end
	self.highlighted = id
	self:Refresh()
end

function TreeMixin:ScrollToID(id)
	local element = self.elements and self.elements[id]
	if element and self.scrollBox.ScrollToElementData then
		-- (elementData, alignment, offset, noInterpolation): ScrollBoxListMixin, 12.1.7.
		self.scrollBox:ScrollToElementData(element, ScrollBoxConstants.AlignCenter, 0, ScrollBoxConstants.NoScrollInterpolation)
	end
end

function TreeMixin:SetTitle(left, right)
	if not self.title then
		return
	end
	self.title:SetText(left or "")
	self.titleRight:SetText(right or "")
end

function TreeMixin:GetSearchText()
	return self.searchText or ""
end

function TreeList:Create(parent, opts)
	opts = opts or {}
	local tree = setmetatable({ opts = opts }, { __index = TreeMixin })
	local frame = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
	frame:SetWidth(opts.width or 274)
	tree.frame = frame

	local top = -6
	if opts.search then
		local searchBox = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
		searchBox:SetHeight(20)
		searchBox:SetAutoFocus(false)
		searchBox:SetPoint("TOPLEFT", 13, -8)
		searchBox:SetPoint("RIGHT", -8, 0)
		-- The template has its own OnTextChanged (clear button, instructions): hook, don't replace.
		searchBox:HookScript("OnTextChanged", function(box)
			local text = (box:GetText() or ""):lower()
			if text ~= tree.searchText then
				tree.searchText = text
				tree:Refresh()
			end
		end)
		tree.searchBox = searchBox
		top = -35
	end
	if opts.title then
		local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("TOPLEFT", 14, top - 2)
		local right = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		right:SetPoint("TOPRIGHT", -14, top - 3)
		tree.title, tree.titleRight = title, right
		tree:SetTitle(opts.title, opts.titleRight)
		top = top - 22
	end

	local box = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
	box:SetPoint("TOPLEFT", 3, top)
	box:SetPoint("BOTTOMRIGHT", -25, 2)
	local bar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 6, 0)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 6, 4)
	bar:SetHideIfUnscrollable(true)
	-- The categories background, under the rows (from the inset's corner to the scroll box's right edge).
	local background = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
	background:SetAtlas("auctionhouse-background-categories")
	background:SetPoint("TOPLEFT", 3, -3)
	background:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
	local view = CreateScrollBoxListLinearView()
	view:SetElementInitializer("Button", function(row, element) InitRow(tree, row, element) end)
	view:SetElementExtent(ROW_HEIGHT)
	view:SetPadding(0, 0, LEFT_PAD, 0, 0)
	ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
	tree.scrollBox, tree.view = box, view
	-- Lists filled while their window was still zero-sized (its first show) pile their rows up: redraw once
	-- the box has a size (as CollectionGrid does).
	local queued = false
	box:HookScript("OnSizeChanged", function(_, width, height)
		if queued or not (width and width > 0 and height and height > 0) or not tree.nodes then
			return
		end
		queued = true
		C_Timer.After(0, function()
			queued = false
			tree:Refresh()
		end)
	end)
	return tree
end

XpieUI:RegisterLib("TreeList", 2, TreeList)
