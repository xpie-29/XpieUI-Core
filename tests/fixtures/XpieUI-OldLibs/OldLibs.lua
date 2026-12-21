-- Needs libs this Core doesn't have (one too old, one missing): must stay off with one chat line.
local ADDON_NAME, ns = ...
local A = XpieUI:NewAddon("oldlibs", {
	folder = ADDON_NAME,
	title = "XpieUI: Old Libs",
	needs = 1,
	libs = { Format = 1, Map = 99, NoSuchLib = 1 },
	slash = "oldlibs",
})
ns.A = A
if not A then
	ns.off = true
	return
end
ns.on = true
