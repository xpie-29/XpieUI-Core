-- Format: durations, dates and numbers, the same way in every XpieUI addon.
--   Format.Duration(75)        "1:15"        Format.Duration(3725)  "1:02:05"
--   Format.Date(t)             "21/12/2026"  (DD/MM/YYYY, Jeremy's choice for the family)
--   Format.DateTime(t)         "21/12/2026 14:05"
--   Format.Number(1234567)     "1,234,567"   (the game's own BreakUpLargeNumbers when it exists)
local Format = {}

function Format.Duration(seconds)
	seconds = math.max(0, math.floor(seconds))
	local h = math.floor(seconds / 3600)
	local m = math.floor(seconds % 3600 / 60)
	local s = seconds % 60
	if h > 0 then
		return ("%d:%02d:%02d"):format(h, m, s)
	end
	return ("%d:%02d"):format(m, s)
end

function Format.Date(t)
	return date("%d/%m/%Y", t)
end

function Format.DateTime(t)
	return date("%d/%m/%Y %H:%M", t)
end

function Format.Number(n)
	if BreakUpLargeNumbers then
		return BreakUpLargeNumbers(n)
	end
	local negative = n < 0
	local whole, fraction = tostring(math.abs(n)):match("^(%d+)(.*)$")
	whole = whole:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (negative and "-" or "") .. whole .. fraction
end

XpieUI:RegisterLib("Format", 1, Format)
