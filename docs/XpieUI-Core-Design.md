# XpieUI: Core (Retail) — Architecture & Claude Code Handoff

**Status:** v0.4, 2026-12-21. Step 1 is built on the Core side (§12 lists where the code differs from this plan). v0.3 merged the Core design with the Fishing For Fun handoff (`XPIEUI-CORE.md`) and settled all open decisions · **Owner:** Jeremy
**Core repo:** `C:\Users\xanec\Documents\Projects\XpieUI-Core` · **First consumer:** `XpieUI-FishingForFun` (branch `phase-2-classic-journal`)

> **What changed from v0.1:** Ace3 is dropped. Fishing For Fun already has a working addon object, message bus, saved-data helper and native Settings helpers. Core **promotes those** into family libraries instead of replacing them with Ace3. Settings use Blizzard's own Settings API only. The decisions from 2026-12-21 are locked in §2.

---

## 1. Purpose

XpieUI: Core is the director of the XpieUI family. It holds the **code, look and data that more than one XpieUI addon needs**: one copy, one place to fix it, and the same feel in every addon. On its own it only shows the family settings page.

Anything about fish, fishing sessions, records, lures, tackle, recipes or the collection's contents stays in Fishing For Fun.

**The design rule behind the whole family: it should look like Blizzard made it.** Every XpieUI addon should look and feel like something Blizzard added to the game themselves. In practice:

- **No outside libraries.** Core's own libs plus Blizzard's API are the whole toolset.
- **No packaged fonts.** Text uses the game's own font objects and font files only.
- **Native art first.** Use Blizzard's textures, atlases and templates (for example `ProfessionsRankBarTemplate`, dialog and window frames). Ship custom art only when the game has nothing that fits, and make it match Blizzard's style.
- **Native settings only.** Options > AddOns, using Blizzard's own controls.
- **Beside, not over.** XpieUI runs beside native systems and never overrides or competes with them.
- **No XpieUI in the game itself.** A player should feel the features were always in the game. The only places a player learns XpieUI is installed are the AddOns list and Options > AddOns. Everywhere else in game, no player-visible text names XpieUI or an addon, or gives addon-style instructions: no frame titles, tooltip lines or headers, chat prefixes or messages, "click to…" hints or other labels that give it away. Word every string the way Blizzard would word it for a native feature.

When choosing between "looks better" and "looks like Blizzard", choose Blizzard.

---

## 2. Locked decisions (Jeremy, 2026-12-21)

1. **Core is required.** Every family addon lists `## Dependencies: XpieUI-Core`, and CurseForge installs it automatically. Addons keep no fallback copies.
2. **There is one settings interface: Blizzard's.** Everything lives in Options > AddOns. Core owns the **XpieUI** page, each addon is a page under it, the addon's parts are pages under that, and headers sit within each page. There are no custom settings windows.
3. **Family-wide settings:** Debug and font to start. Core keeps a home for family settings that is easy to extend.
4. **Dev tooling lives in the Core repo** (`tools/`): the wago fetch, the CSV reader and the test harness.
5. **Parallel development.** When an addon needs something shared, it gets built in Core at the same time. It is never copied into the addon first.
6. **Names.**
   - Folders: `XpieUI-<Name>` (hyphens).
   - Titles: `XpieUI: <Name>`.
   - Core: folder `XpieUI-Core`, title **"XpieUI: Core"**.
   - Fishing For Fun: `XpieUI-FishingForFun` / "XpieUI: Fishing For Fun". Its data pack: `XpieUI-FishingForFun-Classic` / "XpieUI: Fishing For Fun - Classic".

---

## 3. The family layout

```
XpieUI-Core                              always loaded; libraries, family settings, shared look + data
 └── XpieUI-FishingForFun                Dependencies: XpieUI-Core
      └── XpieUI-FishingForFun-Classic   data pack; registers through XpieFFF.RegisterPack
```

If Core is missing or disabled, the client won't load family addons and shows "Dependency missing". That is the intended behavior and needs no custom code.

---

## 4. Core repo structure

This mirrors Fishing For Fun's layout, with the addon folder plus `tools/` at the repo root.

