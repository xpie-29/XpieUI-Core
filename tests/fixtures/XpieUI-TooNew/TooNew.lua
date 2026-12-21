-- Needs a newer Core than the one installed: must stay off with one chat line.
local ADDON_NAME, ns = ...
local A = XpieUI:NewAddon("toonew", { folder = ADDON_NAME, title = "XpieUI: Too New", needs = 99, slash = "toonew" })
if not A then
	ns.off = true
	return
end
ns.on = true
