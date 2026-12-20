# Checkpoint 02: collared NPCs get a loop-free chain, not yet tested in game

Repo `SkyrimNet_Leashed` · branch `main` · baseline `d0240d2` · uncommitted · 2026-12-19

Supersedes [checkpoint-01.md](checkpoint-01.md).

## Goal

Keep a worn collar on while leashed, with a leash that looks right.

## Test result that prompted this

DoDo was leashed from the `\` panel with a DD Chain Collar on, then again after it was removed. Both times the leash showed its own neck loop, beside the neck and vertical.

## Findings

Logs: [logs/2026-12-19-09-07-50/](logs/2026-12-19-09-07-50/).

- Both leashes were standalone with `Leash/neck_rope.nif`: [Papyrus.0.log:1313](logs/2026-12-19-09-07-50/Papyrus.0.log#L1313), [:1426](logs/2026-12-19-09-07-50/Papyrus.0.log#L1426), [LeashFramework.log:14](logs/2026-12-19-09-07-50/LeashFramework.log#L14), [:19](logs/2026-12-19-09-07-50/LeashFramework.log#L19).
- That NIF is the worn mesh. Its loop is skinned to spine bones inside the NIF, and its first rope bone is about 22 units below the neck, so it only lines up when equipped. `neck_chain`, `magic_leash` and `body_rope` are built the same way. Only `world_chain*` has no loop.
- Standalone was used even with no collar on, so removing the collar changed nothing.

## Decision (maintainer, 2026-12-19)

A collared NPC always gets the chain, whatever leash type was asked for. No edited copies of Leash Framework's rope or magic meshes.

## What changed

[SkyrimNet_Leashed_Actions.psc](../../Scripts/Source/SkyrimNet_Leashed_Actions.psc):

- `WantsStandalone`: standalone only for wrists, a taken slot, or a mesh DD would hide. Everyone else gets the equipped leash.
- `StandaloneModelFor`: `world_chain*.nif` only. Recorded and narrated as chain.
- `StandaloneOffsetY` / `StandaloneOffsetZ`: start the chain at the front of the neck (8, 1.5) or waist (13, 2.3).
- `holder_shield` is equipped on the holder again. Its fallbacks try the standalone chain first when the NPC is collared; this was not in the approved plan.

Also the setting's name and description (now "Keep worn collars (standalone leash)", path unchanged), `KNOWLEDGE.md`, `README.md`, `CHANGELOG.md` and `CHANGELOG-developer.md`. Papyrus compiled clean at 09:08 into `Scripts/`. No DLL change.

## Not yet tested

- Everything in game. The offsets are calculated from the meshes and the XPMSE female skeleton.
- Collars outside slot 45 (some non-DD collars) do not count as taken, so they still get the worn leash and its loop.

## Next

1. Unleash DoDo first: the old leash is stored in the save.
2. No collar, rope leash: loop around the neck, rope to the hand.
3. Unleash, add the DD Chain Collar, leash: collar stays on, no second loop, chain starts at the front of the collar. Unleash: chain goes, collar stays.
4. Collared, tie to the floor: same look, pulls work.
5. Leash while collared, remove the collar, have someone take the leash: becomes a worn leash, no leftover chain.
6. Wrist leash: as before.
7. Agent: snapshot the logs. `world_chain` should appear only for collared, DD-hidden or wrist leashes, with no `creation failed`.
8. If the chain starts inside the neck or floats in front of it, adjust `StandaloneOffsetY` / `StandaloneOffsetZ`.
