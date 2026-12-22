# Changelog

Breaking changes for addons bump `XpieUI.API` and get an entry here (see `docs/XpieUI-Core-Design.md` §10).

## Unreleased: API 1

- `AchievementStyle` v2 (Jeremy, in game): rows show the achievement window's hover border (its 8-piece reputation-bar highlight) and call the addon's `row.onEnter` / `row.onLeave`, so an addon no longer sets the row's OnEnter/OnLeave. The shield fills the row's height (6 clear above and below), keeping the shape `SetShieldAtlas` gives it; the date sits over its foot, as in the window. Harness: `UnitName`, `H.settingsChoices[variable]()` (a dropdown's choices as they are now).

- `Notify` v4: the player can move where XpieUI toasts show, item toasts and achievement popups each on their own. Until moved, a kind stays in the game's own toast stack. Moved, it shows in a holder of its own at the saved spot, made with the game's `AlertContainerMixin`, so toasts still stack and animate like the game's, and the game's own toasts stay put. `Notify.SetToastsUnlocked(on, samples)` shows a draggable sample of each kind (the real template); letting go saves its spot (family-wide, `XpieUI_CoreDB.toasts`); locking hides the samples. `Notify.ResetToastPositions()` puts both back in the game's stack. Harness: toast holders (`AlertContainerMixin`, `Mixin`), `H.toasts[i].holder`.
- UI: `AchievementStyle` v1, pieces drawn like the game's achievement window for an addon's own milestones page: a panel (the window's wood frame around the summary parchment), a header band, the summary progress bar at any height, and an achievement row with its earned and not-earned looks, an icon frame and a shield. Built from the same texture files and atlases, never the window's templates, so nothing needs Blizzard_AchievementUI loaded. Harness: frames' `SetShown` (OnShow / OnHide only on a change).
- Fix: `Notify.AchievementToast` loads the achievement window (Blizzard_AchievementUI) before its first popup, as the game does, so it no longer warns "Unknown function AchievementShield_OnLoad".
- `Notify` v3: `Notify.AchievementToast({ title, name, icon, sound })` shows the game's achievement popup (banner, icon frame, glow and shine), bigger than the loot toast, for a milestone: our two lines and icon, no points shield, and clicking opens no achievement. The game has no SOUNDKIT for its achievement sound, so the caller picks one. UI: `StandingBar` v1, a progress bar drawn like the game's reputation and experience bar (frame, background, reputation fills), any width, its text shown on hover plus an optional tooltip. Harness: the achievement popup's parts, `PlaySound` (`H.sounds`), `SOUNDKIT`, `GameTooltip:AddDoubleLine`.

- `Notify` v2: `Notify.ItemToast(item, label)` shows the game's own loot toast (the "You received" popup at the bottom of the screen: icon, name, quality border, glow, sound) with `label` in its place, through a toast queue of our own on the game's `AlertFrame`. For something worth celebrating. Without the alert system it falls back to `Notify.Alert`. Harness: `AlertFrame`, `LootWonAlertFrame_SetUp` and `H.toasts`.

- No XpieUI in the game itself (design doc §1): outside the AddOns list and Options > AddOns, nothing on screen names XpieUI or an addon. `Addon` v3: `addon:Print` and `XpieUI.Say` have no name prefix and print in the game's system-message colour, so word those lines like a native message. "Needs a newer XpieUI: Core", "library too old" and "saved data from a newer version" are now only debug lines, through the new `XpieUI.Warn(tag, ...)`. `XpieUI.IsDebug` moved to `Init.lua`. `/xui list` shows addon titles without "XpieUI: ". `XpieUI.Say` now goes through `Notify.System`.

- `Settings` v2: `S:Keybinding(layout, action)` puts Blizzard's own key binding row for a Bindings.xml action on an addon's page (saved when the settings panel closes, like any binding); `S:KeyButton(layout, name, getKey, setKey, tooltip)` is a settings button for a key the addon binds itself: click, then press a key or side mouse button (Shift/Ctrl/Alt held count), right-click clears, Escape cancels; not in combat.
- `Notify` v1, for the "no XpieUI in game" rule: `Notify.Alert(text)` (yellow, middle of the screen, UIErrorsFrame) and `Notify.System(text)` (a chat line in the system color), with no prefix.
- Harness: binding rows (`H.bindingActions`), key chords (`H.modifiers`), settings button text (`H.settingsButtonText`), `H.alerts`, and system chat lines in `H.chat` and `H.systemLines`.

- `Addon` v2: `XpieUI:NewAddon` takes `libs = { Name = minVersion, ... }`. If any is missing or too old, the addon stays off with the same single chat line as a too-low `needs` ("<title> needs a newer XpieUI: Core."), instead of a Lua error. With `/xui debug` on, it also says which lib.

- UI: `GuideCard` v1, a field-guide page in a window of its own beside another (Fishing For Fun's journal cards): Blizzard's quest parchment (`questbg-fishing`, `questbg-cooking`, ...; default `questbg-parchment`), the quest frame's fonts (`QuestTitleFont`, `QuestFont`, `QuestFontNormalSmall`) and `GetMaterialTextColors("Parchment")` ink. A page is data: title, icon, status, and sections with optional headings and muted lines; it scrolls with the mouse wheel. Harness: the quest fonts, `GetMaterialTextColors`, and font strings record `SetTextColor`.

- Data (step 3, from Fishing For Fun): `Data/Zones.lua` (zone → expansion, 206 zones) and `Data/SkillLines.lua` (every profession's skill line per expansion: 13 professions, 156 lines), built by the new `tools/build-data.lua` (tables from `tools/fetch-data.ps1`). Read through the new `Map` v1 (`GetZoneMapID`, `GetMapName`, `GetZoneExpansion`, `ExpansionName`) and `Professions` v1 (`SkillLine`, `SkillLines`, `ZoneSkillLine`, `LineInfo`) libs; the tables aren't handed out, so no addon can change them for the others.

- UI (step 2b, from Fishing For Fun's journal): `CollectionGrid` v1 (the Toy Box-style slot grid and the striped list column with search and filter), `RankBar` v1 (Blizzard's profession skill bar for any skill line, lifted out of BACKGROUND, with a plain fallback), `ProfessionTab` v1 (a tab of our own on the profession window for one profession, with an "opens to" choice), `Window` v2 (optional strata, toplevel, fixed size, Esc to close). Harness: more child fields start out nil on fake frames.

- UI (step 2a, from Fishing For Fun's fishing log): `StatsList` v1, a scrolling list of collapsible Reputation-style sections with stats-pane rows; `Window` v1, a ButtonFrameTemplate window that remembers its place and size, with Blizzard's corner grip and a lock.

- First version. Libraries: `Addon`, `Slash`, `DB`, `Settings`, `Locale`, `Format`, `ItemCache`, `Keys` and `Style`, all v1.
- The XpieUI settings page has Debug, Font and Text size.
- `/xui` opens the XpieUI page, `/xui list` lists the family addons, and `/xui debug` turns the family debug switch on or off.
- `Style` v2: `Style:GetBaseSize(role)`, for addons whose own font setting is a size rather than an offset.
- `ItemCache` also hears `ITEM_DATA_LOAD_RESULT`, which is how names asked for with `RequestLoadItemDataByID` arrive on a fresh client start.
- Harness: a hidden frame runs its hooked `OnHide`; the fake `ProfessionsFrame:SetTab` returns early while `changingTabs` is set, like Blizzard's.