```
XpieUI-Core/                      (repo root)
├── XpieUI-Core/                  (the addon folder that ships)
│   ├── XpieUI-Core.toc
│   ├── Init.lua                  creates XpieUI, API version, library registry (XpieUI:Lib)
│   ├── Libs/                     family libraries, one file each (§6)
│   │   ├── Addon.lua             NewAddon: events, message bus, Print/Debug, IsSecret
│   │   ├── Slash.lua             /xui router
│   │   ├── DB.lua                defaults + schema migrations
│   │   ├── Settings.lua          native Settings helpers (Proxy, Header, slider, dropdown, checkbox, color)
│   │   ├── Locale.lua            L table with fallback
│   │   ├── Format.lua            durations, dates
│   │   ├── ItemCache.lua         item name cache + batched ITEM_INFO_RECEIVED callbacks
│   │   ├── Keys.lua              NormalizeKey + override bindings queued until combat ends
│   │   └── Style.lua             family font/colors, apply + live re-skin
│   ├── UI/                       shared widgets (step 2, §9)
│   ├── Data/                     shared data (step 3, §9)
│   ├── Media/                    Icons/ and Textures/, only when no Blizzard asset fits (no Fonts/ folder)
│   ├── Locales/
│   └── Core.lua                  Core's own addon object, family settings page, /xui root
├── tools/
│   ├── fetch-wago.ps1
│   ├── csv/                      CSV reader used by data build scripts
│   └── test/harness.lua          fake WoW API (frames, settings, professions window, bindings, timers)
├── tests/                        Core's own tests, run on the harness
├── CLAUDE.md
└── README.md
```

### 4.1 TOC

```
## Interface: <same value as Fishing For Fun's TOC>
## Title: XpieUI: Core
## Notes: Shared libraries, settings, look and data for the XpieUI addon family.
## Author: Xpie
## Version: @project-version@
## SavedVariables: XpieUI_CoreDB
## X-XpieUI-API: 1
```

The file order is `Init.lua`, then `Libs\*`, `Media`, `Data`, `UI`, and `Core.lua` last.

---

## 5. How Core and an addon find and talk to each other

This is adopted from the Fishing For Fun handoff, with the details filled in.

### 5.1 One global, one version

```lua
XpieUI = { API = 1, version = "x.y.z" }
```

`XpieUI.API` goes up only when something addons rely on changes in a breaking way. Additions don't bump it; they bump the library's own version (§5.3).

### 5.2 Registering an addon

The first line of code in each addon:

```lua
local FFF = XpieUI:NewAddon("fff", {
  title          = "XpieUI: Fishing For Fun",
  needs          = 1,                 -- minimum XpieUI.API
  libs           = { Map = 1, ... },  -- every lib the addon uses, with its minimum version
  savedVariables = "XpieFFF_DB",      -- addon owns its own saved data
  defaults       = DEFAULTS,          -- handed to Libs/DB.lua
  migrations     = MIGRATIONS,        -- ordered schema migrations
  slash          = "fff",             -- /xui fff
})
if not FFF then return end            -- core too old: one chat message already printed, addon stays off
```

What `NewAddon` does:

1. If `XpieUI.API < needs`, or any lib in `libs` is missing or older than its version (`Addon` v2), it prints once ("XpieUI: Fishing For Fun needs a newer XpieUI: Core") and returns `nil`. Each of the addon's files starts with `if not ns.FFF then return end`, before it looks up a lib, so the addon never runs half-started and no Lua error follows. (A core before `Addon` v2 ignores `libs`.)
2. It builds the addon object with the shared methods: `RegisterEvent`, `On`, `Fire`, `Print`, `Debug` and `IsSecret`. These are FFF's current `Core.lua` behavior, moved to Core.
3. At that addon's `ADDON_LOADED`, it applies defaults and runs migrations on its saved data.
4. It registers the `/xui <slash>` route and records the addon so `XpieUI:GetAddon("fff")` works.

### 5.3 Libraries by name and version

```lua
local Slash = XpieUI:Lib("Slash", 1)   -- returns the lib if its version >= 1, else nil plus a one-time warning
```

Each `Libs/*.lua` registers itself with `XpieUI:RegisterLib(name, version, table)`. The idea is the same as LibStub, but internal to the family. Adding functions bumps the lib's version, and removing or changing them bumps `XpieUI.API`.

### 5.4 Family-wide message bus

- `FFF:Fire("CATCH", catch)` delivers locally as `CATCH` and family-wide as `"fff.CATCH"`.
- Any addon can listen without knowing FFF's code: `Other:On("fff.CATCH", fn)`.
- Core's own messages use the `core.` prefix: `core.STYLE_CHANGED`, `core.DEBUG_CHANGED` and `core.ADDON_REGISTERED`.
- Addons never call each other's functions directly. They use messages or public APIs, so any addon can be removed without breaking another.

