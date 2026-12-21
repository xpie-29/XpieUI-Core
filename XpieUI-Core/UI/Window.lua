-- Window: a Blizzard-style window (ButtonFrameTemplate: rock background, portrait circle, title, close
-- button, no button bar) that moves by dragging, resizes from Blizzard's corner grip (the chat frame's
-- PanelResizeButtonTemplate), locks, and remembers its place and size. Moved from Fishing For Fun's
-- fishing log. Templates checked against Blizzard's 12.1.7 UI source (Blizzard_SharedXML
-- SharedUIPanelTemplates.xml).
--
--   local Window = XpieUI:Lib("Window", 1)
--   local frame = Window:Create("XpieFFF_LogFrame", {
--     title = "Fishing log", portrait = 4620674,      -- portrait: a file ID or path
--     width = 330, height = 440,                      -- default size
--     minWidth = 260, minHeight = 200, maxWidth = 600, maxHeight = 900,
--     point = { "RIGHT", "RIGHT", -60, 80 },          -- default place: point, UIParent's point, x, y
--     saved = function() return db.window end,       -- where it keeps point, relativePoint, x, y,
--                                                    -- width, height and locked (read each time)
--     strata = "HIGH", toplevel = true,              -- v2, optional: default MEDIUM, not toplevel
--     resizable = false,                             -- v2, optional: no grip, fixed size (default true)
--     escapeCloses = true,                           -- v2, optional: Esc closes it (UISpecialFrames;
--   })                                               --   needs a name)
--   frame:RestorePlace()   size and place from saved(), or the defaults
--   frame:ResetPlace()     forgets the saved place and size (keeps locked)
--   frame:ApplyLock()      after saved().locked changes: the grip hides and dragging stops while locked
--   frame.resizeButton     the corner grip (nil when not resizable)
-- The frame starts hidden, clamped to the screen.
local Window = {}
local WindowMixin = {}

local function Clamp(value, low, high)
	return math.min(high, math.max(low, value))
end

function WindowMixin:SavePlace()
	local point, _, relativePoint, x, y = self:GetPoint(1)
	local saved = self.windowOpts.saved()
	saved.point, saved.relativePoint, saved.x, saved.y = point, relativePoint, x, y
end

function WindowMixin:SaveSize()
	local saved = self.windowOpts.saved()
	saved.width, saved.height = math.floor(self:GetWidth() + 0.5), math.floor(self:GetHeight() + 0.5)
	self:SavePlace() -- sizing from the corner can move the anchor point
end

function WindowMixin:RestorePlace()
	local o, saved = self.windowOpts, self.windowOpts.saved()
	self:SetSize(Clamp(saved.width or o.width, o.minWidth, o.maxWidth), Clamp(saved.height or o.height, o.minHeight, o.maxHeight))
	self:ClearAllPoints()
	if saved.point then
		self:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
	else
		local p = o.point
		self:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	end
end

function WindowMixin:ResetPlace()
	local saved = self.windowOpts.saved()
	saved.point, saved.relativePoint, saved.x, saved.y, saved.width, saved.height = nil, nil, nil, nil, nil, nil
	self:RestorePlace()
end

function WindowMixin:ApplyLock()
	if self.resizeButton then
		self.resizeButton:SetShown(not self.windowOpts.saved().locked)
	end
end

function Window:Create(name, opts)
	assert(opts and opts.saved, "Window:Create: opts.saved is required")
	opts.width, opts.height = opts.width or 330, opts.height or 440
	opts.minWidth, opts.minHeight = opts.minWidth or opts.width, opts.minHeight or opts.height
	opts.maxWidth, opts.maxHeight = opts.maxWidth or opts.width, opts.maxHeight or opts.height
	opts.point = opts.point or { "CENTER", "CENTER", 0, 0 }
	local resizable = opts.resizable ~= false
	if not resizable then
		opts.minWidth, opts.minHeight, opts.maxWidth, opts.maxHeight = opts.width, opts.height, opts.width, opts.height
	end

	local frame = CreateFrame("Frame", name, UIParent, "ButtonFrameTemplate")
	for key, fn in pairs(WindowMixin) do
		frame[key] = fn
	end
	frame.windowOpts = opts
	frame:SetSize(opts.width, opts.height)
	frame:SetFrameStrata(opts.strata or "MEDIUM")
	if opts.toplevel then
		frame:SetToplevel(true)
	end
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	if resizable then
		frame:SetResizable(true)
		frame:SetResizeBounds(opts.minWidth, opts.minHeight, opts.maxWidth, opts.maxHeight)
	end
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(f)
		if not opts.saved().locked then
			f:StartMoving()
		end
	end)
	frame:SetScript("OnDragStop", function(f)
		f:StopMovingOrSizing()
		f:SavePlace()
	end)
	if opts.title then
		frame:SetTitle(opts.title)
	end
	if opts.portrait then
		frame:SetPortraitToAsset(opts.portrait)
	end
	ButtonFrameTemplate_HideButtonBar(frame)
	if opts.escapeCloses and name then
		table.insert(UISpecialFrames, name)
	end

	-- Blizzard's corner grip (the chat frame's), hidden while locked.
	if resizable then
		local grip = CreateFrame("Button", nil, frame, "PanelResizeButtonTemplate")
		grip:SetPoint("BOTTOMRIGHT", -3, 3)
		grip:SetFrameLevel(frame:GetFrameLevel() + 10)
		grip:Init(frame, opts.minWidth, opts.minHeight, opts.maxWidth, opts.maxHeight)
		grip.resizeStoppedCallback = function()
			frame:SaveSize()
		end
		frame.resizeButton = grip
	end

	frame:RestorePlace()
	frame:ApplyLock()
	frame:Hide()
	return frame
end

XpieUI:RegisterLib("Window", 2, Window)
