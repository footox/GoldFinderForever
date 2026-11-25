# Split GoldFinder.lua (4.8k lines) into feature modules
Branch: refactor/settings-module (from develop). Delivery: ask-on-risk. Test runner: `lua.exe tests/*_test.lua` (Lua 5.1) + `luac -p`.

## Specs
S1. User: "Sí, arrancá con settings" - move settings out of GoldFinder.lua first; then guide, tracker and CreateUI, one slice each.
S2. No behavior change: same DB keys, same rows, same slash commands (/gff ajustes, /gff ruta, /gff tope).
S3. Each slice: own commit, tests green, checked in game after a FULL client restart (new .toc files).

## Tasks
- T1 (S1,S2) settings -> features/settings/page.lua (Ajustes tab) + options.lua (native Options page). inline. done, in-game check pending.
- T2 (S1,S2) guide window -> features/guide/window.lua (GuideRow, SearchName, RefreshGuide, OpenGuide). inline. done, in-game check pending.
- T3 (S1,S2) tracker -> features/tracker/steps.lua (TrackerRow, SessionLine, UpdateTracker). inline. done, in-game check pending.
- T4 (S1,S2) CreateUI + ShowTSMExport -> features/window/main.lua (GF.InitMainWindow). inline. done, in-game check pending. nameMissing/missingNow stay in main behind ResetMissing/MissingState.

## Log
L1 (2026-11-24): "Sí, arrancá con settings" (after proposing the split of GoldFinder.lua, point 1 of the design review).
L2: T1 moved 239 + 280 lines; 4 tests that grepped GoldFinder.lua for option rows now read the new files; 49/49 suites pass, luac -p ok, globals of the new files checked with luac -l.
L3: T2 moved 490 lines; guide_search_test reads features/guide/window.lua; 49/49 suites, luac -p ok, window globals checked.
L4: T3 moved 346 lines; no test needed changes; 49/49 suites, luac -p ok, module globals checked. GoldFinder.lua is 3580 lines (was 4832).
L5: T4 moved 781 lines; 5 tests that grepped window code now read features/window/main.lua; 49/49 suites, luac -p ok, module globals checked. GoldFinder.lua is 2860 lines (was 4832).