### 5.5 Public addon APIs

An addon may expose a public API through Core: `XpieUI:GetAddon("fff").api`. Fishing For Fun keeps its `XpieFFF` global for data packs (`XpieFFF.RegisterPack`). The rule for globals: **`XpieUI`, plus at most one public global per addon when data packs need it.**

### 5.6 Load order

```
XpieUI-Core ADDON_LOADED      XpieUI_CoreDB ready, libs registered, family settings applied
XpieUI-FishingForFun loads    NewAddon → its ADDON_LOADED → defaults + migrations
PLAYER_LOGIN                  Core registers the XpieUI category; addons attach their pages under it
```

> **Checked (2026-12-21, `Blizzard_Settings_Shared` at 12.1.7 build 71138):** Adding a subcategory only appends to its parent's list. The AddOns sidebar is rebuilt when a top-level category is registered, not when a page is added, so a page added after registration may not appear until something else rebuilds the list. Core therefore creates the XpieUI root lazily through `XpieUI.Settings:GetRoot()`, addons add their pages at their own `ADDON_LOADED` (`DB_READY`), and Core calls `Settings.RegisterAddOnCategory(root)` once at `PLAYER_LOGIN`, after every addon that loads at login. A load-on-demand addon can still attach a page later.

---

## 6. Family libraries (step 1)

| Lib | Source in FFF today | Notes |
|---|---|---|
| `Addon` | `Core.lua` (`RegisterEvent`, `On`, `Fire`, `Print`, `Debug`, `IsSecret`) | Adds the family-wide message prefix. `Print` (v2) has no name prefix and uses the system-message colour (§1). `Debug` reads the family debug switch **or** the addon's own (§7). |
| `Slash` | `Libs/XpieUI_Slash.lua` (copied into every addon) | Core owns `/xui`. `/xui` alone opens the XpieUI page, and `/xui fff` opens FFF's page. Delete all copies. |
| `DB` | `Database.lua` (`ApplyDefaults`, `Migrate`) | Takes defaults plus an ordered migration table, and stores a schema version per addon. |
| `Settings` | `Options.lua` (`Proxy`, `Header`, sliders, dropdowns, checkboxes, color picker wrapper) | Native vertical-layout pages only. Includes `RegisterAddonPage(addon)` and `RegisterSubpage(parent, name)`. |
| `Locale` | `Locales/Locales.lua` | Each addon gets its own `L` with English fallback. |
| `Format` | `Core.lua` `FormatDuration`, `Records.lua` dates | Durations, dates, number formatting. |
| `ItemCache` | `Collection.lua` `ItemName` + batched `ITEM_INFO_RECEIVED` | `ItemCache:Name(itemID, callback)`, with refresh notifications batched. |
| `Keys` | `OneKey.lua` (`NormalizeKey`, combat-queued override bindings) | Any addon that binds a key needs it. Includes a general `XpieUI:RunOutOfCombat(fn)`. |
| `Style` | new | See §7. |

---

## 7. Family settings and Style

### 7.1 Saved data

`XpieUI_CoreDB` holds the family settings, starting with `debug` and `font`. It is a flat table with defaults and migrations through Core's own `DB` lib, so adding a setting later means adding a default and a control.

```lua
XpieUI_CoreDB = {
  schema = 1,
  debug  = false,
  font   = { face = "default", sizeOffset = 0 },   -- "default" = the game's own font for each role
  -- later: accent color, scale, ...
}
```

### 7.2 Style API

```lua
local Style = XpieUI:Lib("Style", 1)
Style:GetFont(role, addon?)            -- path, size, flags   (roles: "body", "header", "small", "number")
Style:ApplyFont(fontString, role, addon?)   -- applies AND tracks for live update
```

- **Built on Blizzard's font objects.** At load, Core creates its own font objects, one per role. Each copies a Blizzard font object, so by default XpieUI text is identical to native text:

  | Role | Copies (starting point, Claude Code to confirm against the 12.1.7 UI) |
  |---|---|
  | `header` | `GameFontNormalLarge` |
  | `body` | `GameFontHighlight` |
  | `small` | `GameFontHighlightSmall` |
  | `number` | `NumberFontNormal` |

  Text is set with `SetFontObject(XpieUI_Font_<role>)`, not raw `SetFont` calls. Changing the family setting changes those few font objects, and every string that uses them updates automatically. This is how Blizzard's own UI works, and it replaces most of the weak-registry bookkeeping.
