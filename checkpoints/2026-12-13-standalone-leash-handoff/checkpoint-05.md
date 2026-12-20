# Checkpoint 05: weapons given back after a wrist leash, unleash crash guarded; neither tested in game

Repo `SkyrimNet_Leashed` · branch `main` · baseline `d0240d2` · uncommitted · 2026-12-19

Supersedes [checkpoint-04.md](checkpoint-04.md). Design and older changes: [checkpoint-03.md](checkpoint-03.md).

## Goal

Fix the two wrist-leash failures from the 10:12 to 10:17 test.

## Results of that test

| What | Result |
| --- | --- |
| Neck leashes (checkpoint-03 steps 2 and 3) | Verified by the maintainer |
| Wrist leash: hands in front, weapon put away, cannot draw | Correct |
| Unleash: weapon usable again | Failed: DoDo stayed unarmed |
| Second wrist leash, then unleash | Game crashed |

A waist leash went on at 10:15:49 and bound 12 bones. How it looked was not reported.

## Findings

Logs: [logs/2026-12-19-10-19-32/](logs/2026-12-19-10-19-32/).

- **Unarmed:** DoDo's dagger was unequipped at 10:14:19 ([SkyrimNet.log:7769](logs/2026-12-19-10-19-32/SkyrimNet.log#L7769)) and never equipped again before the reload. The equip block was not the cause: it logged no refusal after the unleash at 10:14:44.
- **Crash:** the rope was disconnected at 10:17:58.865 on thread 28880. At 10:17:59 the main thread crashed drawing a mesh ([crash log](logs/2026-12-19-10-19-32/crash-2026-12-19-10-17-59.log)), with Leash Framework's standalone rope code in the stack scan. In its 1.1.8 source, `DisconnectLeash` frees the rope on the Papyrus thread without a lock. So the likely cause is that the rope was freed while being drawn. It is a timing fault: the same unleash at 10:14:44 did not crash. `EngineFixes.dll` is only where it surfaced.

## What changed

- [SkyrimNet_Leashed_Actions.psc](../../Scripts/Source/SkyrimNet_Leashed_Actions.psc): `StripHands` remembers what was in each hand, and `RestoreHands` equips it when the wrists are untied. This applies to the player too. `ApplyWristBind` stops if the wrists are untied while it waits.
- [RopeGuard.cpp](../../SKSE_Source/src/Leash/RopeGuard.cpp) (new): holds the rope until 2 seconds after it leaves the scene. Called before every disconnect and re-leash this mod makes.
- New natives `HandsBlocked`, `FreeHands`, `HoldRope`. `KNOWLEDGE.md` and both changelogs updated.

Papyrus and the Release DLL built clean and deployed at 10:22 with the game closed.

## Known limits

- The guard covers the freed mesh only. Leash Framework also changes its leash list without a lock, and other mods can end our leash. Only a fix in Leash Framework closes that; it has not been reported to the author.
- A leash applied with an older build has no record of the weapon, so nothing is given back.
- Others: see checkpoint-03. "Weapons are not put back on" no longer applies.

## Open

- Seven files directly in `checkpoints/` are gone: `escape-checkpoint.md`, `leashframework-1.1.3.md`, `-1.1.4.md`, `-1.1.8.md`, `skyrimnet-beta25-rc6.md`, `-rc7.md`, `skyrimnet-beta26-rc4.md`. Not removed by this session's commands. Six can be restored from git; `leashframework-1.1.8.md` was never committed. `AGENTS.md` links to several of them.
- The submodule folders are still missing (see checkpoint-04 for the compile workaround).

## Not yet tested

Both fixes; torch, shield and player block; pose without the DOM animations; save and load; VR; packaging.

## Next

1. Load a save where DoDo is armed and not leashed. Leash the wrists: weapon away, hands in front.
2. Unleash: the weapon is back, and DoDo can draw it.
3. Repeat steps 1 and 2 about ten times, some with the weapon drawn. No crash.
4. Change a wrist leash to a neck leash: the weapon is back, no crash.
5. Waist leash: the rope starts at the front of the waist.
6. Checkpoint-03 steps 6 to 8 and 10: torch and shield, player block, DOM animations off, save and load. After the load, unleash: the weapon is back.
7. Agent: snapshot the logs. Expect `RopeGuard: holding 1 standalone rope(s)` in `SkyrimNet_Leashed.log` before each wrist unleash, and `RestoreHands` with the weapon in `Papyrus.0.log`.
