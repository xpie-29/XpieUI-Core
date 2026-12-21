-- Professions: each profession's skill line per expansion (Classic Fishing, Outland Fishing, ...), for
-- every profession. Fishing For Fun's FISHING_SKILL_LINES, made general.
--   Professions.SkillLine(professionID, expansion)   the line, or nil (Professions.SkillLine(356, 0) = 2592)
--   Professions.SkillLines(professionID)             { [expansion] = line, ... }: a copy, yours to keep
--   Professions.ZoneSkillLine(professionID, mapID)   the line for the expansion of the map's zone (Map lib)
--   Professions.LineInfo(skillLineID)                professionID, expansion of an expansion line; nil else
--   Professions.FISHING, Professions.COOKING          356, 185
-- Data/SkillLines.lua, built from the client tables (tools/build-data.lua): the 13 professions with
-- expansion lines (Fishing, Cooking and the primary professions). The table isn't handed out: read it
-- through these, so no addon can change it for the others.
local _, ns = ...

local Professions = { FISHING = 356, COOKING = 185 }
local Map -- XpieUI:Lib("Map", 1), looked up on first use (libs load in TOC order)

-- [skillLineID] = { professionID, expansion }, built on first use.
local byLine

function Professions.SkillLine(professionID, expansion)
	local lines = ns.PROFESSION_SKILL_LINES[professionID]
	return lines and expansion and lines[expansion] or nil
end

function Professions.SkillLines(professionID)
	local copy = {}
	for expansion, line in pairs(ns.PROFESSION_SKILL_LINES[professionID] or {}) do
		copy[expansion] = line
	end
	return copy
end

function Professions.ZoneSkillLine(professionID, mapID)
	Map = Map or XpieUI:Lib("Map", 1)
	return Professions.SkillLine(professionID, Map.GetZoneExpansion(mapID))
end

function Professions.LineInfo(skillLineID)
	if not byLine then
		byLine = {}
		for professionID, lines in pairs(ns.PROFESSION_SKILL_LINES) do
			for expansion, line in pairs(lines) do
				byLine[line] = { professionID, expansion }
			end
		end
	end
	local entry = byLine[skillLineID]
	if entry then
		return entry[1], entry[2]
	end
	return nil
end

XpieUI:RegisterLib("Professions", 1, Professions)