- **Blizzard's own colors too:** `NORMAL_FONT_COLOR` (gold) for headers and `HIGHLIGHT_FONT_COLOR` (white) for values. There are no custom color tokens unless Blizzard has no equivalent.
- **Family font setting (XpieUI page):**
  - *Face:* **Game default** (recommended), or one of the fonts the game itself ships. These are the client's own `Fonts\` files, such as `STANDARD_TEXT_FONT` (Friz Quadrata), Arial Narrow, Morpheus and Skurri, with Claude Code confirming the exact list. "Game default" follows the client's locale fonts, so Russian, Korean and Chinese clients get the right glyphs automatically. A packaged font would break that.
  - *Size:* an offset (−2 to +4) applied to every role, so all XpieUI text scales together and keeps Blizzard's proportions.
- **Per-addon override:** An addon's own font setting defaults to **"Use XpieUI font"**. FFF's existing Log font-size settings become offsets on top of the family value, so its options keep working.
- **Live update:** On a change, Core updates its font objects and fires `core.STYLE_CHANGED`. Addons only handle the message if they cache text sizes for layout, as the stats pane does for row heights.
- **No LibSharedMedia and no packaged fonts.** This is decided (§1).

### 7.3 Debug

The family debug switch is on the XpieUI page. `addon:Debug(...)` prints when the family switch **or** that addon's own debug setting is on.

Debug output is the one place chat may name an addon or XpieUI, because the player turns it on in Options > AddOns. Install problems (Core or a lib too old, saved data from a newer version) go only there, through `XpieUI.Warn(tag, ...)`, and never to normal chat (§1).

### 7.4 Telling the player

Through `Notify`, the way the game tells the player its own news (§1), picked by weight:

- `Notify.Alert`: a short notice in yellow in the middle of the screen ("Fishing mode on.").
- `Notify.System`: a chat line in the system color, for a summary to read later.
- `Notify.ItemToast`: the game's loot toast, for something worth celebrating (a new personal best).
- `Notify.AchievementToast`: the game's achievement popup, for a milestone (a rank or title reached). It uses the
  achievement art for our own milestones (Jeremy, 2026-12-21), with no points shield and nothing to click through to. Toasts are the game's alert system: an addon adds its own queue to `AlertFrame` with one of the game's templates, never changing the game's own queues.

---

## 8. Settings layout (native only)

This was checked by the FFF review against the 12.1.7 UI source. Pages nest to any depth, there are no tabs inside a page, and headers sit within a page.

```
Options > AddOns
  XpieUI                      Core: Debug, Font (face, size) — the family settings
    Fishing For Fun           fishing key, auto-lure, ...
      Fishing Log             headers: Window, Fonts, Spot title, Catches
      Fishing Journal         headers: Window, Collection
      Other
    (next XpieUI addon)
```

- FFF already builds its three inner pages as subcategories. The only change is that its top page becomes a subcategory of Core's XpieUI page, through `Settings:RegisterAddonPage(FFF)`.
- Core may also list installed family addons and their versions on the XpieUI page, under a "Family" header with plain text rows and no custom UI.

---

## 9. Moving Fishing For Fun over

There is one branch and PR per step in **each** repo. Note whether each step needs `/reload` or a restart; adding Core is a restart.

**Step 1: Foundation**
- Core ships the `Addon`, `Slash`, `DB`, `Settings`, `Locale`, `Format`, `ItemCache`, `Keys` and `Style` libs, plus the XpieUI page with Debug and Font. The test harness and tooling move into `tools/`.
- FFF adds the dependency, switches to `XpieUI:NewAddon`, deletes its copies and moves its settings under XpieUI.
- **Done when** FFF behaves exactly as before, its tests pass with the harness loading Core first, disabling Core gives "Dependency missing", and changing the XpieUI font re-skins the Fishing Log live.

