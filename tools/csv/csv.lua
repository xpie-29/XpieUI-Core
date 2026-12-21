-- CSV reader for the family's data build scripts (wago.tools client-table exports).
-- Usage, from an addon repo's build script:
--   local CSV = dofile(core .. "/tools/csv/csv.lua")
--   local rows = CSV.Read("references/wago/Item.csv")                 -- rows keyed by column name
--   local rows = CSV.Read(path, function(line) return line:find(...) end)  -- keep(line) skips early
-- Quoted fields are supported ("" escapes a quote). wago.tools exports have no embedded newlines
-- in the columns the family reads.
local CSV = {}

function CSV.ParseLine(line)
	local fields, i, n = {}, 1, #line
	while i <= n + 1 do
		if line:sub(i, i) == '"' then
			local parts, j = {}, i + 1
			while j <= n do
				local c = line:sub(j, j)
				if c == '"' then
					if line:sub(j + 1, j + 1) == '"' then
						parts[#parts + 1] = '"'
						j = j + 2
					else
						j = j + 1
						break
					end
				else
					parts[#parts + 1] = c
					j = j + 1
				end
			end
			fields[#fields + 1] = table.concat(parts)
			i = j + 1
		else
			local j = line:find(",", i, true) or n + 1
			fields[#fields + 1] = line:sub(i, j - 1)
			i = j + 1
		end
	end
	return fields
end

-- Reads a CSV into rows keyed by column name. keep(line) can skip lines before parsing.
-- A missing file stops the script with a hint to run fetch-wago.ps1.
function CSV.Read(path, keep)
	local f = io.open(path, "r")
	if not f then
		io.stderr:write(("missing %s: run fetch-wago.ps1 first\n"):format(path))
		os.exit(1)
	end
	local header = CSV.ParseLine((f:read("*l") or ""):gsub("\r$", ""))
	local rows = {}
	for line in f:lines() do
		line = line:gsub("\r$", "")
		if not keep or keep(line) then
			local fields = CSV.ParseLine(line)
			local row = {}
			for c, name in ipairs(header) do
				row[name] = fields[c]
			end
			rows[#rows + 1] = row
		end
	end
	f:close()
	return rows
end

return CSV
