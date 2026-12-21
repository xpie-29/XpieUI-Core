-- A family addon used by tests/test.lua: the same shape a real addon has.
local ADDON_NAME, ns = ...

local T = XpieUI:NewAddon("test", {
	folder = ADDON_NAME,
	title = "XpieUI: Test",
	needs = 1,
	libs = { Format = 1, Map = 1 },
	savedVariables = "XpieTest_DB",
	defaults = { settings = { size = 12, nested = { on = true } }, list = {} },
	schema = 2,
	migrations = {
		-- 2: "oldName" became settings.size
		[2] = function(db)
			if db.oldName then
				db.settings = db.settings or {}
				db.settings.size = db.oldName
				db.oldName = nil
			end
		end,
	},
	charVariables = "XpieTest_CharDB",
	charDefaults = { sessions = {} },
	slash = "test",
})
if not T then return end
ns.T = T

T.seen = {}
T:On("DB_READY", function(self)
	self.seen.dbReady = self.db ~= nil and self.charDB ~= nil
	local S = XpieUI:Lib("Settings", 1)
	local category, layout = S:RegisterAddonPage(self)
	S:Header(layout, "General")
	S:Checkbox(self, category, "ON", "On", true,
		function() return self.db.settings.nested.on end,
		function(v) self.db.settings.nested.on = v end)
	S:RegisterSubpage(self, "log", "Test Log")
end)
T:On("ADDON_LOADED", function(self, name) self.seen.otherLoaded = name end)
T:On("PING", function(self, n) self.seen.localPing = n end)
T:On("core.STYLE_CHANGED", function(self) self.seen.styleChanged = (self.seen.styleChanged or 0) + 1 end)

function T:OnSlash(msg) self.seen.slash = msg end

function T:PLAYER_LOGIN() self.seen.login = true end
T:RegisterEvent("PLAYER_LOGIN")
