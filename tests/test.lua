-- Core's own tests, on the family harness (tools/test/harness.lua).
-- From the repo root: luajit tests/test.lua
local here = (arg[0]:gsub("\\", "/"):match("^(.*)/") or ".")
local H = dofile(here .. "/../tools/test/harness.lua")
local check = H.check
local FIXTURES = here .. "/fixtures"
local TEST = { dir = FIXTURES .. "/XpieUI-Test" }
local TOONEW = { dir = FIXTURES .. "/XpieUI-TooNew" }
local OLDLIBS = { dir = FIXTURES .. "/XpieUI-OldLibs" }

local function chatHas(text)
	for _, line in ipairs(H.chat) do
		if line:find(text, 1, true) then return true end
	end
	return false
end

-- Init: one global, API version, library registry ---------------------------------------------------
local ns = H.Load({ TEST })
check(type(XpieUI) == "table" and XpieUI.API == 1, "XpieUI global with API 1")
check(XpieUI.version == "dev", "unpackaged version reads dev")
for _, name in ipairs({ "Locale", "Addon", "DB", "Slash", "Settings", "Format", "ItemCache", "Keys", "Style" }) do
	check(XpieUI:Lib(name, 1) ~= nil, "lib " .. name .. " v1 registered")
end
-- Nothing names XpieUI on screen (design doc §1): install problems go to debug output only.
H.chat = {}
check(XpieUI:Lib("Format", 2) == nil, "too-old lib returns nil")
check(#H.chat == 0, "debug off: no chat line")
XpieUI_CoreDB.debug = true
check(XpieUI:Lib("Format", 3) == nil and chatHas("library Format 3 is needed"), "debug on: warns")
local warnings = #H.chat
XpieUI:Lib("Format", 3)
check(#H.chat == warnings, "the warning prints once")
XpieUI_CoreDB.debug = false
check(XpieUI:Lib("Nope", 1) == nil, "unknown lib is nil")
check(XpieUI:RegisterLib("Format", 1, {}) == XpieUI:Lib("Format", 1), "re-registering the same version keeps the first")

-- Addon: NewAddon, saved data, events, messages ----------------------------------------------------------
local T = ns["XpieUI-Test"].T
check(T and XpieUI:GetAddon("test") == T, "GetAddon finds the addon")
check(T.title == "XpieUI: Test" and T.folder == "XpieUI-Test" and T.version == "dev", "addon fields")
check(T.seen.dbReady, "DB_READY after saved data is set up")
check(XpieTest_DB.settings.size == 12 and XpieTest_DB.settings.nested.on == true, "account defaults applied")
check(XpieTest_DB.schemaVersion == 2, "fresh data starts at the current schema")
check(XpieTest_CharDB.sessions and XpieTest_CharDB.schemaVersion == 1, "character data with its own schema")
check(T.db == XpieTest_DB and T.charDB == XpieTest_CharDB and T.dbWritable, "db handles, writable")
check(T.seen.login, "addon's own game event handler (PLAYER_LOGIN)")
check(XpieUI:GetAddon("core") and XpieUI_CoreDB.debug == false, "Core is an addon too, with its saved data")

-- Other addons loading reach every family addon as the ADDON_LOADED message
H.Event("ADDON_LOADED", "Blizzard_Professions")
check(T.seen.otherLoaded == "Blizzard_Professions", "ADDON_LOADED message for other addons")

-- Messages: local, then family-wide with the addon's id as prefix
local core = XpieUI:GetAddon("core")
local heard
core:On("test.PING", function(self, n) heard = { self = self, n = n } end)
T:Fire("PING", 5)
check(T.seen.localPing == 5, "local message")
check(heard and heard.n == 5 and heard.self == core, "family message test.PING reaches another addon, as itself")
T.seen.localPing = nil
core:Fire("PING", 6)
check(T.seen.localPing == nil, "another addon's local message doesn't leak")

-- Print and Debug
H.chat = {}
T:Print("hello", 3)
check(H.LastChat() == "hello 3", "Print: no addon name or XpieUI prefix")
local color = H.systemLines[#H.systemLines]
check(color and color.text == "hello 3" and color.r == 1 and color.g == 1 and color.b == 0, "Print: a system line (Notify.System)")
T:Debug("hidden")
check(#H.chat == 1, "debug off: nothing")
T.debugMode = true
T:Debug("own switch")
check(H.LastChat():find("own switch", 1, true), "addon's own debug switch")
T.debugMode = nil
H.Xui("debug")
check(XpieUI_CoreDB.debug == true, "/xui debug turns the family switch on")
T:Debug("family switch")
check(H.LastChat():find("family switch", 1, true), "family debug switch prints for every addon")
H.Xui("debug")
check(XpieUI_CoreDB.debug == false, "/xui debug again turns it off")

-- IsSecret
check(T.IsSecret(5) == false and XpieUI.IsSecret("x") == false, "IsSecret without secret values")
_G.issecretvalue = function(v) return v == "secret" end
check(T.IsSecret("secret") == true, "IsSecret with the game's issecretvalue")
_G.issecretvalue = nil

-- Too-new addon: stays off with no chat line (a debug line when debug is on); the others are fine
H.chat = {}
local ns2 = H.Load({ TOONEW, TEST })
check(ns2["XpieUI-TooNew"].off and not ns2["XpieUI-TooNew"].on, "addon needing a newer API stays off")
check(#H.chat == 0, "debug off: no chat line")
H.chat = {}
XpieUI_CoreDB = { debug = true }
ns2 = H.Load({ TOONEW, TEST })
check(chatHas("toonew debug:") and chatHas("needs a newer XpieUI: Core."), "debug on: one debug line")
XpieUI_CoreDB = nil
check(XpieUI:GetAddon("toonew") == nil and ns2["XpieUI-Test"].T, "not registered; the next addon still loads")

-- Missing or too-old libs: stays off with no chat line (debug lines when debug is on), later files stop quietly
H.chat = {}
local ns3 = H.Load({ OLDLIBS, TEST })
check(ns3["XpieUI-OldLibs"].off and not ns3["XpieUI-OldLibs"].on, "addon needing a missing or newer lib stays off")
check(#H.chat == 0, "debug off: nothing in chat")
XpieUI_CoreDB = { debug = true }
ns3 = H.Load({ OLDLIBS, TEST })
check(chatHas("oldlibs debug:") and chatHas("needs a newer XpieUI: Core.") and chatHas("NewAddon: lib"),
	"debug on: debug lines say which lib")
XpieUI_CoreDB = nil
check(ns3["XpieUI-OldLibs"].laterRan == nil, "its later files stop before looking up a lib")
check(XpieUI:GetAddon("oldlibs") == nil and ns3["XpieUI-Test"].T, "not registered; an addon whose libs are all here loads")
check(XpieUI:Lib("Addon", 3) ~= nil, "Addon v3 (NewAddon checks libs; Print has no prefix)")

-- DB: migrations, newer data, defaults never overwrite ------------------------------------------------
XpieTest_DB = { schemaVersion = 1, oldName = 16, list = { 1, 2 } }
XpieTest_CharDB = nil
ns = H.Load({ TEST })
T = ns["XpieUI-Test"].T
check(XpieTest_DB.settings.size == 16 and XpieTest_DB.oldName == nil, "migration 2 ran")
check(XpieTest_DB.schemaVersion == 2, "schema stored")
check(#XpieTest_DB.list == 2, "defaults don't overwrite saved values")
check(XpieTest_DB.settings.nested.on == true, "defaults fill nested tables")

H.chat = {}
XpieTest_DB = { schemaVersion = 9, settings = { size = 30 } }
ns = H.Load({ TEST })
T = ns["XpieUI-Test"].T
check(not T.dbWritable, "data from a newer schema: not writable")
check(XpieTest_DB.schemaVersion == 9 and XpieTest_DB.settings.nested == nil, "and left untouched")
check(#H.chat == 0, "debug off: no chat line")
H.chat = {}
XpieUI_CoreDB = { debug = true }
XpieTest_DB = { schemaVersion = 9 }
H.Load({ TEST })
check(chatHas("test debug:") and chatHas("XpieTest_DB (account) is from a newer version"), "debug on: a debug line")
XpieUI_CoreDB = nil
XpieTest_DB = nil

local DB = XpieUI:Lib("DB", 1)
_G.Plain_DB = nil
local plain, ok = DB:Setup("Plain_DB", { defaults = { a = 1 } })
check(ok and plain.a == 1 and plain.schemaVersion == 1 and _G.Plain_DB == plain, "DB:Setup on its own")

-- Slash: /xui routes --------------------------------------------------------------------------------------
ns = H.Load({ TEST })
T = ns["XpieUI-Test"].T
H.Xui("test")
check(T.seen.slash == "", "/xui test calls the handler with nothing")
H.Xui("testLog extra Words")
check(T.seen.slash == "log extra Words", "/xui testLog extra Words: command lowercased, args kept")
H.Xui("TEST log")
check(T.seen.slash == "log", "/xui TEST log: case-insensitive, spaced form")
H.chat = {}
H.Xui("nothing")
check(chatHas("/xui test - Test"), "unknown name lists the addons")
H.chat = {}
H.Xui("list")
check(chatHas("/xui test - Test") and chatHas("/xui debug"), "/xui list")
for _, line in ipairs(H.chat) do
	check(not line:find("XpieUI", 1, true), "/xui list never names XpieUI: " .. line)
end
H.openedCategory = nil
H.Xui("")
check(H.openedCategory == XpieUI.Settings.root:GetID(), "/xui alone opens the XpieUI page")
-- Without OnSlash the route opens the addon's settings page
T.OnSlash = nil
H.Xui("test")
check(H.openedCategory == T.settingsCategory:GetID(), "no OnSlash: /xui test opens its page")
-- Longest name wins
local Slash = XpieUI:Lib("Slash", 1)
local got
Slash:Register("te", "short", function(msg) got = "te:" .. msg end)
Slash:Register("test2", "longer", function(msg) got = "test2:" .. msg end)
H.Xui("test2go")
check(got == "test2:go", "longest registered name wins")
H.Xui("tex")
check(got == "te:x", "shorter name still routes")

-- Settings: tree, registration at login, controls ------------------------------------------------------
ns = H.Load({ TEST })
T = ns["XpieUI-Test"].T
local S = XpieUI.Settings
check(#H.addOnCategories == 1 and H.addOnCategories[1] == S.root, "only the XpieUI root goes to the AddOns list")
check(S.root.name == "XpieUI", "root named XpieUI")
check(S.root.subcategories[1] == "Test", "addon page under XpieUI, named without the prefix")
check(T.settingsCategory.subcategories[1] == "Test Log", "subpage under the addon page")
S:RegisterRoot()
check(#H.addOnCategories == 1, "registering the root twice is ignored")
check(H.settings.XPIEUI_TEST_ON and H.settings.XPIEUI_TEST_ON.kind == "checkbox", "variables are prefixed with the addon id")
H.settings.XPIEUI_TEST_ON.set(false)
check(XpieTest_DB.settings.nested.on == false and H.settings.XPIEUI_TEST_ON.get() == false, "proxy get/set")
T:OpenSettings("log")
check(H.categoriesByID[H.openedCategory].name == "Test Log", "OpenSettings(key) opens the subpage")
T:OpenSettings("nope")
check(H.openedCategory == T.settingsCategory:GetID(), "unknown key opens the addon page")
-- Root page: Debug, Font, Text size
local rootHeaders = {}
for _, init in ipairs(S.rootLayout.initializers) do
	if init.header then rootHeaders[#rootHeaders + 1] = init.header end
end
check(table.concat(rootHeaders, ",") == "General,Text", "root page headers")
check(H.settings.XPIEUI_CORE_DEBUG.kind == "checkbox", "Debug checkbox")
check(H.settings.XPIEUI_CORE_FONT_FACE.kind == "dropdown", "Font dropdown")
check(#H.settingsOptions.XPIEUI_CORE_FONT_FACE == 5 and H.settingsOptions.XPIEUI_CORE_FONT_FACE[1].value == "default",
	"font choices: game default first, then the game's own fonts")
local size = H.settings.XPIEUI_CORE_FONT_SIZE
check(size.kind == "slider" and size.options.low == -2 and size.options.high == 4, "text size -2..+4")
check(size.options.format(2) == "+2" and size.options.format(-1) == "-1" and size.options.format(0) == "0", "size label")
-- Dropdown/slider/button/color helpers
local cat, layout = S:RegisterSubpage(T, "other", "Other")
local value = "a"
S:Dropdown(T, cat, "PICK", "Pick", "a", function() return value end, function(v) value = v end, { { "a", "A" }, { "b", "B" } })
check(#H.settingsOptions.XPIEUI_TEST_PICK == 2 and H.settingsOptions.XPIEUI_TEST_PICK[2].label == "B", "dropdown choices")
local clicked
S:Button(layout, "Reset it", "Reset", function() clicked = true end)
H.settingsButtons["Reset it"]()
check(clicked, "button")
local color = { r = 1, g = 0, b = 0 }
S:ColorButton(layout, "Color", "Choose...", function() return color end, function(r, g, b) color = { r = r, g = g, b = b } end)
H.settingsButtons.Color()
H.PickColor(0, 1, 0)
check(color.g == 1, "color picker applies live")
H.colorPicker.cancelFunc({ r = 1, g = 0, b = 0 })
check(color.r == 1 and color.g == 0, "cancel restores")
local okDup = pcall(S.Checkbox, S, T, cat, "ON", "On again", true, function() end, function() end)
check(not okDup, "the same variable twice is caught (harness)")

-- Settings when an addon loads after login (load on demand): its page still attaches
local late = XpieUI:NewAddon("late", { folder = "XpieUI-Late", title = "XpieUI: Late" })
H.Event("ADDON_LOADED", "XpieUI-Late")
S:RegisterAddonPage(late)
check(S.root.subcategories[#S.root.subcategories] == "Late", "late page attaches under XpieUI")

-- Format -------------------------------------------------------------------------------------------------
local Format = XpieUI:Lib("Format", 1)
check(Format.Duration(75) == "1:15" and Format.Duration(3725) == "1:02:05" and Format.Duration(-3) == "0:00", "Duration")
check(Format.Date(0):match("^%d%d/%d%d/%d%d%d%d$"), "Date DD/MM/YYYY")
check(Format.DateTime(0):match("^%d%d/%d%d/%d%d%d%d %d%d:%d%d$"), "DateTime")
check(Format.Number(1234567) == "1,234,567" and Format.Number(999) == "999" and Format.Number(-1234.5) == "-1,234.5", "Number")
_G.BreakUpLargeNumbers = function() return "game" end
check(Format.Number(5) == "game", "uses the game's BreakUpLargeNumbers")
_G.BreakUpLargeNumbers = nil

-- ItemCache ----------------------------------------------------------------------------------------------
local ItemCache = XpieUI:Lib("ItemCache", 1)
local realName = C_Item.GetItemNameByID
local cached = {}
C_Item.GetItemNameByID = function(id) return cached[id] end
local requested
C_Item.RequestLoadItemDataByID = function(id) requested = id end
local got1, got2
check(ItemCache:Name(6303, function(name) got1 = name end) == nil and requested == 6303, "uncached: nil and requested")
ItemCache:Name(6303, function(name) got2 = name end)
local batches = {}
XpieUI:GetAddon("core"):On("core.ITEMS_LOADED", function(_, ids) batches[#batches + 1] = ids end)
cached[6303] = "Raw Slitherskin Mackerel"
H.Event("GET_ITEM_INFO_RECEIVED", 6303, true)
H.Event("GET_ITEM_INFO_RECEIVED", 6291, true)
check(got1 == "Raw Slitherskin Mackerel" and got2 == got1, "callbacks run when the name arrives")
check(#batches == 0, "batch waits")
H.RunTimers()
check(#batches == 1 and #batches[1] == 2 and batches[1][1] == 6291, "one batched ITEMS_LOADED with both items")
local now
check(ItemCache:Name(6303, function(name) now = name end) == "Raw Slitherskin Mackerel" and now, "cached: at once")
-- Names asked for with RequestLoadItemDataByID arrive as ITEM_DATA_LOAD_RESULT (a fresh client start).
local got3
ItemCache:Name(6291, function(name) got3 = name end)
cached[6291] = "Raw Brilliant Smallfish"
batches = {}
H.Event("ITEM_DATA_LOAD_RESULT", 6291, true)
H.RunTimers()
check(got3 == "Raw Brilliant Smallfish" and #batches == 1 and batches[1][1] == 6291, "ITEM_DATA_LOAD_RESULT: callback and ITEMS_LOADED")
C_Item.GetItemNameByID = realName

-- Keys ---------------------------------------------------------------------------------------------------
local Keys = XpieUI:Lib("Keys", 1)
check(Keys.NormalizeKey("<shift-f>") == "SHIFT-F", "NormalizeKey <shift-f>")
check(Keys.NormalizeKey("Shift - Button4") == "SHIFT-BUTTON4", "NormalizeKey spaces")
check(Keys.NormalizeKey("space") == "SPACE", "NormalizeKey space")
check(Keys.NormalizeKey("shift") == nil and Keys.NormalizeKey("") == nil and Keys.NormalizeKey("a+b") == nil
	and Keys.NormalizeKey("F-SHIFT") == nil, "NormalizeKey rejects")
local runs = {}
check(XpieUI:RunOutOfCombat(function() runs[#runs + 1] = "now" end), "out of combat: runs now")
H.combat = true
XpieUI:RunOutOfCombat(function() runs[#runs + 1] = "a1" end, "a")
XpieUI:RunOutOfCombat(function() runs[#runs + 1] = "b" end)
XpieUI:RunOutOfCombat(function() runs[#runs + 1] = "a2" end, "a")
check(#runs == 1, "in combat: queued")
local owner = {}
Keys:SetOverrides(owner, { { key = "SPACE", click = "MyButton" }, { key = "F", command = "INTERACTTARGET" } })
check(H.bindings.SPACE == nil, "bindings wait for combat to end")
H.combat = false
H.Event("PLAYER_REGEN_ENABLED")
check(table.concat(runs, ",") == "now,a2,b", "after combat: in order, a tagged call replaced by its newest")
check(H.bindings.SPACE == "CLICK MyButton" and H.bindings.F == "INTERACTTARGET", "override bindings applied")
Keys:SetOverrides(owner, nil)
check(next(H.bindings) == nil, "empty list clears")

-- Style --------------------------------------------------------------------------------------------------
ns = H.Load({ TEST })
T = ns["XpieUI-Test"].T
local Style = XpieUI:Lib("Style", 1)
check(XpieUI_Font_header and XpieUI_Font_header.copied == GameFontNormalLarge, "header copies GameFontNormalLarge")
check(XpieUI_Font_body.copied == GameFontHighlight and XpieUI_Font_small.copied == GameFontHighlightSmall
	and XpieUI_Font_number.copied == NumberFontNormal, "body, small, number copy Blizzard's objects")
local p, s, f = XpieUI_Font_number:GetFont()
check(p == "Fonts\\ARIALN.TTF" and s == 14 and f == "OUTLINE", "default: identical to the Blizzard font")
local fs = CreateFrame("Frame"):CreateFontString()
Style:ApplyFont(fs, "header")
check(fs.fontObject == XpieUI_Font_header, "ApplyFont sets the font object")
local logOffset = 2
local custom = Style:CreateFont("XpieTest_LogFont", "body", function() return logOffset end)
check(select(2, custom:GetFont()) == 14, "addon font: family body 12 + its own offset 2")
T.seen.styleChanged = 0
local core2 = XpieUI:GetAddon("core")
H.settings.XPIEUI_CORE_FONT_SIZE.set(3)
check(XpieUI_CoreDB.font.sizeOffset == 3, "size offset saved")
check(select(2, XpieUI_Font_header:GetFont()) == 19 and select(2, XpieUI_Font_small:GetFont()) == 13, "offset applies to every role")
check(select(2, custom:GetFont()) == 17, "addon font follows the family size live")
check(T.seen.styleChanged == 1, "core.STYLE_CHANGED fired")
H.settings.XPIEUI_CORE_FONT_FACE.set("morpheus")
check(XpieUI_Font_body:GetFont() == "Fonts\\MORPHEUS.TTF" and custom:GetFont() == "Fonts\\MORPHEUS.TTF", "face applies to all")
core2:SetFont(nil, 99)
check(XpieUI_CoreDB.font.sizeOffset == 4, "offset clamped")
-- After a reload the saved setting applies
ns = H.Load({ TEST })
check(XpieUI_Font_body:GetFont() == "Fonts\\MORPHEUS.TTF" and select(2, XpieUI_Font_body:GetFont()) == 16, "saved font applies at load")
-- Non-Latin client: only Game default, and a saved face falls back to the game's font
H.locale = "koKR"
ns = H.Load({ TEST })
check(#H.settingsOptions.XPIEUI_CORE_FONT_FACE == 1, "koKR: only Game default offered")
check(XpieUI_Font_body:GetFont() == "Fonts\\FRIZQT__.TTF", "koKR: saved Latin face ignored, game font kept")
H.locale = "enUS"
local Style2 = XpieUI:Lib("Style", 2)
check(Style2 ~= nil, "Style v2")
check(Style2:GetBaseSize("body") == 12 and Style2:GetBaseSize("header") == 16 and Style2:GetBaseSize("nope") == 12,
	"base sizes of the Blizzard fonts the roles copy (unknown role: body)")
local sized = Style2:CreateFont("XpieTest_SizedFont", "header", function() return 18 - Style2:GetBaseSize("header") end)
check(select(2, sized:GetFont()) == 18 + XpieUI_CoreDB.font.sizeOffset, "a size setting through GetBaseSize: its size, plus the family offset")
check(Style.colors.header == NORMAL_FONT_COLOR and Style.colors.value == HIGHLIGHT_FONT_COLOR, "Blizzard colors")
XpieUI_CoreDB.font = { face = "default", sizeOffset = 0 }

-- StatsList ----------------------------------------------------------------------------------------------
local StatsList = XpieUI:Lib("StatsList", 1)
check(StatsList.Label("Pole") == "Pole:", "Label: Blizzard's \"%s:\"")
local listHeader, listText = H.FakeFont("XpieTest_ListHeader", nil, 12), H.FakeFont("XpieTest_ListText", nil, 12)
local spacing, collapsedSections = 8, {}
local list = StatsList:Create(CreateFrame("Frame"), { fonts = { header = listHeader, text = listText },
	spacing = function() return spacing end, collapsed = function() return collapsedSections end })
local metrics = list:GetMetrics()
check(metrics.header == 26 and metrics.row == 20, "line heights: font + spacing (headers + 6, at least 16)")
local sections = {
	{ id = "a", title = "Alpha", rows = {
		{ left = "plain" },
		{ left = StatsList.Label("Pole"), right = "Rod", extra = "+5", stat = true },
		{ cells = { { left = "Time:", right = "1:00" }, { left = "Casts:", right = "3" } } },
	} },
	{ id = "b", title = "Beta", rows = { { left = "2 x Fish", right = "1.5 lb" } } },
}
list:SetSections(sections)
check(#H.listRows == 6 and H.listRows[1].data.header and H.listRows[1].frame.Name.text == "Alpha", "headers and rows")
check(H.listRows[1].extent == 26 and H.listRows[2].extent == 20, "heights from GetMetrics")
check(not H.listRows[2].data.stripe and H.listRows[3].data.stripe and not H.listRows[4].data.stripe, "every other row striped")
local statRow = H.listRows[3].frame
check(statRow.Right.justify == "LEFT" and statRow.Extra.shown and statRow.Extra.points.RIGHT[1] == statRow
	and statRow.Right.points.RIGHT[1] == statRow.Extra, "stat row: value after its label, extra whole at the right edge")
check(H.listRows[4].frame.Left.text == "Time: 1:00" and H.listRows[4].frame.Left2.text == "Casts: 3", "two columns")
check(H.listRows[6].frame.Right.justify == "RIGHT" and H.listRows[6].frame.Right.text == "1.5 lb", "plain row: value at the right")
for _, row in ipairs(H.listRows) do
	check(row.data.header and row.frame.Name or row.frame.Left and not rawget(row.frame.Left, "isTexture"), "header and row frames never mix")
end
H.listRows[1].frame.scripts.OnClick(H.listRows[1].frame)
check(collapsedSections.a == true and #H.listRows == 3 and H.listRows[1].data.collapsed, "a header click collapses its section")
H.listRows[1].frame.scripts.OnClick(H.listRows[1].frame)
check(collapsedSections.a == nil and #H.listRows == 6, "and opens it again")
spacing = 0
list:Redraw()
check(H.listRows[2].extent == 12, "Redraw: new spacing")
local toggledID
local list2 = StatsList:Create(CreateFrame("Frame"), { fonts = { header = listHeader, text = listText },
	onToggle = function(id) toggledID = id end })
list2:SetSections(sections)
H.listRows[1].frame.scripts.OnClick(H.listRows[1].frame)
check(toggledID == "a" and list2:Collapsed().a == true, "onToggle tells the owner; no collapsed table given: the list keeps one")

-- Window -------------------------------------------------------------------------------------------------
local Window = XpieUI:Lib("Window", 1)
local saved = {}
local win = Window:Create("XpieTest_Window", { title = "Test", width = 330, height = 440, minWidth = 260, minHeight = 200,
	maxWidth = 600, maxHeight = 900, point = { "RIGHT", "RIGHT", -60, 80 }, saved = function() return saved end })
check(_G.XpieTest_Window == win and win.template == "ButtonFrameTemplate" and not win:IsShown(), "named, Blizzard frame, starts hidden")
local size, place
win.SetSize = function(_, w, h) size = { w, h } end
win.SetPoint = function(_, ...) place = { ... } end
win:RestorePlace()
check(size[1] == 330 and size[2] == 440 and place[1] == "RIGHT" and place[3] == "RIGHT" and place[4] == -60, "default size and place")
saved.width, saved.height, saved.point, saved.relativePoint, saved.x, saved.y = 9999, 10, "TOPLEFT", "TOPLEFT", 5, -5
win:RestorePlace()
check(size[1] == 600 and size[2] == 200 and place[1] == "TOPLEFT" and place[4] == 5, "saved place; size kept within bounds")
win.resizeButton.resizeStoppedCallback()
check(saved.width == 300 and saved.height == 400 and saved.point == "CENTER", "resizing saves size and place")
local moving
win.StartMoving = function() moving = true end
local gripShown
win.resizeButton.SetShown = function(_, v) gripShown = v end
saved.locked = true
win:ApplyLock()
win.scripts.OnDragStart(win)
check(gripShown == false and not moving, "locked: no grip, no dragging")
saved.locked = nil
win:ApplyLock()
win.scripts.OnDragStart(win)
check(gripShown == true and moving, "unlocked: grip and dragging")
saved.locked = true
win:ResetPlace()
check(saved.point == nil and saved.width == nil and saved.locked == true and size[1] == 330, "reset forgets place and size, keeps the lock")

-- Window v2 ---------------------------------------------------------------------------------------------
local Window2 = XpieUI:Lib("Window", 2)
check(Window2 ~= nil, "Window v2")
local fixedSaved = {}
local fixed = Window2:Create("XpieTest_Fixed", { width = 942, height = 658, strata = "HIGH", toplevel = true,
	resizable = false, escapeCloses = true, saved = function() return fixedSaved end })
check(fixed.resizeButton == nil and rawget(fixed, "strata") == "HIGH", "fixed size: no grip; strata from opts")
local escapes = false
for _, frameName in ipairs(UISpecialFrames) do escapes = escapes or frameName == "XpieTest_Fixed" end
check(escapes, "escapeCloses: in UISpecialFrames")
fixed:ApplyLock() -- no grip: nothing to hide
fixed.scripts.OnDragStop(fixed)
check(fixedSaved.point == "CENTER", "dragging saves its place")

-- CollectionGrid: list column ----------------------------------------------------------------------------
local CollectionGrid = XpieUI:Lib("CollectionGrid", 1)
local selectedGroup, searched = "all", nil
local filterBuilt
local groupList = CollectionGrid:CreateList(CreateFrame("Frame"), {
	selected = function() return selectedGroup end,
	onSelect = function(id) selectedGroup = id end,
	onSearch = function(text) searched = text end,
	filterMenu = function(_, root) filterBuilt = root end,
})
check(groupList.frame.template == "InsetFrameTemplate" and groupList.searchBox and groupList.filter, "list: inset, search box, filter")
groupList.filter.menu(groupList.filter, "root")
check(filterBuilt == "root", "the filter's menu is the caller's")
groupList.searchBox.GetText = function() return "trout" end
groupList.searchBox.hooks.OnTextChanged(groupList.searchBox)
check(searched == "trout", "search text reaches the caller")
groupList:SetGroups({ { id = "all", name = "All", caught = 1, total = 3 }, { id = 7, name = "Loch", caught = 0, total = 2 },
	{ id = 8, name = "Lake", caught = 1, total = 1 } })
check(#H.listRows == 3 and H.listRows[1].extent == 24, "one 24 px row per group")
check(H.listRows[1].frame.Count.text == "1/3" and H.listRows[2].frame.Name.text == "Loch", "name and count")
check(not H.listRows[1].data.stripe and H.listRows[2].data.stripe and not H.listRows[3].data.stripe, "every other row striped")
check(H.listRows[1].frame.Name.fontObject == "GameFontNormal" and H.listRows[2].frame.Name.fontObject == "GameFontHighlight",
	"the selected row's name is gold")
H.listRows[2].frame.scripts.OnClick(H.listRows[2].frame)
check(selectedGroup == 7, "a click selects")
local plainList = CollectionGrid:CreateList(CreateFrame("Frame"), { selected = function() end, onSelect = function() end })
check(plainList.searchBox == nil and plainList.filter == nil, "no search or filter unless asked for")

-- TreeList -----------------------------------------------------------------------------------------------
do
	local TreeList = XpieUI:Lib("TreeList", 2)
	local clicked, toggled, entered = {}, {}, {}
	local tree = TreeList:Create(CreateFrame("Frame"), {
		search = true, title = "Zones", titleRight = "1 / 3 visited",
		onClick = function(node) clicked[#clicked + 1] = node.id end,
		onToggle = function(node, collapsed) toggled[#toggled + 1] = node.id .. "=" .. tostring(collapsed) end,
		onEnter = function(_, node) entered[#entered + 1] = node.id end,
	})
	check(tree.frame.template == "InsetFrameTemplate" and tree.searchBox and tree.title.text == "Zones"
		and tree.titleRight.text == "1 / 3 visited", "tree: inset, search box, title line")
	local nodes = {
		{ id = "ek", text = "Eastern Kingdoms", right = "1 / 2", children = {
			{ id = 37, text = "Elwynn Forest", right = "1 / 2", color = "gold", icon = "here", children = {
				{ id = "a18", text = "Crystal Lake", icon = "check" },
				{ id = "x2", text = "not found yet", color = "grey", search = false },
			} },
			{ id = 48, text = "Loch Modan", color = "grey", collapsed = true, icon = "lock", tooltip = "Visit it.", children = {
				{ id = "a146", text = "Loch Modan Lake" },
			} },
		} },
		{ id = "kal", text = "Kalimdor", right = "0 / 1", collapsed = true, children = {
			{ id = 1, text = "Durotar", children = {} },
		} },
	}
	H.atlasInfo["auctionhouse-nav-button"] = { width = 272, height = 64, rawSize = { x = 272, y = 64 }, file = 3046538,
		leftTexCoord = 651 / 1024, rightTexCoord = 923 / 1024, topTexCoord = 147 / 1024, bottomTexCoord = 211 / 1024 }
	H.atlasInfo["auctionhouse-ui-row-highlight"] = { width = 116, height = 18, rawSize = { x = 116, y = 18 }, file = 3046538,
		leftTexCoord = 561 / 1024, rightTexCoord = 677 / 1024, topTexCoord = 259 / 1024, bottomTexCoord = 277 / 1024 }
	tree:SetNodes(nodes)
	local function Rows()
		local out = {}
		for _, row in ipairs(H.listRows) do out[#out + 1] = row.data.node.text end
		return table.concat(out, ",")
	end
	local function Row(id)
		for _, row in ipairs(H.listRows) do if row.data.id == id then return row.frame, row end end
	end
	check(Rows() == "Eastern Kingdoms,Elwynn Forest,Crystal Lake,not found yet,Loch Modan,Kalimdor",
		"closed rows hide what's under them: " .. Rows())
	local ek, ekRow = Row("ek")
	local elwynn, lake, missing, loch = Row(37), Row("a18"), Row("x2"), Row(48)
	check(ekRow.extent == 21 and H.listRows[3].extent == 21, "every row 21 tall, as the Auction House's")
	-- The Auction House's three levels.
	check(ek.NormalTexture.atlas == "auctionhouse-nav-button" and ek.SelectedTexture.atlas == "auctionhouse-nav-button-select"
		and ek.HighlightTexture.atlas == "auctionhouse-nav-button-highlight" and ek.normalFont == "GameFontNormalSmall"
		and ek.Lines.shown == false and ek.Text.text == "Eastern Kingdoms", "level 1: the category button, gold")
	-- Three pieces: the bar's ends from the art at their own size, only the middle stretched (the game's numbers for
	-- auctionhouse-nav-button, 12.1.7). An atlas the game gives no info for stretches whole.
	local nav = ek.NormalTexture
	local function Near(a, b) return math.abs(a - b) < 1e-9 end
	check(nav.Left.file == 3046538 and Near(nav.Left.texCoord[1], 651 / 1024) and Near(nav.Left.texCoord[2], 667 / 1024)
		and Near(nav.Middle.texCoord[1], 667 / 1024) and Near(nav.Middle.texCoord[2], 907 / 1024)
		and Near(nav.Right.texCoord[1], 907 / 1024) and Near(nav.Right.texCoord[2], 923 / 1024)
		and Near(nav.Left.texCoord[3], 147 / 1024) and Near(nav.Left.texCoord[4], 189 / 1024) and nav.Left.width == 8
		and nav.Left.height == 21 and nav.Right.width == 8,
		"level 1 bar: 16 art pixels at each end, shown 8 wide (the art is twice its size); the middle stretches")
	check(nav.Left.shown and nav.Middle.shown and nav.Right.shown, "all three pieces show")
	-- Even gaps: the row under a bar draws that bar's shadow (art rows 42 to 64) over its own top, 11 tall; the first
	-- row has none; the last row's bar keeps its own shadow (32 tall).
	local shadow = elwynn.Shadow
	check(shadow.atlas == "auctionhouse-nav-button" and shadow.shown and Near(shadow.Left.texCoord[3], 189 / 1024)
		and Near(shadow.Left.texCoord[4], 211 / 1024) and shadow.Left.height == 11 and shadow.Left.width == 8,
		"the row under a level 1 bar draws its shadow")
	-- Level 3's soft highlight: the whole art (it fades over its full width), its coordinates set every time, so a row
	-- that showed a bar before doesn't keep the bar's.
	local glow = lake.HighlightTexture
	check(Near(glow.Middle.texCoord[1], 561 / 1024) and Near(glow.Middle.texCoord[2], 677 / 1024) and glow.blend == "ADD"
		and glow.Left.shown == false and glow.Right.shown == false, "level 3 highlight: all of its art, added")
	check(ek.Shadow.shown == false and Row("x2").Shadow.shown == false, "no shadow on the first row or under a level 3 row")
	check(Row("kal").NormalTexture.Left.height == 32 and Near(Row("kal").NormalTexture.Left.texCoord[4], 211 / 1024)
		and Row("kal").Shadow.atlas == "auctionhouse-nav-button-secondary",
		"the last row: its bar whole, under the shadow of the level 2 bar above")
	local plain = elwynn.NormalTexture
	check(plain.Middle.atlas == "auctionhouse-nav-button-secondary" and plain.Left.shown == false and plain.Right.shown == false
		and plain.Middle.shown, "no atlas info: the whole bar stretches in the middle piece")
	check(ek.HighlightTexture.Left.shown == false and ek.HighlightTexture.Middle.shown == false, "a hidden piece hides all three")
	check(elwynn.NormalTexture.atlas == "auctionhouse-nav-button-secondary"
		and elwynn.SelectedTexture.atlas == "auctionhouse-nav-button-secondary-select" and elwynn.normalFont == "GameFontNormalSmall"
		and loch.normalFont == "GameFontDisableSmall", "level 2: the secondary button; a node's color picks its font")
	check(lake.NormalTexture.shown == false and lake.Lines.shown == true and lake.SelectedTexture.atlas == "auctionhouse-ui-row-select"
		and lake.HighlightTexture.blend == "ADD" and lake.normalFont == "GameFontHighlightSmall", "level 3: the tree line and row art, white")
	check(ek.highlightFont == "GameFontHighlightSmall" and missing.normalFont == "GameFontDisableSmall", "white on hover; grey rows")
	check(ek.Right.text == "1 / 2" and elwynn.Icon.atlas == "here" and elwynn.Icon.shown and loch.Icon.atlas == "lock"
		and lake.Icon.atlas == "check" and ek.Icon.shown == false, "counts and icons on the right")
	-- Hover and tooltip.
	loch.scripts.OnEnter(loch)
	check(loch.HighlightTexture.shown and entered[1] == 48 and H.tooltip[2] == "Visit it.", "hover: its highlight, the caller, the tooltip")
	loch.scripts.OnLeave(loch)
	check(loch.HighlightTexture.shown == false, "and off again")
	-- Opening a row: its rows show, and the caller hears it (to remember it).
	loch.scripts.OnClick(loch)
	check(Rows():find("Loch Modan,Loch Modan Lake,Kalimdor", 1, true) and toggled[1] == "48=false" and clicked[1] == 48,
		"a click opens it and tells the caller")
	check(nodes[1].children[2].collapsed == false, "the node keeps its open state")
	-- Selection: the row and the rows above it.
	tree:SetSelected("a18")
	check(Row("a18").SelectedTexture.shown and Row(37).SelectedTexture.shown and Row("ek").SelectedTexture.shown
		and Row(48).SelectedTexture.shown == false and Row("kal").SelectedTexture.shown == false,
		"the selected row and its parents show the select art, as the Auction House does")
	Row("a18").scripts.OnClick(Row("a18"))
	check(clicked[2] == "a18", "a leaf click")
	tree:SetHighlighted("a18")
	check(Row("a18").HighlightTexture.shown and not Row(37).HighlightTexture.shown, "SetHighlighted lights one row")
	tree:SetHighlighted(nil)
	tree:ScrollToID(37)
	check(tree.scrollBox.scrolledTo and tree.scrollBox.scrolledTo.id == 37, "ScrollToID scrolls to that row")
	-- Search: matches and what's above them; everything open while searching; unsearchable rows hide.
	tree.searchBox.GetText = function() return "LAKE" end
	tree.searchBox.hooks.OnTextChanged(tree.searchBox)
	check(Rows() == "Eastern Kingdoms,Elwynn Forest,Crystal Lake,Loch Modan,Loch Modan Lake",
		"search: matches and their parents: " .. Rows())
	tree.searchBox.GetText = function() return "durotar" end
	tree.searchBox.hooks.OnTextChanged(tree.searchBox)
	check(Rows() == "Kalimdor,Durotar", "search opens a closed row: " .. Rows())
	Row("kal").scripts.OnClick(Row("kal"))
	check(nodes[2].collapsed == true and Rows() == "Kalimdor,Durotar", "clicks don't close rows while searching")
	tree.searchBox.GetText = function() return "" end
	tree.searchBox.hooks.OnTextChanged(tree.searchBox)
	check(Rows():find(",Kalimdor$") and not Rows():find("Durotar", 1, true), "clearing the search: rows as they were")
end

-- MapView -------------------------------------------------------------------------------------------------
do
	local MapView = XpieUI:Lib("MapView", 1)
	local function Near(a, b) return math.abs(a - b) < 0.001 end
	local levels = MapView.ZoomLevels(0.62)
	check(#levels == 4 and levels[1] == 0.62 and Near(levels[2], 0.775) and Near(levels[3], 0.969) and levels[4] == 1,
		"zoom: from fit up by 1.25x to the art's own size (0.62, 0.78, 0.97, 1)")
	check(#MapView.ZoomLevels(1.2) == 1 and MapView.ZoomLevels(1.2)[1] == 1.2, "a map that fits at full size: one level")
	levels = MapView.ZoomLevels(0.79)
	check(levels[#levels] == 1 and levels[#levels - 1] < 0.99, "the last step before 1 is never a hair below it")
	local entered, clicked = {}, {}
	local map = MapView:Create(CreateFrame("Frame"), {
		onPinEnter = function(_, data) entered[#entered + 1] = data.id end,
		onPinClick = function(_, data) clicked[#clicked + 1] = data.id end,
	})
	local canvas = H.mapCanvas
	check(canvas == map.frame and canvas.ScrollContainer.template == "MapCanvasFrameScrollContainerTemplate"
		and canvas.ScrollContainer.CreateZoomLevels ~= nil, "the game's canvas on our frame, with our zoom levels")
	check(H.loadedOnDemand[1] == "Blizzard_MapCanvas" and H.loadedOnDemand[2] == "Blizzard_SharedMapDataProviders",
		"the map code loads on demand")
	check(map.players.sizes.party == 0 and map.players.sizes.raid == 0, "the player's arrow only, no group members")
	map:SetPlayerShown(false)
	check(map.players.sizes.player == 0, "the arrow can hide")
	map:SetPlayerShown(true)
	check(map.players.sizes.player == 27, "and show at the game's size")
	map:SetMapID(37)
	map:SetPins({ { id = "a18", x = 0.54, y = 0.48, ring = "ring", icon = "check" }, { id = "n3", x = 0.83, y = 0.62 },
		{ id = "none" } })
	check(#canvas.pins == 2 and canvas.mapID == 37, "a pin per placed area; none without a position")
	local pin = map:GetPin("a18")
	check(pin.x == 0.54 and pin.y == 0.48 and pin.data.ring == "ring", "a pin at its place on the map")
	pin:OnMouseEnter()
	pin:OnClick("LeftButton")
	check(entered[1] == "a18" and clicked[1] == "a18", "pin hover and click reach the caller")
	map:SetPulse("a18")
	check(map.pulse == "a18", "a pulsing pin")
	map:SetPins({ { id = "a18", x = 0.5, y = 0.5 } })
	check(#canvas.pins == 1 and map:GetPin("n3") == nil, "new pins replace the old")
	map:SetDimmed(true, "Visit Elwynn Forest to unlock its fishing areas")
	check(map.dim.shown and map.dimText.text == "Visit Elwynn Forest to unlock its fishing areas", "a dimmed map with its line")
	map:SetDimmed(false)
	check(not map.dim.shown, "and clear again")
	check(map.coords == nil, "no coordinates panel when the game has no such template")
	H.templateInfo.WorldMapCoordsPanelTemplate = { type = "Frame" }
	local withCoords = MapView:Create(CreateFrame("Frame"))
	check(withCoords.coords and withCoords.coords.template == "WorldMapCoordsPanelTemplate"
		and withCoords.coords:GetParent() == withCoords.frame
		and withCoords.coords.level > withCoords.frame:GetFrameLevel() + 2000
		and withCoords.coords.level < withCoords.dim.level, "the world map's coordinates panel, on the canvas, under the dimming")
	H.templateInfo.WorldMapCoordsPanelTemplate = nil
end

-- CollectionGrid: grid -----------------------------------------------------------------------------------
local entered, clicked
local grid = CollectionGrid:CreateGrid(CreateFrame("Frame"), { columns = 3, cellWidth = 206, cellHeight = 50,
	onEnter = function(_, data) entered = data end, onClick = function(_, data) clicked = data end })
check(H.gridStride == 3 and H.gridCellSize[1] == 206 and H.gridCellSize[2] == 50 and H.gridSpacing[1] == 4, "grid: columns, slot size, spacing")
check(grid.nameWidth == 206 - 6 - 40 - 8 - 2, "names have a fixed width")
grid:SetItems({
	{ id = 1, icon = 111, name = "Trout", sub = "Best 2 lb", collected = true, selected = true },
	{ id = 2, icon = 222, name = "Eel" },
	{ id = 3, icon = 333, name = "Pike", revealed = true },
})
local got, hidden, shown = H.gridCells[1].frame, H.gridCells[2].frame, H.gridCells[3].frame
check(got.Name.text == "Trout" and got.Name.fontObject == "GameFontNormalSmall2" and got.Sub.text == "Best 2 lb" and got.Sub.shown,
	"collected: gold name, second line")
check(hidden.Name.text == "" and hidden.Sub.shown == false and hidden.Name.fontObject == "GameFontDisableSmall2", "uncollected: no name")
check(got.Border.anchor[2] == got.Icon and got.Border.anchor[5] == -40 / 42,
	"the collected border sits 1 (at 42) below the icon's center, so its window frames the icon")
check(hidden.Border.anchor[2] == hidden.Icon and hidden.Border.anchor[5] == 0, "the uncollected border is centered")
check(got.Selected.layer == "ARTWORK" and got.Selected.sublevel > got.Icon.sublevel and got.Border.layer == "OVERLAY",
	"the selected glow sits over the icon, under the border, which frames it")
check(shown.Name.text == "Pike" and shown.Name.fontObject == "GameFontDisableSmall2", "revealed: its name, grayed")
hidden.scripts.OnEnter(hidden)
hidden.scripts.OnClick(hidden)
check(entered.id == 2 and clicked.id == 2 and hidden.data.id == 2, "hover and click give the slot's item")

-- RankBar -----------------------------------------------------------------------------------------------
local RankBar = XpieUI:Lib("RankBar", 1)
H.skills = H.skills or {}
H.skills[2592] = { professionName = "Classic Fishing", skillLevel = 88, maxSkillLevel = 300 }
local plainBar = RankBar:Create(CreateFrame("Frame"))
check(rawget(plainBar, "template") == nil and plainBar.Bar, "without Blizzard's profession code: a plain bar")
check(plainBar:ShowSkillLine(2592) and plainBar.Text.text == "Classic Fishing 88/300", "plain bar: name and skill")
check(plainBar:ShowSkillLine(9999) == false and plainBar:ShowSkillLine(nil) == false, "no data: hidden")
H.skills[2593] = { professionName = "Outland Fishing", skillLevel = 0, maxSkillLevel = 0, skillModifier = 0 }
check(plainBar:ShowSkillLine(2593) == false and not plainBar:IsShown(), "an unlearned line (0/0): no bar")
H.skills[2593] = nil

-- ProfessionTab -----------------------------------------------------------------------------------------
local ProfessionTab = XpieUI:Lib("ProfessionTab", 1)
local opensTo, pages = "native", 0
local tab = ProfessionTab:New({ profession = 356, name = "Collection", opensTo = function() return opensTo end,
	createPage = function(pf)
		pages = pages + 1
		local p = CreateFrame("Frame", "XpieTest_TabPage", pf)
		local bar = RankBar:Create(p)
		p.bar = bar
		return p
	end })
check(tab.frame == nil and pages == 0, "waits for the window's code")
check(tab:Open() and H.openedTradeSkill == 356, "Open opens the window")
check(pages == 1 and ProfessionsFrame.tabs[1] == "Collection" and tab.tabID == 2, "attached on the window's ADDON_LOADED")
check(ProfessionsFrame:GetTab() == 2 and tab:IsShown(), "and on our tab")
check(ProfessionsFrame.width == 942, "same width as the native page: no resize")
local nativeBar = XpieTest_TabPage.bar
check(nativeBar.template == "ProfessionsRankBarTemplate" and nativeBar.ownerManagesEvents and nativeBar.level > XpieTest_TabPage.level,
	"with the window's code: Blizzard's bar, ours to fill, lifted above the page")
nativeBar:ShowSkillLine(2592)
check(H.rankBarInfo.skillLevel == 88, "Blizzard's bar gets the line's info")
H.professionID = 185 -- Cooking
ProfessionsFrame:UpdateTabs()
check(ProfessionsFrame.tabShown[2] == false and ProfessionsFrame:GetTab() == 1, "another profession: no tab, back to Blizzard's")
H.professionID = nil
ProfessionsFrame:UpdateTabs()
check(ProfessionsFrame.tabShown[2] == true, "ours again: the tab is back")
tab:Close()
check(not ProfessionsFrame:IsShown(), "Close")
ProfessionsFrame.tab = 2 -- the window remembers our tab
check(tab:OpenNative() and ProfessionsFrame:GetTab() == 1, "OpenNative: Blizzard's page, even when it remembers ours")
tab:Close()
opensTo = "ours"
H.professionUnknown = true
C_TradeSkillUI.OpenTradeSkill(356) -- opened any other way
H.RunTimers()
check(ProfessionsFrame:GetTab() == 1, "waits while the window doesn't know its profession yet")
H.professionUnknown = nil
ProfessionsFrame:UpdateTabs()
check(ProfessionsFrame:GetTab() == 2, "then opens to ours")
tab:Close()
-- Opened to another profession, the window never asks for our tab: nothing is left over for later.
H.professionID = 185
C_TradeSkillUI.OpenTradeSkill(185)
H.RunTimers()
tab:Close()
H.professionID, opensTo = nil, "native"
C_TradeSkillUI.OpenTradeSkill(356)
H.RunTimers()
check(ProfessionsFrame:GetTab() == 1, "another profession first: no leftover switch to ours")
tab:Close()
opensTo = "ours"
ProfessionsFrame.tab = 1
ProfessionsFrame.changingTabs = true
C_TradeSkillUI.OpenTradeSkill(356)
check(ProfessionsFrame:GetTab() == 1, "switch dropped mid tab change")
ProfessionsFrame.changingTabs = nil
H.RunTimers()
check(ProfessionsFrame:GetTab() == 2, "a dropped switch is tried again next frame")
tab:Close()
ProfessionsFrame.tab = 1
ProfessionsFrame.changingTabs = true
C_TradeSkillUI.OpenTradeSkill(356)
tab:Close()
ProfessionsFrame.changingTabs = nil
ProfessionsFrame.shown = true
ProfessionsFrame:UpdateTabs()
H.RunTimers()
check(ProfessionsFrame:GetTab() == 1 and not tab.pending, "closing forgets a switch still being retried")
ProfessionsFrame.shown = false
H.noFishing = true
check(tab:Open() == false and not tab.pending, "Open: false when the window won't open")
H.noFishing = nil
local early = ProfessionTab:New({ profession = 356, name = "Second", opensTo = function() return "native" end,
	createPage = function(pf) return CreateFrame("Frame", nil, pf) end })
check(early.frame == ProfessionsFrame and early.tabID == 3, "a tab made after the window's code loads attaches at once")

-- Two tabs of ours on one profession (Fishing For Fun's Collection and Atlas): the window opens to the one the
-- setting names, whichever it remembers.
do
	local function OpenWith(first, second, remembered)
		opensTo = first
		early.opts.opensTo = function() return second end
		ProfessionsFrame.tab = remembered
		C_TradeSkillUI.OpenTradeSkill(356)
		H.RunTimers()
		local shown = ProfessionsFrame:GetTab()
		tab:Close()
		return shown
	end
	check(OpenWith("native", "ours", 2) == 3, "two tabs: opens to the second when it's the one, though the first was last")
	check(OpenWith("ours", "native", 3) == 2, "two tabs: opens to the first when it's the one, though the second was last")
	check(OpenWith("native", "native", 3) == 1, "two tabs: Blizzard's page when neither is, whichever was last")
	check(OpenWith("native", "native", 2) == 1, "two tabs: Blizzard's page when neither is (the first was last)")
	opensTo = "native"
	early.opts.opensTo = function() return "native" end
	check(tab:Open() and ProfessionsFrame:GetTab() == 2, "two tabs: the first's Open")
	check(early:Open() and ProfessionsFrame:GetTab() == 3 and early:IsShown() and not tab:IsShown(),
		"two tabs: the second's Open, from the first")
	tab:Close()
end

-- GuideCard ---------------------------------------------------------------------------------------------
local GuideCard = XpieUI:Lib("GuideCard", 1)
local guide = GuideCard:Create("XpieTest_Guide", 320)
check(guide.template == "ButtonFrameTemplate" and not guide:IsShown(), "guide card: a ButtonFrameTemplate window, hidden until placed")
local inEsc = false
for _, n in ipairs(UISpecialFrames) do inEsc = inEsc or n == "XpieTest_Guide" end
check(inEsc, "guide card: Escape closes it")
guide:SetPage({
	title = "Fish", icon = 123, background = "questbg-fishing", status = "Not caught yet.",
	sections = {
		{ lines = { "Caught 3 times." } },
		{ heading = "Personal best", lines = { "2 lb", { text = "By Xpie", muted = true } } },
	},
})
local r = guide.rows
check(#r == 6 and r[1].text == "Fish" and r[2].text == "Not caught yet." and r[3].text == "Caught 3 times."
	and r[4].text == "Personal best" and r[5].text == "2 lb" and r[6].text == "By Xpie", "guide card: heading, status, then sections in order")
check(r[1].fontObject == "QuestTitleFont" and r[4].fontObject == "QuestTitleFont" and r[3].fontObject == "QuestFont"
	and r[6].fontObject == "QuestFontNormalSmall", "guide card: the quest frame's fonts")
check(r[1].color[1] == 0 and r[3].color[1] == 0.18 and r[3].color[4] == 1 and r[6].color[4] < 1 and r[2].color[4] < 1,
	"guide card: parchment title and text colors; status and muted lines lighter")
check(guide.background == "questbg-fishing", "guide card: the page's parchment")
guide:Place(CreateFrame("Frame"))
check(guide:IsShown(), "guide card: Place shows it")
guide:SetPage({ title = "Recipe", sections = { { lines = { "Cooking" } } } })
check(#guide.rows == 2 and guide.pool[3].shown == false and guide.pool[6].shown == false and guide.background == "questbg-parchment",
	"guide card: a shorter page hides the extra lines; default parchment")

-- Settings v2: key binding rows and key buttons ----------------------------------------------------------
do
	local S2 = XpieUI:Lib("Settings", 2)
	check(S2 ~= nil, "Settings v2")
	local layout = { initializers = {} }
	function layout:AddInitializer(init) self.initializers[#self.initializers + 1] = init end
	H.bindingActions = { "XPIETEST_TOGGLE" }
	check(S2:Keybinding(layout, "XPIETEST_TOGGLE") and layout.initializers[1].binding == "XPIETEST_TOGGLE",
		"Keybinding: Blizzard's binding row for a Bindings.xml action")
	check(S2:Keybinding(layout, "XPIETEST_UNKNOWN") == nil and #layout.initializers == 1, "Keybinding: an unknown action adds nothing")

	local key = "SPACE"
	S2:KeyButton(layout, "Test key", function() return key end, function(k) key = k end)
	local text = H.settingsButtonText["Test key"]
	check(type(text) == "function" and text() == "SPACE", "KeyButton shows the key")
	local button = { SetText = function(self, t) self.text = t end, GetFrameLevel = function() return 1 end }
	H.settingsButtons["Test key"](button, "LeftButton")
	check(button.text == "Press a key", "KeyButton: a click waits for a key")
	S2.CaptureInput("LSHIFT")
	check(key == "SPACE" and button.text == "Press a key", "a modifier on its own: still waiting")
	H.modifiers = "SHIFT-"
	S2.CaptureInput("F")
	H.modifiers = ""
	check(key == "SHIFT-F" and button.text == "SHIFT-F", "Shift+F becomes SHIFT-F and the button shows it")
	H.settingsButtons["Test key"](button, "LeftButton")
	S2.CaptureInput("Button4")
	check(key == "BUTTON4", "a side mouse button binds")
	H.settingsButtons["Test key"](button, "LeftButton")
	S2.CaptureInput("ESCAPE")
	check(key == "BUTTON4" and button.text == "BUTTON4", "Escape cancels")
	H.settingsButtons["Test key"](button, "LeftButton")
	S2.CaptureInput("RightButton")
	check(key == nil and button.text == "Not Bound", "right-click clears it")
	H.combat = true
	button.text = nil
	H.settingsButtons["Test key"](button, "LeftButton")
	check(button.text == nil, "no key capture in combat")
	H.combat = false
	H.bindingActions = {}
end

-- Notify --------------------------------------------------------------------------------------------------
do
	local Notify = XpieUI:Lib("Notify", 1)
	H.chat, H.alerts, H.systemLines = {}, {}, {}
	Notify.Alert("Fishing mode on.")
	check(H.alerts[1] == "Fishing mode on." and #H.chat == 0, "Notify.Alert: the middle of the screen, not chat")
	Notify.System("You stopped fishing.")
	check(H.chat[1] == "You stopped fishing." and H.systemLines[1].r == 1 and H.systemLines[1].b == 0,
		"Notify.System: a chat line in the system color, no prefix")

	Notify = XpieUI:Lib("Notify", 2)
	H.toasts = {}
	Notify.ItemToast(6303, "New personal best: 1.94 lb")
	check(#H.toasts == 1 and H.toasts[1].template == "LootWonAlertFrameTemplate" and H.toasts[1].item:find("Hitem:6303", 1, true)
		and H.toasts[1].label == "New personal best: 1.94 lb", "Notify.ItemToast: the game's loot toast, our label")
	Notify.ItemToast("|cffffffff|Hitem:6303::|h[Raw Slitherskin Mackerel]|h|r", "Epic specimen")
	check(#H.toasts == 2 and H.toasts[2].item:find("Hitem:6303", 1, true), "a link works too")
	local alertFrame = AlertFrame
	AlertFrame = nil
	Notify.ItemToast(6303, "No toasts here")
	check(#H.toasts == 2 and H.alerts[#H.alerts] == "No toasts here", "without the alert system: a notice instead")
	AlertFrame = alertFrame

	Notify = XpieUI:Lib("Notify", 4)
	H.toasts, H.sounds = {}, {}
	local loads = 0
	AchievementFrame_LoadUI = function() loads = loads + 1; AchievementFrame = {} end
	Notify.AchievementToast({ title = "Rank reached", name = "Seasoned Angler", icon = 136245,
		sound = SOUNDKIT.UI_PROFESSIONS_NEW_RECIPE_LEARNED_TOAST })
	local t = H.toasts[1]
	check(t and t.template == "AchievementAlertFrameTemplate" and t.title == "Rank reached" and t.name == "Seasoned Angler"
		and t.icon == 136245 and t.id == nil, "Notify.AchievementToast: the game's achievement popup, our lines, no achievement")
	check(H.sounds[1] == SOUNDKIT.UI_PROFESSIONS_NEW_RECIPE_LEARNED_TOAST, "with the sound asked for")
	check(loads == 1, "the achievement window loaded first, as the game does (the shield's OnLoad lives there)")
	Notify.AchievementToast({ title = "Rank reached", name = "Angler" })
	check(loads == 1, "only once")
	AchievementFrame_LoadUI, AchievementFrame = nil, nil
	AlertFrame = nil
	Notify.AchievementToast({ title = "Rank reached", name = "Deckhand" })
	check(#H.toasts == 2 and H.alerts[#H.alerts] == "Rank reached: Deckhand", "without the alert system: a notice")
	AlertFrame = alertFrame
end

-- Toast positions (Notify v4) ------------------------------------------------------------------------------
do
	local Notify = XpieUI:Lib("Notify", 4)
	SettingsPanel = SettingsPanel or CreateFrame("Frame")
	XpieUI_CoreDB = XpieUI_CoreDB or {}
	XpieUI_CoreDB.toasts = nil
	H.toasts = {}
	Notify.ItemToast(6303, "New personal best: 1.00 lb")
	Notify.AchievementToast({ title = "Rank reached", name = "Angler" })
	check(H.toasts[1].holder == AlertFrame and H.toasts[2].holder == AlertFrame, "unmoved: in the game's own toast stack")

	-- Unlocked: a draggable sample of each kind; letting go saves its spot.
	Notify.SetToastsUnlocked(true, { item = { item = 6303, label = "Added to your journal" },
		achievement = { title = "Rank reached", name = "Greenhorn" } })
	check(Notify.AreToastsUnlocked(), "unlocked")
	local movers = {}
	for _, frame in ipairs(H.frames) do
		if rawget(frame, "kind") then movers[frame.kind] = frame end
	end
	check(movers.item and movers.item.shown and movers.achievement and movers.achievement.shown, "both samples shown to drag")
	local mover = movers.achievement
	mover.GetCenter = function() return 812, 600 end
	mover.GetBottom = function() return 550 end
	UIParent.GetWidth = function() return 1600 end
	mover.scripts.OnDragStop(mover)
	check(XpieUI_CoreDB.toasts.achievement and XpieUI_CoreDB.toasts.achievement.x == 12 and XpieUI_CoreDB.toasts.achievement.y == 550,
		"dropped: its spot saved (from the bottom middle of the screen)")
	check(rawget(mover, "Name") and mover.Name.text == "Greenhorn" and rawget(movers.item, "Label").text == "Added to your journal",
		"the pictures show the addon's sample words")
	Notify.SetToastsUnlocked(false)
	check(not Notify.AreToastsUnlocked() and not mover.shown and not movers.item.shown, "locking hides the samples")
	-- Closing Options locks them too.
	Notify.SetToastsUnlocked(true)
	SettingsPanel.hooks.OnHide(SettingsPanel)
	check(not Notify.AreToastsUnlocked() and not mover.shown, "closing Options locks the toasts")

	-- Moved: that kind shows in a holder of its own; the other stays with the game's toasts.
	H.toasts = {}
	Notify.AchievementToast({ title = "Rank reached", name = "Seasoned Angler" })
	Notify.ItemToast(6303, "New personal best: 1.20 lb")
	local achievement, item = H.toasts[1], H.toasts[2]
	check(achievement.holder ~= AlertFrame and achievement.holder.OnLoad and item.holder == AlertFrame,
		"moved: its own holder; the other kind unchanged")
	Notify.ResetToastPositions()
	H.toasts = {}
	Notify.AchievementToast({ title = "Rank reached", name = "Angler" })
	check(XpieUI_CoreDB.toasts.achievement == nil and H.toasts[1].holder == AlertFrame, "reset: back in the game's stack")
	UIParent.GetWidth = nil
end

-- AchievementStyle --------------------------------------------------------------------------------------
do
	local AS = XpieUI:Lib("AchievementStyle", 3)
	local parent = CreateFrame("Frame")
	local panel = AS:CreatePanel(parent)
	check(panel.Content and panel.Border and panel.Background, "AchievementStyle: a panel with wood border and parchment")
	local header = AS:CreateHeader(panel.Content, "Titles")
	header.Right:SetText("3 / 6 earned")
	check(header.Title.text == "Titles" and header.Right.text == "3 / 6 earned", "a header band with its title and a count")
	local bar = AS:CreateBar(panel.Content, 40)
	bar:SetProgress(3450, 16000)
	bar.Label:SetText("Trophy Angler II")
	check(bar.value == 3450 and bar.max == 16000 and bar.Label.text == "Trophy Angler II", "the summary bar, any height")
	local row = AS:CreateRow(panel.Content)
	check(row.earned and row.shieldAtlas == "ui-achievement-shield-nopoints", "a row starts earned, with the no-points shield")
	row:SetEarned(false)
	check(not row.earned and row.shieldAtlas == "ui-achievement-shield-nopoints-desaturated", "not earned: the desaturated look")
	row:SetProgress(7, 10)
	check(row.Progress.shown and row.Progress.value == 7 and row.Progress.Text.text == "7 / 10", "its small progress bar")
	row:SetProgress(nil)
	check(not row.Progress.shown, "hidden when not wanted")
	row:SetShieldAtlas("ui-achievement-shield-1", 63, 56)
	row:SetEarned(true)
	check(row.shieldAtlas == "ui-achievement-shield-1", "another shield keeps its atlas")
	local sw, sh
	row.Shield.SetSize = function(_, w, h) sw, sh = w, h end
	row:SetShieldAtlas("ui-achievement-shield-1", 63, 56)
	check(sw == 63 and sh == 56 and row.rowHeight == 84, "the window's row: 84 tall, the shield at its own size")
	local entered, left
	row.onEnter, row.onLeave = function() entered = true end, function() left = true end
	row.scripts.OnEnter(row)
	check(row.Highlight.shown and entered, "hover: the window's border, and the addon's own call")
	row.scripts.OnLeave(row)
	check(not row.Highlight.shown and left, "leave: border off")
	-- A row's progress bar is framed like the window's (AchievementProgressBarTemplate): three border pieces.
	local framed = AS:CreateRow(panel.Content)
	check(rawget(framed.Progress, "BorderLeft") and rawget(framed.Progress, "BorderCenter")
		and rawget(framed.Progress, "BorderRight") and rawget(framed.Progress, "Track"),
		"row progress: the window's bordered bar")
	-- v3: the compact badge row (62 tall): name and description centered together on the row.
	local compact = AS:CreateRow(panel.Content, 62, "compact")
	compact.Name:SetText("Brownell's Blue Striped Racer")
	compact.Description:SetText("Northern Stranglethorn")
	compact.Name.GetStringHeight = function() return 24 end
	compact.Description.GetStringHeight = function() return 10 end
	local tops = {}
	compact.Name.SetPoint = function(_, point, x, y) tops[point] = y end
	compact:CenterText()
	check(compact.rowHeight == 62 and tops.TOPLEFT == -13 and tops.TOPRIGHT == -13,
		"compact: the name and zone (24 + 2 + 10) centered on 62")
end

-- StandingBar ---------------------------------------------------------------------------------------------
do
	local StandingBar = XpieUI:Lib("StandingBar", 1)
	local parent = CreateFrame("Frame")
	local bar = StandingBar:Create(parent)
	bar:SetProgress(7, 11, "blue")
	bar:SetText("Seasoned Angler 7 / 11")
	bar:SetTooltip(function(tooltip) tooltip:AddLine("Next rank: Seasoned Angler") end)
	check(bar.value == 7 and bar.max == 11 and bar.color == "blue" and bar.Text.text == "Seasoned Angler 7 / 11"
		and not bar.Text.shown, "StandingBar: progress and text, hidden until hovered")
	bar.scripts.OnEnter(bar)
	check(bar.Text.shown and H.tooltip[1] == "Next rank: Seasoned Angler", "hover: the text and the tooltip")
	bar.scripts.OnLeave(bar)
	check(not bar.Text.shown, "leaving hides the text again")
	bar:SetProgress(20, 11)
	check(bar.color == "green", "default fill: green")
end

-- Map ---------------------------------------------------------------------------------------------------
local Map = XpieUI:Lib("Map", 1)
check(Map.GetZoneMapID(469) == 27, "a sub-zone map climbs to its zone (New Tinkertown -> Dun Morogh)")
check(Map.GetZoneMapID(27) == 27 and Map.GetZoneMapID(13) == 13, "a zone or a continent stays itself")
check(Map.GetZoneMapID(99999) == 99999, "a map the game can't read stays itself")
check(Map.GetMapName(27) == "Dun Morogh" and Map.GetMapName(99999) == nil and Map.GetMapName(nil) == nil, "map names")
check(Map.GetZoneExpansion(37) == 0 and Map.GetZoneExpansion(469) == 0, "Elwynn and New Tinkertown (via Dun Morogh): Classic")
check(Map.GetZoneExpansion(13) == nil and Map.GetZoneExpansion(nil) == nil, "a continent or no map: no expansion")
_G.EXPANSION_NAME1 = "The Burning Crusade"
check(Map.ExpansionName(1) == "The Burning Crusade" and Map.ExpansionName(42) == "Expansion 42", "expansion names: the game's, or a fallback")
_G.EXPANSION_NAME1 = nil
check(Map.GetContinentMapID(469) == 13 and Map.GetContinentMapID(37) == 13, "continent: New Tinkertown and Elwynn are on Eastern Kingdoms")
check(Map.GetContinentMapID(207) == 948 and Map.GetContinentMapID(1) == 12, "continent: Deepholm on The Maelstrom, Durotar on Kalimdor")
check(Map.GetContinentMapID(13) == 13 and Map.GetContinentMapID(947) == nil and Map.GetContinentMapID(99999) == nil
	and Map.GetContinentMapID(nil) == nil, "continent: a continent is its own; the world, unknown maps and nil have none")
check(XpieUI:Lib("Map", 2) == Map, "Map 2")

-- Professions -------------------------------------------------------------------------------------------
local Professions = XpieUI:Lib("Professions", 1)
check(Professions.FISHING == 356 and Professions.COOKING == 185, "profession IDs")
check(Professions.SkillLine(356, 0) == 2592 and Professions.SkillLine(356, 11) == 2911, "Classic and Midnight Fishing")
check(Professions.SkillLine(185, 0) == 2548 and Professions.SkillLine(171, 10) == 2871, "Classic Cooking, Khaz Algar Alchemy")
check(Professions.SkillLine(356, 99) == nil and Professions.SkillLine(1, 0) == nil and Professions.SkillLine(356, nil) == nil,
	"no line: nil")
local fishingLines = Professions.SkillLines(356)
local lineCount = 0
for expansion, line in pairs(fishingLines) do
	lineCount = lineCount + 1
	check(Professions.SkillLine(356, expansion) == line, "SkillLines matches SkillLine")
end
check(lineCount == 12, "12 Fishing lines, Classic to Midnight: " .. lineCount)
fishingLines[0] = 1
check(Professions.SkillLine(356, 0) == 2592, "SkillLines is a copy: changing it changes nothing shared")
check(Professions.ZoneSkillLine(356, 469) == 2592 and Professions.ZoneSkillLine(356, 13) == nil, "the line for a map's zone")
local profession, expansion = Professions.LineInfo(2876)
check(profession == 356 and expansion == 10, "Khaz Algar Fishing: Fishing, expansion 10")
check(Professions.LineInfo(356) == nil and Professions.LineInfo(981) == nil, "the base line or another child: not an expansion line")
local professionCount = 0
for _, id in ipairs({ 164, 165, 171, 182, 185, 186, 197, 202, 333, 356, 393, 755, 773 }) do
	if next(Professions.SkillLines(id)) then professionCount = professionCount + 1 end
end
check(professionCount == 13, "all 13 professions have their lines")

-- Harness fakes ------------------------------------------------------------------------------------------
-- A hidden frame runs its HookScript OnHide too; ProfessionsFrame:SetTab does nothing mid tab change.
local hooked = CreateFrame("Frame")
local hid
hooked:HookScript("OnHide", function() hid = true end)
hooked:Hide()
check(hid, "Hide runs a hooked OnHide")
local pf = H.MakeProfessionsFrame()
pf:SetTab(1)
pf.changingTabs = true
pf:SetTab(3)
check(pf:GetTab() == 1, "SetTab returns early while changingTabs is set, like Blizzard's")
pf.changingTabs = nil
pf:SetTab(3)
check(pf:GetTab() == 3, "and works again after")
_G.ProfessionsFrame = nil

-- Locale -------------------------------------------------------------------------------------------------
local L = XpieUI:Lib("Locale", 1):New()
check(L["Hello there"] == "Hello there", "missing key falls back to English")
L["Hi"] = "Salut"
check(L["Hi"] == "Salut", "translation wins")

-- core-path.lua ------------------------------------------------------------------------------------------
local resolve = dofile(here .. "/../tools/core-path.lua")
local okPath, err = pcall(resolve, here .. "/fixtures")
check(not okPath and tostring(err):find("XpieUI-Core not found next to this repo", 1, true), "core-path: clear message when missing")

io.write(("ALL %d CHECKS PASS\n"):format(H.passed))
