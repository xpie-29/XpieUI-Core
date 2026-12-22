-- TreeList: a collapsible nested text list in the look of the game's profession recipe list (the crafting page's
-- left column), for any page's 274-wide sidebar. Made for Fishing For Fun's Atlas (landmass > zone > area).
-- Checked against Blizzard's 12.1.7 UI source (Gethe/wow-ui-source, live = 12.1.7 (71586)):
--   The recipe list itself (ProfessionsRecipeListTemplate, Blizzard_ProfessionsTemplates, load on demand) calls
--   C_TradeSkillUI and fires Professions events, so it's copied, not inherited:
--   Frame: Professions-background-summarylist in an InsetFrameTemplate; SearchBoxTemplate (20 tall, TOPLEFT
--     13,-8); WowScrollBoxList 8,-35 to -20,5 with a MinimalScrollBar; CreateScrollBoxListTreeListView(10, 5, 5,
--     0, 5, 1) on a CreateTreeDataProvider().
--   Headers (nodes with children): the recipe list's category row, which is ListHeaderVisualTemplate +
--     ListHeaderMixin (Blizzard_SharedXML ListTemplates, always loaded; the mixin and its scripts added in code,
--     as ListHeaderCodeTemplate would): common-button-list-collapseExpand, the plus/minus collapse button on the
--     right, Game15Font_Shadow, NORMAL_FONT_COLOR, white on hover. 25 tall (20 + 5).
--   Leaves: the recipe row's pieces (ProfessionsRecipeListRecipeTemplate): 20 tall, GameFontHighlight_NoShadow,
--     Professions_Recipe_Hover (alpha 0.5) and Professions_Recipe_Active when selected, the tree-item click sound.
--
--   local TreeList = XpieUI:Lib("TreeList", 1)
--   local tree = TreeList:Create(parent, {
--     width = 274,
--     search = true,                         -- optional: a search box; filtering is built in (see below)
--     title = "Zones", titleRight = "9 / 31 visited",   -- optional: a line above the rows (SetTitle changes it)
--     onClick = function(node) end,           -- a row was clicked (headers also toggle open or closed)
--     onToggle = function(node, collapsed) end,          -- a header opened or closed by the player
--     onEnter = function(row, node) end, onLeave = function(row, node) end,
--   })
--   tree:SetNodes({
--     { id = "ek", text = "Eastern Kingdoms", right = "9 / 28", collapsed = false, children = {
--       { id = 37, text = "Elwynn Forest", right = "2 / 4", color = "white", icon = "atlas", children = { ... } },
--     } },
--   })
--     A node with a children table is a header (even an empty one); without, a leaf. Optional fields:
--     right (text at the right), color ("gold" (headers' default), "white" (leaves' default), "grey"),
--     icon (an atlas before the text), mark (leaves: a character in the icon's place, in the row's color, e.g. a
--     dash), iconColor ({ r, g, b }), collapsed, search (the text the search box
--     matches; default text; false: never matches, so hidden while searching), tooltip (a line on hover).
--     Other fields are kept: the callbacks get the node table.
--   tree:SetSelected(id)          the selected leaf or header (Professions_Recipe_Active on leaves)
--   tree:ScrollToID(id)           scrolls a shown row into view
--   tree:SetHighlighted(id)       lights a row as if hovered (another view pointing at it); nil clears
--   tree:SetTitle(left, right)    the title line
--   tree:GetSearchText()          "" when not searching
--   tree.frame (the inset; place it), tree.searchBox, tree.scrollBox
-- Searching: a node shows if its search text contains the typed text (case ignored), or a node under it does;
-- while searching every header is open. Clearing the search brings back each header's own collapsed state.
local TreeList = {}

local HEADER_HEIGHT, LEAF_HEIGHT = 25, 20
local INDENT = 10
local COLORS = {
	gold = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 },
	white = HIGHLIGHT_FONT_COLOR or { r = 1, g = 1, b = 1 },
	grey = DISABLED_FONT_COLOR or { r = 0.5, g = 0.5, b = 0.5 },
}
local function RGB(color)
	if color.GetRGB then
		return color:GetRGB()
	end
	return color.r, color.g, color.b
