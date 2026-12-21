-- A later file: stops before looking up a lib when the addon stayed off.
local _, ns = ...
if not ns.A then return end
ns.laterRan = XpieUI:Lib("NoSuchLib", 1) ~= nil
