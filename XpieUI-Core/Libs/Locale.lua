-- Locale: one L table per addon. Keys are the English strings, and a missing translation falls back
-- to the key itself, so enUS needs no entries of its own.
--   local L = XpieUI:Lib("Locale", 1):New()
-- Other locales fill the same table from their own files, guarded by GetLocale():
--   if GetLocale() ~= "deDE" then return end
--   L["Commands:"] = "Befehle:"
local Locale = {}

function Locale:New()
	return setmetatable({}, {
		__index = function(t, key)
			rawset(t, key, key)
			return key
		end,
	})
end

XpieUI:RegisterLib("Locale", 1, Locale)

-- Core's own strings.
XpieUI.L = Locale:New()