end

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
			local copy = setmetatable({ children = children, source = node }, { __index = node })
			out[#out + 1] = copy
		end
	end
	return out
end

local function Source(node)
	return rawget(node, "source") or node
end

local function SetRowColor(row, label, node, hovered)
	local color = hovered and COLORS.white or COLORS[node.color or (node.children and "gold" or "white")] or COLORS.white
	label:SetTextColor(RGB(color))
end

local function InitIcon(row, node)
	if node.icon then
		row.Icon:SetAtlas(node.icon)
		row.Icon:SetVertexColor(node.iconColor and node.iconColor[1] or 1, node.iconColor and node.iconColor[2] or 1,
			node.iconColor and node.iconColor[3] or 1)
		row.Icon:Show()
	else
		row.Icon:Hide()
	end
end

local function ShowTooltip(row, node)
	if node.tooltip then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(node.text, 1, 1, 1)
		GameTooltip:AddLine(node.tooltip, nil, nil, nil, true)
		GameTooltip:Show()
	end
end

-- A header row: the game's list header, with a count before the collapse button and an optional icon.
local function InitHeader(tree, row, treeNode)
	local node = treeNode:GetData()
	if not row.xuiHeader then
		row.xuiHeader = true
		-- ListHeaderCodeTemplate's part, in code: the rows come from one template's pool.
		Mixin(row, ListHeaderMixin)
		for _, script in ipairs({ "OnClick", "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp" }) do
			row:SetScript(script, row[script])
		end
		row:OnLoad()
		row.Count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.Count:SetPoint("RIGHT", row.CollapseButton, "LEFT", -2, 0)
		row.Icon = row:CreateTexture(nil, "OVERLAY")
		row.Icon:SetSize(14, 14)
		row:HookScript("OnEnter", function(self)
			SetRowColor(self, self.ButtonText, self.node, true)
			if tree.opts.onEnter then tree.opts.onEnter(self, self.node) end
			ShowTooltip(self, self.node)
		end)
		row:HookScript("OnLeave", function(self)
			SetRowColor(self, self.ButtonText, self.node, tree.highlighted == self.node.id)
			GameTooltip:Hide()
			if tree.opts.onLeave then tree.opts.onLeave(self, self.node) end
		end)
	end
	row.node, row.treeNode = Source(node), treeNode
	row:SetHeight(HEADER_HEIGHT - 5)
	row.Count:SetText(node.right or "")
	row.ButtonText:ClearAllPoints()
	if node.icon then
		row.Icon:ClearAllPoints()
		row.Icon:SetPoint("LEFT", 8, 0)
		row.ButtonText:SetPoint("LEFT", row.Icon, "RIGHT", 3, 0)
	else
		row.ButtonText:SetPoint("LEFT", 8, 0)
	end
	row.ButtonText:SetPoint("RIGHT", row.Count, "LEFT", -4, 0)
	InitIcon(row, node)
	row:SetHeaderText(node.text)
	-- The mixin's colors: its own, so its hover handling agrees with ours.
	local base = COLORS[node.color or "gold"] or COLORS.gold
	row:SetTitleColor(false, base)
	row:SetTitleColor(true, COLORS.white)
	SetRowColor(row, row.ButtonText, node, tree.highlighted == row.node.id)
	row:UpdateCollapsedState(treeNode:IsCollapsed())
	row:SetClickHandler(function(self)
		tree:Toggle(self.treeNode)
		if tree.opts.onClick then tree.opts.onClick(self.node) end
	end)
end

-- A leaf row: the recipe row's label, hover and selected art, with an optional icon before the text.
local function InitLeaf(tree, row, treeNode)
	local node = treeNode:GetData()
	if not row.xuiLeaf then
		row.xuiLeaf = true
		row:SetHeight(LEAF_HEIGHT)
		row.Selected = row:CreateTexture(nil, "OVERLAY", nil, 2)
		row.Selected:SetAtlas("Professions_Recipe_Active", true)
		row.Selected:SetPoint("CENTER", 0, -1)
		row.Hover = row:CreateTexture(nil, "HIGHLIGHT")
		row.Hover:SetAtlas("Professions_Recipe_Hover", true)
		row.Hover:SetPoint("CENTER", 0, -1)
		row.Hover:SetAlpha(0.5)
		row.Lit = row:CreateTexture(nil, "OVERLAY", nil, 1)
		row.Lit:SetAtlas("Professions_Recipe_Hover", true)
		row.Lit:SetPoint("CENTER", 0, -1)
		row.Lit:SetAlpha(0.5)
		row.Icon = row:CreateTexture(nil, "ARTWORK")
		row.Icon:SetSize(14, 14)
		row.Icon:SetPoint("LEFT", 9, 0)
		row.Mark = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight_NoShadow")
		row.Mark:SetPoint("CENTER", row.Icon, "CENTER")
		row.Label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight_NoShadow")
		row.Label:SetHeight(12)
		row.Label:SetJustifyH("LEFT")
		row.Label:SetPoint("LEFT", 25, 0)
		row.Right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight_NoShadow")
		row.Right:SetPoint("RIGHT", -6, 0)
		row.Label:SetPoint("RIGHT", row.Right, "LEFT", -4, 0)
		row:SetScript("OnEnter", function(self)
			SetRowColor(self, self.Label, self.node, true)
			if tree.opts.onEnter then tree.opts.onEnter(self, self.node) end
			ShowTooltip(self, self.node)
		end)
		row:SetScript("OnLeave", function(self)
			SetRowColor(self, self.Label, self.node, false)
			GameTooltip:Hide()
			if tree.opts.onLeave then tree.opts.onLeave(self, self.node) end
		end)
		row:SetScript("OnClick", function(self)
			if PlaySound and SOUNDKIT and SOUNDKIT.UI_90_BLACKSMITHING_TREEITEMCLICK then
				PlaySound(SOUNDKIT.UI_90_BLACKSMITHING_TREEITEMCLICK)
			end
			if tree.opts.onClick then tree.opts.onClick(self.node) end
		end)
	end
	row.node, row.treeNode = Source(node), treeNode
	row.Label:SetText(node.text)
	row.Right:SetText(node.right or "")
	InitIcon(row, node)
	SetRowColor(row, row.Label, node, false)
	row.Mark:SetText(node.mark or "")
	row.Mark:SetTextColor(RGB(COLORS[node.color or "white"] or COLORS.white))
	local selected = tree.selected ~= nil and tree.selected == row.node.id
	row.Selected:SetShown(selected)
	row.Lit:SetShown(not selected and tree.highlighted ~= nil and tree.highlighted == row.node.id)
end

function TreeMixin:Toggle(treeNode)
	treeNode:ToggleCollapsed()
	local collapsed = treeNode:IsCollapsed()
	if self:GetSearchText() == "" then
		local node = Source(treeNode:GetData())
		node.collapsed = collapsed
		if self.opts.onToggle then self.opts.onToggle(node, collapsed) end
	end
	self:Refresh()
end

-- Builds the data provider from the nodes, filtered by the search.
function TreeMixin:Refresh()
	local text = self:GetSearchText()
	local provider = CreateTreeDataProvider()
	self.treeNodes = {}
	local function Add(parent, nodes)
		for _, node in ipairs(nodes) do
			local treeNode = parent:Insert(node)
			self.treeNodes[Source(node).id or node] = treeNode
			if node.children then
				Add(treeNode, node.children)
				-- Searching opens everything; otherwise each header keeps its own state.
				if text == "" and node.collapsed then
					treeNode:SetCollapsed(true)
				end
			end
		end
	end
	Add(provider:GetRootNode(), Filter(self.nodes or {}, text))
	self.provider = provider
	self.view:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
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
	local treeNode = self.treeNodes and self.treeNodes[id]
	if treeNode and self.scrollBox.ScrollToElementData then
		-- (elementData, alignment, offset, noInterpolation): ScrollBoxListMixin, 12.1.7.
		self.scrollBox:ScrollToElementData(treeNode, ScrollBoxConstants.AlignCenter, 0, ScrollBoxConstants.NoScrollInterpolation)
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
	local background = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
	background:SetAtlas("Professions-background-summarylist")
	background:SetAllPoints()
	tree.frame = frame

	local top = -8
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
	box:SetPoint("TOPLEFT", 8, top)
	box:SetPoint("BOTTOMRIGHT", -20, 5)
	local bar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 0, 0)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 0, 0)
	bar:SetHideIfUnscrollable(true)
	local view = CreateScrollBoxListTreeListView(INDENT, 5, 5, 0, 5, 1)
	view:SetElementFactory(function(factory, treeNode)
		if treeNode:GetData().children then
			factory("ListHeaderVisualTemplate", function(row, n) InitHeader(tree, row, n) end)
		else
			factory("Button", function(row, n) InitLeaf(tree, row, n) end)
		end
	end)
	view:SetElementExtentCalculator(function(_, treeNode)
		return treeNode:GetData().children and HEADER_HEIGHT or LEAF_HEIGHT
	end)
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

XpieUI:RegisterLib("TreeList", 1, TreeList)
