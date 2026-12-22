-- XpieUI: Core's own addon object: the family settings (XpieUI_CoreDB), the XpieUI settings page and
-- the root /xui commands. Loads last, after every lib.
local ADDON_NAME = ...
local L = XpieUI.L
local S = XpieUI:Lib("Settings", 1)
local Style = XpieUI:Lib("Style", 1)
local Slash = XpieUI:Lib("Slash", 1)

local DEFAULTS = {
	debug = false,
	-- face: "default" (the game's own font for each role) or a key from Style:GetFaces().
	-- sizeOffset: added to every role's size, Style.SIZE_OFFSET_MIN..MAX.
	font = { face = "default", sizeOffset = 0 },
	-- Where XpieUI toasts show, by kind ("item", "achievement"): { x, y }, or none for the game's own toast
	-- stack (Notify v4).
	toasts = {},
}

local Core = XpieUI:NewAddon("core", {
	folder = ADDON_NAME,
	title = "XpieUI: Core",
	savedVariables = "XpieUI_CoreDB",
	defaults = DEFAULTS,
	schema = 1,
})
XpieUI.core = Core

function Core:SetDebug(on)
	if not self.dbWritable then
		return
	end
	self.db.debug = on and true or false
	self:Fire("DEBUG_CHANGED", self.db.debug)
end

function Core:SetFont(face, sizeOffset)
	if not self.dbWritable then
		return
	end
	local font = self.db.font
	if face ~= nil then
		font.face = face
	end
	if sizeOffset ~= nil then
		font.sizeOffset = math.max(Style.SIZE_OFFSET_MIN, math.min(Style.SIZE_OFFSET_MAX, math.floor(sizeOffset + 0.5)))
	end
	Style:Refresh()
end

local function BuildPage()
	local root, layout = S:GetRoot()
	if not root then
		return
	end
	S:Header(layout, L["General"])
	S:Checkbox(Core, root, "DEBUG", L["Debug output"], false,
		function() return Core.db.debug == true end,
		function(value) Core:SetDebug(value) end,
		L["Prints extra information to chat from every XpieUI addon. Useful when reporting a problem."])

	S:Header(layout, L["Text"])
	S:Dropdown(Core, root, "FONT_FACE", L["Font"], "default",
		function() return Core.db.font.face end,
		function(value) Core:SetFont(value, nil) end,
		function()
			local choices = {}
			for _, face in ipairs(Style:GetFaces()) do
				choices[#choices + 1] = { face.key, face.name }
			end
			return choices
		end,
		L["The font for all XpieUI text. Game default matches the rest of the game's interface, in every language."])
	S:Slider(Core, root, "FONT_SIZE", L["Text size"], 0,
		function() return Core.db.font.sizeOffset end,
		function(value) Core:SetFont(nil, value) end,
		S:WholeNumbers(Style.SIZE_OFFSET_MIN, Style.SIZE_OFFSET_MAX, function(value)
			value = math.floor(value + 0.5)
			return value > 0 and "+" .. value or tostring(value)
		end),
		L["Makes all XpieUI text smaller or larger, keeping the game's proportions between headers and text."])
end

Core:On("DB_READY", function()
	Style:Refresh()
	BuildPage()
end)

-- Every addon that loads at login has added its settings pages by now (see Libs/Settings.lua).
function Core:PLAYER_LOGIN()
	S:RegisterRoot()
end
Core:RegisterEvent("PLAYER_LOGIN")

Slash:RegisterCommand("", function()
	S:Open()
end)
Slash:RegisterCommand("debug", function()
	Core:SetDebug(not Core.db.debug)
	XpieUI.Say(Core.db.debug and L["Debug output on."] or L["Debug output off."])
end)
