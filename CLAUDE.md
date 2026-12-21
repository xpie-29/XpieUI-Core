# XpieUI: Core

The director addon of the XpieUI family (WoW retail): shared libs, the XpieUI settings page, the shared look
and data, plus the family's dev tools. Jeremy's addons. Fishing For Fun (`..\XpieUI-FishingForFun`) is the
first consumer.

- **Start here:** `docs/XpieUI-Core-Design.md`, which covers the decisions, the API and the step plan.
  Locked decisions are in §2. Don't reopen them without asking Jeremy.
- **It should look like Blizzard made it:** no third-party libraries, no packaged fonts, Blizzard's own
  Settings API and art first.
- Globals: `XpieUI` and `XpieUI_CoreDB` only. Addons use Core through `XpieUI:NewAddon`, `XpieUI:Lib`,
  `XpieUI:GetAddon` and messages.
- Shared code is built here in the same PR cycle as the addon that needs it. It is never copied into an addon first.
- Breaking changes bump `XpieUI.API` (Init.lua) and get a `CHANGELOG.md` entry. Additions bump the lib's own
  version (`XpieUI:RegisterLib(name, version, lib)`).
- Verify retail API behavior in game or against Blizzard's UI source (Gethe/wow-ui-source, `live`). Don't guess.

## Layout

| Path | Ships | What |
|---|---|---|
| `XpieUI-Core/` | yes | The addon: `Init.lua`, `Libs/`, `Locales/`, `Core.lua` (TOC order matters) |
| `tools/test/harness.lua` | no | Fake WoW API every XpieUI repo tests on |
| `tools/core-path.{lua,ps1}` | no | How other repos find Core: `XPIEUI_CORE`, else `..\XpieUI-Core` |
| `tools/csv/csv.lua`, `tools/fetch-wago.ps1` | no | Client-table exports for data builds |
| `tools/link-addons.ps1` | no | Junctions `XpieUI-*` addon folders into the game's AddOns folder |
| `tests/` | no | Core's tests and fixture addons |

## Commands

- Tests: `luajit tests/test.lua` from the repo root. Every lib has tests, and a fix to a fake WoW API goes in the harness.
- In game: `.\tools\link-addons.ps1 -WowPath "D:\World of Warcraft"`, then restart the client once.
- This repo is often worked on from a git worktree (not next to the other repos). Set `XPIEUI_CORE` to the
  worktree when running another repo's tests against it.
