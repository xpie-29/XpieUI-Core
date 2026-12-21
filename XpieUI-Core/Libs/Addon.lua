-- Addon: XpieUI:NewAddon builds a family addon object. The first line of code in each addon:
--
--   local FFF = XpieUI:NewAddon("fff", {
--     folder         = ADDON_NAME,          -- the addon's folder, from `local ADDON_NAME = ...`
--     title          = "XpieUI: Fishing For Fun",
--     needs          = 1,                   -- minimum XpieUI.API
--     libs           = { Map = 1, ... },    -- optional: every lib the addon uses, with its minimum version
--     savedVariables = "XpieFFF_DB",        -- optional: account saved data (Libs/DB.lua)
--     defaults = DEFAULTS, schema = 2, migrations = MIGRATIONS,
--     charVariables  = "XpieFFF_CharDB",    -- optional: per-character saved data
--     charDefaults = CHAR_DEFAULTS, charSchema = 2, charMigrations = CHAR_MIGRATIONS,
--     slash          = "fff",               -- optional: /xui fff
--   })
--   if not FFF then return end              -- Core too old: addon stays off (a debug line says why)
--
-- "Too old" is an API below `needs`, or any lib in `libs` missing or below its version (Addon v2;
-- a core before that ignores `libs`). Each of the addon's files then stops too: `if not ns.FFF then
-- return end`, before it looks up a lib, so nothing runs half-started and no Lua error follows.
--
-- The object has:
--   addon:RegisterEvent(event)       game events go to addon:EVENT_NAME(...)
--   addon:On(message, fn)            fn(addon, ...). "CATCH" is this addon's own message;
--                                    "fff.CATCH" / "core.STYLE_CHANGED" are family messages.
--   addon:Fire(message, ...)         delivers locally as message and family-wide as "<id>.message"
--   addon:Print(...)  addon:Debug(...)  addon.IsSecret(value)
--   addon.db, addon.charDB, addon.dbWritable   set at the addon's ADDON_LOADED, before DB_READY
--   addon:OnSlash(msg)               define it to handle /xui <slash>; without it the route opens
--                                    the addon's settings page
-- Messages every addon gets: DB_READY (its saved data is set up) and ADDON_LOADED(name) for any
-- other addon that loads later (Blizzard's load-on-demand UI, for example).
local L = XpieUI.L

local Addon = {}
local AddonMixin = {}
Addon.mixin = AddonMixin

-- Family-wide listeners: message -> list of { addon, fn }.
local familyListeners = {}

local function IsFamilyMessage(message)
	return message:find(".", 1, true) ~= nil
end

-- Delivers a family message ("<id>.MESSAGE") to every addon listening for it.
function XpieUI:FireFamily(message, ...)
	local list = familyListeners[message]
	if not list then
		return
	end
	for _, entry in ipairs(list) do
		entry.fn(entry.addon, ...)
	end
end

function AddonMixin:On(message, fn)
	if IsFamilyMessage(message) then
		familyListeners[message] = familyListeners[message] or {}
		table.insert(familyListeners[message], { addon = self, fn = fn })
		return
	end
	local callbacks = self.callbacks
	callbacks[message] = callbacks[message] or {}
	table.insert(callbacks[message], fn)
end

function AddonMixin:Fire(message, ...)
	local list = self.callbacks[message]
	if list then
		for _, fn in ipairs(list) do
			fn(self, ...)
		end
	end
	XpieUI:FireFamily(self.id .. "." .. message, ...)
end

function AddonMixin:RegisterEvent(event)
	self.eventFrame:RegisterEvent(event)
end

function AddonMixin:RegisterUnitEvent(event, ...)
	self.eventFrame:RegisterUnitEvent(event, ...)
end

function AddonMixin:UnregisterEvent(event)
	self.eventFrame:UnregisterEvent(event)
end

-- A chat line in the game's system-message colour, with no addon name (design doc §1: nothing on
-- screen names XpieUI outside the AddOns list and Options > AddOns). Word it like a native message.
function AddonMixin:Print(...)
	XpieUI.Say(...)
end

-- Prints when the family debug switch (XpieUI page) or this addon's own debugMode is on.
-- Dev-only output: not localized on purpose.
function AddonMixin:Debug(...)
	if self.debugMode or XpieUI.IsDebug() then
		print("|cff999999" .. self.id .. " debug:|r", ...)
	end
end

AddonMixin.IsSecret = XpieUI.IsSecret

-- Opens this addon's settings page, or one of its subpages registered with Settings:RegisterSubpage.
function AddonMixin:OpenSettings(page)
	XpieUI:Lib("Settings", 1):Open(self, page)
end

local function SetupSavedData(addon, opts)
	local DB = XpieUI:Lib("DB", 1)
	local ok = true
	if opts.savedVariables then
		local db, fine = DB:Setup(opts.savedVariables, {
			defaults = opts.defaults, schema = opts.schema, migrations = opts.migrations,
			label = L["account"], owner = addon,
		})
		addon.db, ok = db, ok and fine
	end
	if opts.charVariables then
		local db, fine = DB:Setup(opts.charVariables, {
			defaults = opts.charDefaults, schema = opts.charSchema, migrations = opts.charMigrations,
			label = L["character"], owner = addon,
		})
		addon.charDB, ok = db, ok and fine
	end
	-- When false, the addon must not write to its saved data (it's from a newer version).
	addon.dbWritable = ok
end

-- Every lib in `libs` (name -> minimum version) is here at that version or newer. Looked up
-- directly, not through XpieUI:Lib, so a missing one adds no warning to NewAddon's own line.
local function HasLibs(id, core, libs)
	for name, minVersion in pairs(libs or {}) do
		local entry = core.libs[name]
		if not entry or entry.version < minVersion then
			XpieUI.Warn(id, ("NewAddon: lib %s %d needed, %s installed"):format(
				name, minVersion, entry and tostring(entry.version) or "none"))
			return false
		end
	end
	return true
end

function XpieUI:NewAddon(id, opts)
	opts = opts or {}
	local title = opts.title or id
	if (opts.needs or 1) > self.API or not HasLibs(id, self, opts.libs) then
		XpieUI.Warn(id, title .. " needs a newer XpieUI: Core.")
		return nil
	end
	assert(type(id) == "string" and id ~= "" and not id:find("[%s%.]"), "XpieUI:NewAddon: id must be a word without dots")
	assert(not self.addons[id], "XpieUI:NewAddon: " .. id .. " is already registered")
	assert(opts.folder, "XpieUI:NewAddon: opts.folder is required (local ADDON_NAME = ...)")

	local version = C_AddOns.GetAddOnMetadata(opts.folder, "Version")
	if not version or version:find("@", 1, true) then
		version = "dev"
	end

	local addon = setmetatable({
		id = id,
		title = title,
		folder = opts.folder,
		version = version,
		options = opts,
		callbacks = {},
		api = {},   -- public API: XpieUI:GetAddon(id).api
	}, { __index = AddonMixin })

	local frame = CreateFrame("Frame")
	addon.eventFrame = frame
	frame:SetScript("OnEvent", function(_, event, ...)
		if event == "ADDON_LOADED" then
			local name = ...
			if name == addon.folder and not addon.loaded then
				addon.loaded = true
				SetupSavedData(addon, opts)
				addon:Fire("DB_READY")
			else
				addon:Fire("ADDON_LOADED", name)
			end
			return
		end
		local handler = addon[event]
		if handler then
			handler(addon, ...)
		end
	end)
	frame:RegisterEvent("ADDON_LOADED")

	self.addons[id] = addon
	self.addonOrder[#self.addonOrder + 1] = id

	if opts.slash then
		XpieUI:Lib("Slash", 1):Register(opts.slash, title, function(msg)
			if addon.OnSlash then
				addon:OnSlash(msg)
			else
				addon:OpenSettings()
			end
		end)
	end

	self:FireFamily("core.ADDON_REGISTERED", addon)
	return addon
end

XpieUI:RegisterLib("Addon", 3, Addon)