**Step 2: UI pieces** (in `XpieUI-Core/UI/`)
- **2a built:** `UI/StatsList.lua` (rows 1) and `UI/Window.lua` (2). Font size and line spacing stay the addon's settings: StatsList takes its fonts (Style:CreateFont objects) and a spacing function and sizes its lines from them. 2b is the journal pieces (3, 4, 5).
- **2b built:** `UI/CollectionGrid.lua` (3), `UI/ProfessionTab.lua` (4, with every case from Fishing For Fun's tests) and `UI/RankBar.lua` (5); `Window` v2 for windows that don't resize. Step 2 is done.
1. **Stats-pane rows:** section headers, alternating stripes, left-justified "Label: value" and a right-pinned value
2. **Window chrome:** saved position, lock, resize grip, and font size and line spacing (using Style)
3. **Collection grid and striped list column**, in the Toy Box style
4. **Blizzard-tab host:** our own tab on a Blizzard window with an "Opens to" setting (`AddNamedTab`, the `UpdateTabs` hook, waiting for the profession). This took the most debugging, so move it carefully and keep its tests.
5. **Rank bar** (`ProfessionsRankBarTemplate`, lifted out of BACKGROUND)
6. **Guide card** (`UI/GuideCard.lua`, after the split): a field-guide page in its own window beside another, on Blizzard's quest parchment (`questbg-*` atlases) with the quest frame's fonts and "Parchment" ink colors. Pages are data: a title, icon, status and headed sections whose lines can be muted. First used for Fishing For Fun's journal cards.

**Step 3: Data** (in `XpieUI-Core/Data/`)
- **Built:** `Data/Zones.lua` and `Data/SkillLines.lua` from `tools/build-data.lua`, read through `Libs/Map.lua` and `Libs/Professions.lua`. Read-only by design: the libs return values and copies, never the tables, so there's nothing to write to (no proxy tables, which would break `pairs` in the game's Lua 5.1). Tier 4 is Classic for all 13 professions (checked against 12.1.7).
- `ZONE_EXPANSION` (206 zones) and expansion names
- `FISHING_SKILL_LINES` generalized to `PROFESSION_SKILL_LINES[professionID][expansion]`, with Cooking's lines coming from the recipe build
- `GetZoneMapID` and `GetMapName` in a `Map` lib
- Shared data tables are read-only, with an error on write in test and dev builds.

**Stays in FFF:** fish, weights, records, sessions, lures, tackle, recipes, status, the log's content and the `XpieFFF` pack API.

---

## 10. Conventions (for `CLAUDE.md`)

- Globals are limited to `XpieUI`, `XpieUI_CoreDB` and at most one public global per addon for data packs.
- Addons use Core only through `XpieUI:NewAddon`, `XpieUI:Lib`, `XpieUI:GetAddon` and messages. They never reach into Core's internal tables.
- New shared code is built in Core in the same PR cycle as the addon that needs it (decision 5).
- Settings use Blizzard's Settings API only, with no custom settings windows.
- Make it look like Blizzard made it (§1): no third-party libraries, no packaged fonts, text through `XpieUI_Font_*` font objects, and Blizzard textures, atlases and templates first.
- No XpieUI in the game itself (§1): outside the AddOns list and Options > AddOns, no player-visible string names XpieUI or an addon or gives addon-style instructions (titles, tooltip lines, chat prefixes, "click to…" hints).
- Find Core by sibling path (§11): never copy Core files into another repo.
- Combat safety: binding and protected-frame changes go through `XpieUI:RunOutOfCombat`.
- Respect secret values: use `IsSecret` before comparing or formatting combat-sensitive values.
- Every lib has tests on the harness. A fix to a fake WoW API helper goes in Core's harness so every addon benefits.
- Breaking changes bump `XpieUI.API` and get a `CHANGELOG.md` entry.

---

## 11. Tooling: Core is found by sibling path (decided 2026-12-21)

