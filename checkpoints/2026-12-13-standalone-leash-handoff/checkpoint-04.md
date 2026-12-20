# Checkpoint 04: clean rebuild with the game closed; waist, wrist and weapon tests still to do

Repo `SkyrimNet_Leashed` · branch `main` · baseline `d0240d2` · uncommitted · 2026-12-19

Supersedes [checkpoint-03.md](checkpoint-03.md), which has the design and the list of changes. No source changed here.

## Goal

The maintainer reported that the game was running during the checkpoint-03 build. Rule out a bad deploy.

## Results

- The 09:40 game session did load the 09:38 build: `EquipBlock: equip hook installed` ([SkyrimNet_Leashed.log:10](logs/2026-12-19-10-11-11/SkyrimNet_Leashed.log#L10)) and the new `Leash1_1` match ([LeashFramework.log:16](logs/2026-12-19-10-11-11/LeashFramework.log#L16)).
- Rebuilt anyway with no Skyrim process running. Release DLL: clean rebuild, deployed copy matches the build output. Papyrus: all three scripts compiled and deployed at 10:11.

## Findings

Logs: [logs/2026-12-19-10-11-11/](logs/2026-12-19-10-11-11/) (session 09:40 to 10:08). `deviousdevicesng.log` there is from 12-14, not this session.

- Neck rope bound 12 bones and neck chain bound 24, both on `Leash1_1`, as expected.
- At 09:43:30 a standalone chain was used, and at 09:43:57 it was replaced by the worn chain, bound on `Leash1_1` ([LeashFramework.log:32](logs/2026-12-19-10-11-11/LeashFramework.log#L32)). This fits the remove-the-collar test, but the logs cannot show how it looked.
- No waist or wrist leash was applied in that session.
- The `compile: papyrus` task fails as written: `Skyrim-Leash-Framework` and `SkyrimNet-GamePlugin` are missing from the working tree. Used `-h Headers -h C:/Skyrim/dev/mods/SkyrimNet/Source/Scripts -h C:/Skyrim/dev/mods/SKSE64/Scripts/Source` instead. The submodules were not restored. For the DLL, `git submodule update` was skipped for the same reason.

## Not yet tested

- Waist leash, wrist leash, weapon block, pose without the DOM animations, save and load.
- How the neck leashes looked: waiting for the maintainer's report.
- The equip hook on VR, and the packaging change.

Known limits and the pose-permission check before a public release: see checkpoint-03.

## Next

Follow steps 1 to 11 in [checkpoint-03.md](checkpoint-03.md#next). Steps 4 to 10 have no log evidence yet.
