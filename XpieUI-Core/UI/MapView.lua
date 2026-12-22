-- MapView: a zone's own map in any window, as the Battlefield Map and the Flight Map show one: the game's map
-- canvas with its art, wheel zoom toward the cursor, drag panning clamped to the map's edges, and pins of ours.
-- Made for Fishing For Fun's Atlas. Checked against Blizzard's 12.1.7 UI source (Gethe/wow-ui-source, live =
-- 12.1.7 (71586)), Blizzard_MapCanvas and Blizzard_BattlefieldMap:
--   The canvas is MapCanvasMixin on our own frame with a MapCanvasFrameScrollContainerTemplate child
--   (ScrollContainer), built in code as MapCanvasFrameTemplate would (BattlefieldMapFrame inherits it). Set up as
--   BattlefieldMapMixin:OnLoad does: no zoom, pan or navigation on click; instant zoom (which keeps the point under
--   the cursor still). Blizzard_MapCanvas and Blizzard_SharedMapDataProviders load on demand: loaded on Create.
--   Zoom (Jeremy, "like the minimap"): the scroll container's CreateZoomLevels is replaced. Its baseScale is the
--   scale that fits the whole map; the levels go from there up in steps of about 1.25x to 1.0, the map art at its
--   own size, so it's never blurry and never zooms out past its edges. Panning needs a scale above baseScale.
--   Pins: XpieUI_MapViewPinTemplate (MapView.xml; AcquirePin needs an XML template), MapCanvasPinMixin with
--   SetScalingLimits(1, 1, 1): the same size on screen at every zoom. Mouse: OnMouseEnter/OnMouseLeave/OnClick.
--   The player's arrow: the game's GroupMembersDataProviderMixin (a UnitPositionFrame), party and raid hidden.
--   Coordinates (Jeremy): the world map's own panel, WorldMapCoordsPanelTemplate (Blizzard_WorldMap, loaded at
--   login), at its bottom left offset (68, 2). It shows the player's and the cursor's only when their options are
--   on (Options > Interface: worldMapShowPlayerCoords, worldMapShowCursorCoords, coordsByTenths), in its own font
--   and wording. Its OnUpdate asks its parent for GetMapID, IsCanvasMouseFocusOrPinFocus and
--   GetNormalizedCursorPosition, which the canvas has: 0-1 on the map, so the same numbers at any size. Off the
--   shown map, the player's line names the map you're on, as the world map's does.
--   Never WorldMapFrame: only our own frame.
--
--   local MapView = XpieUI:Lib("MapView", 1)
--   local map = MapView:Create(parent, {
--     onPinEnter = function(pin, data) end, onPinLeave = function(pin, data) end,
--     onPinClick = function(pin, data) end,
--   })
--   map.frame                     the canvas frame: place and size it (before SetMapID if you can)
--   map:SetMapID(uiMapID)         shows a map, fitted to the frame
--   map:SetPins({ { id, x, y, ring = atlas, icon = atlas, size = 26 }, ... })   0-1 positions on the map
--   map:SetPulse(id)              one pin 1.3x bigger with a gold glow (nil: none); pans to it if it's out of view
--   map:SetDimmed(on, text)       darkens the map, with a line of text in the middle (a locked zone)
--   map:SetPlayerShown(on)        the player's arrow (only drawn when the player is on the shown map)
--   map:GetPin(id)
--   map.coords                    the coordinates panel (nil if the game has no such template)
--   MapView.ZoomLevels(baseScale) the zoom scales for a fit scale (tests read it)
local MapView = {}

local PIN_TEMPLATE = "XpieUI_MapViewPinTemplate"
local PIN_LEVEL = "PIN_FRAME_LEVEL_XPIEUI_MAPVIEW"
local ZOOM_STEP, MIN_STEP = 1.25, 0.01
local PULSE_SCALE = 1.3
local COORDS_TEMPLATE = "WorldMapCoordsPanelTemplate"

