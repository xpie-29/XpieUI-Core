-- Keys: key names from player input, and combat-safe override bindings.
--
--   Keys.NormalizeKey("<shift-f>")      "SHIFT-F"; nil if it isn't a usable key
--   XpieUI:RunOutOfCombat(fn, tag)      runs fn now, or once combat ends. A later call with the same
--                                       tag replaces a queued one, so only the newest state applies.
--   Keys:SetOverrides(owner, list)      replaces owner's override bindings, out of combat:
--     list = { { key = "SPACE", click = "MyButton" }, { key = "F", command = "INTERACTTARGET" } }
--     An empty list (or nil) clears them. Override bindings are never saved and never touch the
--     player's own bindings.
local Keys = {}

local MODIFIERS = { ALT = true, CTRL = true, SHIFT = true, META = true }

-- Turns player input like "<shift-f>" or "Shift - Button4" into a binding string
-- ("SHIFT-F", "SHIFT-BUTTON4"). Returns nil if it isn't a usable key: modifiers
-- only, or characters that never appear in key names. "-" itself is MINUS.
function Keys.NormalizeKey(input)
	local key = (input or ""):upper():gsub("[<>%[%]\"']", ""):gsub("%s+", "")
	if key == "" or key:find("[^%w%-]") then
		return nil
	end
	local parts = {}
	for part in key:gmatch("[^%-]+") do
		parts[#parts + 1] = part
	end
	local main = parts[#parts]
	if not main or MODIFIERS[main] then
		return nil
	end
	for i = 1, #parts - 1 do
		if not MODIFIERS[parts[i]] then
			return nil
		end
	end
	return table.concat(parts, "-")
end

-- Combat queue: { tag, fn } in call order; a tagged entry is replaced in place by a newer one.
local queue = {}

function XpieUI:RunOutOfCombat(fn, tag)
	if not InCombatLockdown() then
		fn()
		return true
	end
	if tag then
		for _, entry in ipairs(queue) do
			if entry.tag == tag then
				entry.fn = fn
				return false
			end
		end
	end
	queue[#queue + 1] = { tag = tag, fn = fn }
	return false
end
Keys.RunOutOfCombat = function(_, fn, tag) return XpieUI:RunOutOfCombat(fn, tag) end

function Keys:Flush()
	local pending = queue
	queue = {}
	for _, entry in ipairs(pending) do
		entry.fn()
	end
end

function Keys:SetOverrides(owner, list)
	return XpieUI:RunOutOfCombat(function()
		ClearOverrideBindings(owner)
		for _, binding in ipairs(list or {}) do
			if binding.click then
				SetOverrideBindingClick(owner, true, binding.key, binding.click, binding.mouseButton or "LeftButton")
			else
				SetOverrideBinding(owner, true, binding.key, binding.command)
			end
		end
	end, owner)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function()
	Keys:Flush()
end)

XpieUI:RegisterLib("Keys", 1, Keys)
