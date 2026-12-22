-- Map: where a map is in the world, the same way in every XpieUI addon. Moved from Fishing For Fun.
--   Map.GetZoneMapID(mapID)      the zone a map belongs to: sub-zone maps (New Tinkertown) climb to their
--                                zone (Dun Morogh); continents and above, or maps the game can't read,
--                                give back the map itself
--   Map.GetMapName(mapID)        the map's name (C_Map.GetMapInfo), or nil
--   Map.GetContinentMapID(mapID) (v2) the continent a map sits on (Eastern Kingdoms, Kalimdor, The Maelstrom),
--                                climbing parentMapID to Enum.UIMapType.Continent; nil above or outside one
--   Map.GetZoneExpansion(mapID)  the expansion of the map's zone (0 Classic ... 11 Midnight), or nil.
--                                Data/Zones.lua, built from the client tables (tools/build-data.lua)
--   Map.ExpansionName(expansion) the game's own name (EXPANSION_NAME0 ...), or "Expansion n"
-- The zone table isn't handed out: read it through these, so no addon can change it for the others.
-- C_Map.GetMapInfo: mapType (Enum.UIMapType: 3 = Zone, lower = continent and up), parentMapID.
local _, ns = ...

local Map = {}
local ZONE_MAP_TYPE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
local CONTINENT_MAP_TYPE = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2

function Map.GetZoneMapID(mapID)
	local id = mapID
	for _ = 1, 10 do
		local info = id and C_Map.GetMapInfo(id)
		if not info or info.mapType <= ZONE_MAP_TYPE then
			return info and info.mapType == ZONE_MAP_TYPE and id or mapID
		end
		if not info.parentMapID or info.parentMapID == 0 then
			return mapID
		end
		id = info.parentMapID
	end
	return mapID
end

function Map.GetContinentMapID(mapID)
	local id = mapID
	for _ = 1, 10 do
		local info = id and C_Map.GetMapInfo(id)
		if not info or info.mapType < CONTINENT_MAP_TYPE then
			return nil
		end
		if info.mapType == CONTINENT_MAP_TYPE then
			return id
		end
		id = info.parentMapID
	end
	return nil
end

function Map.GetMapName(mapID)
	local info = mapID and C_Map.GetMapInfo(mapID)
	return info and info.name or nil
end

function Map.GetZoneExpansion(mapID)
	if not mapID then
		return nil
	end
	return ns.ZONE_EXPANSION[Map.GetZoneMapID(mapID)]
end

function Map.ExpansionName(expansion)
	return _G["EXPANSION_NAME" .. expansion] or ("Expansion %d"):format(expansion)
end

XpieUI:RegisterLib("Map", 2, Map) -- 2: GetContinentMapID
