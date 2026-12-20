# Checkpoint 06: 0.5.3 committed and packed; not pushed, tagged or published

Repo `SkyrimNet_Leashed` · branch `main` · release commit `3a14b6d` · 2026-12-19

Supersedes [checkpoint-05.md](checkpoint-05.md). Design: [checkpoint-03.md](checkpoint-03.md).

## Goal

Commit the standalone-leash work and pack 0.5.3.

## Results

- The maintainer reported checkpoint-05 as verified in game.
- `versions/SkyrimNet_Leashed 0.5.3.7z`: 356039 bytes, 88 files, no PDBs. The DLL (FileVersion 0.5.3), the three `.pex` and `SkyrimNet_Leashed.esp` inside match the repo.
- The DLL was rebuilt after the test, for the version number only. The packed build itself has not been played.

## Findings

Logs: [logs/2026-12-19-18-33-21/](logs/2026-12-19-18-33-21/) (session 18:21 to 18:28).

- The equip block refused DoDo's dagger while wrist-leashed ([SkyrimNet_Leashed.log:40](logs/2026-12-19-18-33-21/SkyrimNet_Leashed.log#L40)).
- On unleash the rope was held ([line 41](logs/2026-12-19-18-33-21/SkyrimNet_Leashed.log#L41)) and the dagger was given back ([Papyrus.0.log:1432](logs/2026-12-19-18-33-21/Papyrus.0.log#L1432)). No new crash log.
- This is one guarded wrist unleash. The crash depended on timing, so one clean run does not prove it is gone.

## Decisions (maintainer, 2026-12-19)

- The pose by samuelga24 ships; its permissions are confirmed.
- The six deleted notes in `checkpoints/` were restored. `leashframework-1.1.8.md` was never committed and is lost; links now point to `KNOWLEDGE.md`.
- The missing submodule folders are left out of the commit, so `git status` keeps showing them as deleted.

## Not shown in the logs of this session

Waist leash; torch, shield and player block; save and load; repeated wrist unleashes.

## Not tested

VR; the SeverActions protection file; installing the 0.5.3 package.

## Known limits

- Leash Framework changes its leash list without a lock, and other mods can end our leash. Only a fix in Leash Framework closes that; it has not been reported to the author.
- `compile: papyrus` fails while the submodule folders are missing (workaround in checkpoint-04).

## Next

1. Maintainer: install the 7z in MO2 and play it. Include several wrist unleashes and a waist leash.
2. With SeverActions: leash a follower who has an outfit preset, and wait 10 seconds. The leash stays on.
3. Maintainer: push, tag 0.5.3, GitHub Release, Nexus.
