-- DB: saved data with defaults and ordered schema migrations.
--
--   local db, ok = DB:Setup("XpieFFF_DB", {
--     defaults   = { settings = { ... } },   -- filled in wherever the saved table has nil
--     schema     = 2,                         -- this build's schema (default: highest migration, or 1)
--     migrations = { [2] = function(db) ... end },  -- migrations[n] upgrades schema n-1 to n
--     label      = "account",                 -- names the table in the "newer version" message
--     owner      = addon,                     -- prints through owner:Print
--   })
--
-- The schema version is stored in the table itself as db.schemaVersion. New tables start at the
-- current schema. Data saved by a newer build is left untouched, and ok is false: the addon must not
-- write to it (NewAddon sets addon.dbWritable from this).
-- To change a schema: bump `schema` and add migrations[n].
local L = XpieUI.L

local DB = {}

function DB.ApplyDefaults(db, defaults)
	for key, value in pairs(defaults) do
		if db[key] == nil then
			if type(value) == "table" then
				db[key] = {}
				DB.ApplyDefaults(db[key], value)
			else
				db[key] = value
			end
		elseif type(value) == "table" and type(db[key]) == "table" then
			DB.ApplyDefaults(db[key], value)
		end
	end
end

local function HighestMigration(migrations)
	local highest = 1
	for v in pairs(migrations or {}) do
		if type(v) == "number" and v > highest then
			highest = v
		end
	end
	return highest
end

-- Returns false if the data is from a newer schema than target.
function DB.Migrate(db, target, migrations)
	local current = db.schemaVersion or target
	if current > target then
		return false
	end
	for v = current + 1, target do
		local migrate = migrations and migrations[v]
		if migrate then
			migrate(db)
		end
		db.schemaVersion = v
	end
	db.schemaVersion = target
	return true
end

function DB:Setup(globalName, opts)
	opts = opts or {}
	local db = _G[globalName]
	if type(db) ~= "table" then
		db = {}
		_G[globalName] = db
	end
	local target = opts.schema or HighestMigration(opts.migrations)
	if next(db) == nil then
		db.schemaVersion = target
	end
	local ok = DB.Migrate(db, target, opts.migrations)
	if ok then
		DB.ApplyDefaults(db, opts.defaults or {})
	else
		local message = L["Saved data (%s) is from a newer version of the addon. It will not be changed."]:format(
			opts.label or globalName)
		if opts.owner then
			opts.owner:Print(message)
		else
			XpieUI.Say(message)
		end
	end
	return db, ok
end

XpieUI:RegisterLib("DB", 1, DB)
