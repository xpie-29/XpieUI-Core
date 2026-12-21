-- XpieUI: Core bootstrap. Creates the one family global, its API version and the library registry.
--
--   XpieUI.API                      goes up only on a breaking change to something addons rely on
--   XpieUI:RegisterLib(name, v, t)  each Libs/*.lua registers itself
--   XpieUI:Lib(name, minVersion)    the lib if its version >= minVersion, else nil and one warning
--   XpieUI:GetAddon(id)             a family addon made with XpieUI:NewAddon (Libs/Addon.lua)
local ADDON_NAME = ...

local version = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
if not version or version:find("@", 1, true) then
	version = "dev"
end

local XpieUI = {
	API = 1,
	version = version,
	FOLDER = ADDON_NAME,
	libs = {},
	addons = {},       -- id -> addon object
	addonOrder = {},   -- ids in registration order
}
_G.XpieUI = XpieUI

-- Nothing on screen names XpieUI outside the AddOns list and Options > AddOns (design doc §1).
-- Chat lines therefore carry no prefix: they look like the game's own system messages.
local function Join(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	return table.concat(parts, " ")
end

function XpieUI.Say(...)
	-- Notify.System: the player's system-message colour, like the game's own lines (Libs/Notify.lua).
	local text = Join(...)
	local notify = XpieUI.libs.Notify
	if notify then
		notify.lib.System(text)
	else
		print(text)
	end
end

-- The family debug switch (Options > AddOns > XpieUI).
function XpieUI.IsDebug()
	return type(XpieUI_CoreDB) == "table" and XpieUI_CoreDB.debug == true
end

-- Install problems (Core or a lib too old, saved data from a newer version): only with debug output on,
-- which the player turns on in Options > AddOns. Dev-only output: not localized on purpose.
function XpieUI.Warn(tag, ...)
	if XpieUI.IsDebug() then
		print("|cff999999" .. tag .. " debug:|r", Join(...))
	end
end

function XpieUI:RegisterLib(name, libVersion, lib)
	local existing = self.libs[name]
	if existing and existing.version >= libVersion then
		return existing.lib
	end
	lib.libVersion = libVersion
	self.libs[name] = { version = libVersion, lib = lib }
	return lib
end

local warned = {}
function XpieUI:Lib(name, minVersion)
	local entry = self.libs[name]
	if entry and entry.version >= (minVersion or 0) then
		return entry.lib
	end
	local key = name .. "@" .. tostring(minVersion)
	if not warned[key] then
		warned[key] = true
		XpieUI.Warn("core", ("library %s %d is needed but %s is installed. Update XpieUI: Core."):format(
			name, minVersion or 0, entry and tostring(entry.version) or "none"))
	end
	return nil
end

function XpieUI:GetAddon(id)
	return self.addons[id]
end

-- 12.0 "secret values": some API results are opaque while restricted (combat).
-- Check before comparing or formatting a value that can be secret.
function XpieUI.IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end