function MapView.ZoomLevels(baseScale)
	local levels = { baseScale }
	if baseScale >= 1 then
		return levels
	end
	local scale = baseScale
	while scale * ZOOM_STEP < 1 - MIN_STEP do
		scale = scale * ZOOM_STEP
		levels[#levels + 1] = scale
	end
	levels[#levels + 1] = 1
	return levels
end

-- Replaces the scroll container's levels (MapCanvasScrollControllerMixin:CreateZoomLevels): fit to native size.
local function CreateZoomLevels(container)
	local layers = C_Map.GetMapArtLayers(container.mapID)
	local layer = layers and layers[1]
	if not layer or layer.layerWidth == 0 or layer.layerHeight == 0 then
		container.baseScale = 1
		container.zoomLevels = { { scale = 1, layerIndex = 1 } }
		return
	end
	container.baseScale = math.min(container:GetWidth() / layer.layerWidth, container:GetHeight() / layer.layerHeight)
	container.zoomLevels = {}
	for _, scale in ipairs(MapView.ZoomLevels(container.baseScale)) do
		table.insert(container.zoomLevels, { scale = scale, layerIndex = 1 })
	end
end

---------------------------------------------------------------------------
-- Pins
---------------------------------------------------------------------------

-- Filled in on the first Create (MapCanvasPinMixin is there only once Blizzard_MapCanvas has loaded); the
-- template's mixin attribute reads it when each pin is made.
XpieUI_MapViewPinMixin = {}
local PinMixin = {}

function PinMixin:OnLoad()
	self:SetScalingLimits(1, 1, 1)
	self:UseFrameLevelType(PIN_LEVEL)
	self.Glow = self:CreateTexture(nil, "BACKGROUND")
	self.Glow:SetAtlas("UI-QuestPoiLegendary-OuterGlow")
	self.Glow:SetPoint("CENTER")
	self.Glow:SetVertexColor(1, 0.82, 0)
	self.Glow:Hide()
	self.Ring = self:CreateTexture(nil, "ARTWORK")
	self.Ring:SetAllPoints()
	self.Icon = self:CreateTexture(nil, "OVERLAY")
	self.Icon:SetPoint("CENTER")
end

function PinMixin:OnAcquired(view, data)
	self.view, self.data = view, data
	local size = data.size or 26
	self.size = size
	self:SetSize(size, size)
	self.Glow:SetSize(size * 2, size * 2)
	self.Ring:SetAtlas(data.ring)
	self.Ring:SetShown(data.ring ~= nil)
	self.Icon:SetAtlas(data.icon)
	self.Icon:SetSize(size * 0.6, size * 0.6)
	self.Icon:SetShown(data.icon ~= nil)
	self:SetPosition(data.x, data.y)
	self:SetPulsing(view.pulse ~= nil and view.pulse == data.id)
end

function PinMixin:SetPulsing(on)
	local size = self.size * (on and PULSE_SCALE or 1)
	self:SetSize(size, size)
	self.Glow:SetSize(size * 2, size * 2)
	self.Glow:SetShown(on)
end

function PinMixin:OnMouseEnter()
	local opts = self.view.opts
	if opts.onPinEnter then opts.onPinEnter(self, self.data) end
end

function PinMixin:OnMouseLeave()
	local opts = self.view.opts
	if opts.onPinLeave then opts.onPinLeave(self, self.data) end
end

function PinMixin:OnClick(button)
	local opts = self.view.opts
	if opts.onPinClick then opts.onPinClick(self, self.data, button) end
end

local pinMixinReady = false
local function ReadyPinMixin()
	if pinMixinReady then
		return
	end
	pinMixinReady = true
	Mixin(XpieUI_MapViewPinMixin, MapCanvasPinMixin, PinMixin)
end

-- The data provider: our pins, laid out again when the map or its data changes.
local ProviderMixin = {}

function ProviderMixin:RemoveAllData()
	self:GetMap():RemoveAllPinsByTemplate(PIN_TEMPLATE)
end

function ProviderMixin:RefreshAllData()
	self:RemoveAllData()
	local map, view = self:GetMap(), self.view
	view.pinsByID = {}
	for _, data in ipairs(view.pins or {}) do
		if data.x and data.y then
			local pin = map:AcquirePin(PIN_TEMPLATE, view, data)
			if data.id ~= nil then
				view.pinsByID[data.id] = pin
			end
		end
	end
end

---------------------------------------------------------------------------
-- The view
---------------------------------------------------------------------------

local ViewMixin = {}

function ViewMixin:SetMapID(mapID)
	self.frame:SetMapID(mapID)
	-- The same map again (another selection of it): back to fit, as a new one would be.
	local container = self.frame.ScrollContainer
	if container.zoomLevels then
		container:ResetZoom()
	end
end

function ViewMixin:SetPins(pins)
	self.pins = pins
	self.provider:RefreshAllData()
end

function ViewMixin:GetPin(id)
	return self.pinsByID and self.pinsByID[id] or nil
end

-- Pans so a point shows, when it's out of view (zoomed in).
local function PanToShow(frame, x, y)
	local container = frame.ScrollContainer
	if not container.CalculateViewRect or not container.CanPan or not container:CanPan() then
		return
	end
	local rect = container:CalculateViewRect(container:GetCanvasScale())
	if x < rect.left or x > rect.right or y < rect.top or y > rect.bottom then
		frame:PanTo(x, y)
	end
end

function ViewMixin:SetPulse(id)
	if self.pulse == id then
		return
	end
	local old = self:GetPin(self.pulse)
	if old then old:SetPulsing(false) end
	self.pulse = id
	local pin = self:GetPin(id)
	if pin then
		pin:SetPulsing(true)
		PanToShow(self.frame, pin.data.x, pin.data.y)
	end
end

function ViewMixin:SetDimmed(on, text)
	self.dim:SetShown(on)
	self.dimText:SetText(on and text or "")
end

function ViewMixin:SetPlayerShown(on)
	self.players:SetUnitPinSize("player", on and self.playerSize or 0)
end

function MapView:Create(parent, opts)
	if C_AddOns and C_AddOns.LoadAddOn then
		C_AddOns.LoadAddOn("Blizzard_MapCanvas")
		C_AddOns.LoadAddOn("Blizzard_SharedMapDataProviders")
	end
	ReadyPinMixin()
	local view = setmetatable({ opts = opts or {} }, { __index = ViewMixin })

	-- MapCanvasFrameTemplate, in code: the ScrollContainer child must be there before the canvas's OnLoad.
	local frame = CreateFrame("Frame", nil, parent)
	frame:EnableMouse(true)
	Mixin(frame, MapCanvasMixin)
	local container = CreateFrame("ScrollFrame", nil, frame, "MapCanvasFrameScrollContainerTemplate")
	container:ClearAllPoints()
	container:SetAllPoints()
	frame.ScrollContainer = container
	container.CreateZoomLevels = CreateZoomLevels
	-- The canvas turns its BorderFrame's mouse on while the map is locked (MapCanvasMixin:EvaluateLockReasons, run by
	-- OnLoad) and errors without one. BattlefieldMapFrame's comes from its XML; ours has no art, only that job.
	local border = CreateFrame("Frame", nil, frame)
	border:SetAllPoints()
	border:SetFrameLevel(frame:GetFrameLevel() + 2000)
	border:EnableMouse(false)
	frame.BorderFrame = border
	frame:OnLoad()
	for _, script in ipairs({ "OnUpdate", "OnShow", "OnEvent", "OnHide" }) do
		frame:SetScript(script, frame[script])
	end
	-- BattlefieldMapMixin:OnLoad's settings.
	frame:SetShouldZoomInOnClick(false)
	frame:SetShouldPanOnClick(false)
	frame:SetShouldNavigateOnClick(false)
	frame:SetShouldZoomInstantly(true)
	view.frame = frame

	local levels = frame:GetPinFrameLevelsManager()
	levels:AddFrameLevel("PIN_FRAME_LEVEL_GROUP_MEMBER")
	levels:AddFrameLevel(PIN_LEVEL)

	-- The player's arrow, as the Battlefield Map shows it, without party or raid members.
	view.players = CreateFromMixins(GroupMembersDataProviderMixin)
	view.playerSize = 27 -- GroupMembersDataProvider's own player size
	view.players:SetUnitPinSize("party", 0)
	view.players:SetUnitPinSize("raid", 0)
	frame:AddDataProvider(view.players)

	view.provider = CreateFromMixins(MapCanvasDataProviderMixin, ProviderMixin)
	view.provider.view = view
	frame:AddDataProvider(view.provider)

	-- A locked map: darker, with its line of text on top (above the pins' level).
	local dim = CreateFrame("Frame", nil, frame)
	dim:SetAllPoints()
	dim:SetFrameLevel(frame:GetFrameLevel() + 3000)
	local shade = dim:CreateTexture(nil, "BACKGROUND")
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, 0.6)
	local text = dim:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium")
	text:SetPoint("CENTER")
	dim:Hide()
	view.dim, view.dimText = dim, text

	-- Coordinates, under the dimming (a locked map darkens them too).
	if C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo(COORDS_TEMPLATE) then
		local coords = CreateFrame("Frame", nil, frame, COORDS_TEMPLATE)
		coords:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 68, 2)
		coords:SetFrameLevel(frame:GetFrameLevel() + 2500)
		view.coords = coords
	end

	-- The canvas lays its zoom out again when its size changes (MapCanvasMixin:OnFrameSizeChanged).
	frame:HookScript("OnSizeChanged", function(self)
		if self.mapID then
			self:OnFrameSizeChanged()
		end
	end)
	return view
end

XpieUI:RegisterLib("MapView", 1, MapView)