All XpieUI repos sit side by side in `C:\Users\xanec\Documents\Projects\`. Every addon repo finds Core at `..\XpieUI-Core`. There is no git submodule and no copied files, so FFF and Core always work against each other's latest local state (decision 5).

**How it resolves (one helper, used by every script):**

1. If the `XPIEUI_CORE` environment variable is set, use it.
2. Otherwise, use `<repo root>\..\XpieUI-Core`.
3. If neither exists, stop with a clear message: "XpieUI-Core not found next to this repo. Clone it to `..\XpieUI-Core` or set XPIEUI_CORE."

**What uses it:**

- **Tests:** Each addon's test runner loads `..\XpieUI-Core\tools\test\harness.lua`. It then loads Core's addon files in TOC order and only then the addon's own files, the same order as the game.
- **Data builds:** `fetch-wago.ps1` and the CSV reader run from `..\XpieUI-Core\tools\`, with output written into the calling repo.
- **In-game dev testing:** Symlink (directory junction) `World of Warcraft\_retail_\Interface\AddOns\XpieUI-Core` to `..\XpieUI-Core\XpieUI-Core`, the same way FFF is linked today. Then `/reload` picks up Core edits directly. Claude Code should check how FFF is currently linked and match it.
- **CI (later, if any):** Check out both repos side by side so the same relative path works.

**Step 1 task for Claude Code:** Add `tools/core-path.ps1` (plus a Lua equivalent if the test runner needs one) to Core. Update FFF's test runner and build scripts to use it, and delete FFF's copies of the harness, wago fetch and CSV reader.

No decisions are open right now.

---

## 12. Step 1 as built (Core side, 2026-12-21)

Everything in §4–§8 is built and tested (`luajit tests/test.lua`). Where the code differs from or adds to the plan:

- **`NewAddon` needs `folder`.** Pass `folder = ADDON_NAME` (from `local ADDON_NAME = ...`) so Core can match the addon's own `ADDON_LOADED`. It also takes `charVariables`, `charDefaults`, `charSchema` and `charMigrations` for per-character data (FFF's `XpieFFF_CharDB`), plus an explicit `schema` (the default is the highest migration number).
- **Slash handler:** define `addon:OnSlash(msg)`. Without it, `/xui <slash>` opens the addon's settings page. Core's own words are `/xui` (opens the XpieUI page), `/xui list` and `/xui debug`. They only match exactly, so they never hide an addon name.
- **The schema version lives in each table as `schemaVersion`**, as FFF stores it today, so FFF's saved data carries over unchanged. `XpieUI_CoreDB` uses it too (not `schema` as §7.1 shows).
- **Messages:** an addon's local messages keep their names (`DB_READY`, `ADDON_LOADED` for other addons). `ItemCache` sends `core.ITEMS_LOADED` (a batched list of item IDs, 0.2 s) in place of FFF's per-item `ITEM_INFO_RECEIVED`. `Settings` variables are named `XPIEUI_<ID>_<NAME>` (FFF's were `XPIEFFF_<NAME>`).
- **Addon font sizes:** `Style:CreateFont(name, role, getOffset)` makes an addon's own font object that follows the family face and size plus the addon's offset. FFF's three log fonts become three of these. Call `Style:Refresh()` after the addon's own size setting changes.
- **Fonts on non-Latin clients:** the Font dropdown offers only *Game default* there, and a saved Latin face is ignored, so the right glyphs always show. Still to confirm in game: the exact `Fonts\` file list (Friz Quadrata, Arial Narrow, Morpheus, Skurri).
- **Settings search:** Blizzard's search reads only two levels of pages. Controls on FFF's third-level pages (XpieUI > Fishing For Fun > Fishing Log) won't show up in Settings search.
- **Keys:** `Keys:SetOverrides(owner, list)` replaces an owner's override bindings out of combat. `XpieUI:RunOutOfCombat(fn, tag)` takes an optional tag, and a newer call with the same tag replaces a queued one.
- **The family "Family" list on the XpieUI page (§8) is not built.** Blizzard has no plain-text row initializer, and `/xui list` covers it for now.
- **Tools:** `tools/link-addons.ps1` now links any `XpieUI-*` folder that has a matching TOC, and it takes `-Repo`, so every repo can use Core's copy. `fetch-wago.ps1` takes `-Repo` and `-Tables`. `tools/csv/csv.lua` is the shared reader (`CSV.Read(path, keep)`).
- **Harness:** `H.Load({ { dir = ... }, ... })` loads Core and then each addon by its TOC, sending `ADDON_LOADED` per addon, then `PLAYER_LOGIN` and `PLAYER_ENTERING_WORLD`. `H.Event` reaches every frame registered for the event. FFF-only helpers (`H.Cast`, `H.Reel`, the cast button, the log-shown flag) move into FFF's test file, and `H.frameHooks[frameName]` covers the log flag.

- **Found while moving FFF over:** `ItemCache` listens for `ITEM_DATA_LOAD_RESULT` too (FFF saw names asked for at login arrive only as that event on a fresh client). `Style:GetBaseSize(role)` (Style v2) lets FFF keep its log size sliders as sizes: offset = setting − base size. The harness got FFF's two later fixes (hooked `OnHide`, `SetTab` mid tab change).

**Next (FFF side of step 1):** add `## Dependencies: XpieUI-Core`, switch `Core.lua` to `XpieUI:NewAddon`, move `Database.lua`'s defaults and migrations into the `NewAddon` options, build `Options.lua` on `Settings`, delete `Libs/XpieUI_Slash.lua` and the moved tools, and point the test runner at Core's harness.
