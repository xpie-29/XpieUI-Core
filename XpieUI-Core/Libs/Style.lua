-- Style: the family's text look, built on Blizzard's own font objects.
--
-- At load Core makes one font object per role, each a copy of a Blizzard font object, so by default
-- XpieUI text is identical to native text:
--   XpieUI_Font_header  GameFontNormalLarge      XpieUI_Font_small   GameFontHighlightSmall
--   XpieUI_Font_body    GameFontHighlight        XpieUI_Font_number  NumberFontNormal
-- The family font setting (XpieUI page: face and a size offset) changes only these objects, and
-- every string using them follows, the way Blizzard's UI works.
--
--   Style:ApplyFont(fontString, role)            fontString:SetFontObject(XpieUI_Font_<role>)
--   Style:GetFontObject(role)                    the font object
--   Style:GetFont(role, extraOffset)             path, size, flags (family face and size + extraOffset)
--   Style:GetBaseSize(role)                      size of the Blizzard font the role copies (v2)
--   Style:CreateFont(name, role, getOffset)      an addon's own font object that follows the family
--                                                font plus getOffset() (an addon's own size setting);
--                                                call Style:Refresh() after that setting changes
--   Style.colors.header / .value                 NORMAL_FONT_COLOR (gold) / HIGHLIGHT_FONT_COLOR (white)
-- On a change Core fires "core.STYLE_CHANGED": only addons that cache text sizes for layout need it.
local L = XpieUI.L

local Style = {
	ROLES = { "header", "body", "small", "number" },
	BASE = {
		header = "GameFontNormalLarge",
		body = "GameFontHighlight",
		small = "GameFontHighlightSmall",
		number = "NumberFontNormal",
	},
	SIZE_OFFSET_MIN = -2,
	SIZE_OFFSET_MAX = 4,
	MIN_SIZE = 6,
	objects = {},   -- role -> family font object
	base = {},      -- role -> { path, size, flags } of the Blizzard object it copies
	custom = {},    -- list of { object, role, getOffset } from Style:CreateFont
}

-- Fonts the game itself ships. "default" follows each role's Blizzard font, which is the right one
-- for the client's locale. The others are Latin-only files, so they're offered on Latin clients only.
-- (File list to confirm against the 12.1.7 client's Fonts\ folder.)
local FACES = {
	{ key = "default", name = L["Game default"] },
	{ key = "friz", name = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
	{ key = "arialn", name = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
	{ key = "morpheus", name = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
	{ key = "skurri", name = "Skurri", path = "Fonts\\SKURRI.TTF" },
}
local LATIN = { enUS = true, enGB = true, deDE = true, frFR = true, esES = true, esMX = true, itIT = true, ptBR = true }

function Style:GetFaces()
	if LATIN[GetLocale()] then
		return FACES
	end
	return { FACES[1] }
end

local function FacePath(key)
	if not LATIN[GetLocale()] then
		return nil
	end
	for _, face in ipairs(FACES) do
		if face.key == key then
			return face.path
		end
	end
end

-- Current family setting: { face = "default", sizeOffset = 0 } (XpieUI_CoreDB.font).
local function Setting()
	local db = XpieUI_CoreDB
	return type(db) == "table" and type(db.font) == "table" and db.font or { face = "default", sizeOffset = 0 }
end

local function Clamp(n, low, high)
	return math.max(low, math.min(high, n))
end

function Style:GetFont(role, extraOffset)
	local base = self.base[role] or self.base.body
	local font = Setting()
	local offset = Clamp(tonumber(font.sizeOffset) or 0, self.SIZE_OFFSET_MIN, self.SIZE_OFFSET_MAX)
	local size = math.max(self.MIN_SIZE, base.size + offset + (extraOffset or 0))
	return FacePath(font.face) or base.path, size, base.flags
end

-- The size of the Blizzard font a role copies, before the family size offset. An addon whose own
-- setting is a size (not an offset) passes setting - GetBaseSize(role) as CreateFont's offset, so
-- its slider keeps meaning "this size" and the family offset still applies on top.
function Style:GetBaseSize(role)
	return (self.base[role] or self.base.body).size
end

function Style:GetFontObject(role)
	return self.objects[role] or self.objects.body
end

function Style:ApplyFont(fontString, role)
	fontString:SetFontObject(self:GetFontObject(role))
end

local function ApplyCustom(entry)
	entry.object:CopyFontObject(Style:GetFontObject(entry.role))
	entry.object:SetFont(Style:GetFont(entry.role, entry.getOffset and entry.getOffset() or 0))
end

function Style:CreateFont(name, role, getOffset)
	local entry = { object = CreateFont(name), role = role, getOffset = getOffset }
	self.custom[#self.custom + 1] = entry
	ApplyCustom(entry)
	return entry.object
end

-- Re-applies the family setting to every XpieUI font object and tells the family.
function Style:Refresh()
	for _, role in ipairs(self.ROLES) do
		self.objects[role]:SetFont(self:GetFont(role))
	end
	for _, entry in ipairs(self.custom) do
		ApplyCustom(entry)
	end
	XpieUI:FireFamily("core.STYLE_CHANGED")
end

for _, role in ipairs(Style.ROLES) do
	local blizzard = _G[Style.BASE[role]]
	local object = CreateFont("XpieUI_Font_" .. role)
	object:CopyFontObject(blizzard)
	local path, size, flags = blizzard:GetFont()
	Style.base[role] = { path = path, size = size, flags = flags }
	Style.objects[role] = object
end

Style.colors = {
	header = NORMAL_FONT_COLOR,
	value = HIGHLIGHT_FONT_COLOR,
}

XpieUI:RegisterLib("Style", 2, Style)
