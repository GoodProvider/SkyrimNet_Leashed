# checkpoint-01: foreign-leash guard + DHLP

Repo `SkyrimNet_Leashed` · branch `main` · baseline `ff4cc93` (Release 0.5.2) · uncommitted.

## Goal
Fix the two bugs in [checkpoint-00.md](checkpoint-00.md):
1. SNL replaced a leash another mod put on the PC: the LLM named a target the list had hidden, and `LeashedToHolder` never checked.
2. SNL neither sends nor respects DHLP (`dhlp-Suspend` / `dhlp-Resume`), so it can barge into another mod's player scene.

## Decisions
- **Foreign leash** = `LeashFramework.IsLeashed(a) || WearsLeashArmor(a)`, with no Papyrus cache record (`FindLeashedIndex(a) < 0`). Only SNL's own applies write that cache.
- Apply entries refuse a foreign leash: `LeashedToHolder`, `LeashedToTiePoint`, `TakeLeash`, `GiveLeash`, `LetLeashHang`. They log `<fn> refused: ... leashed by another mod` and show a notification. Unleash still removes foreign leashes (deliberate since 0.5.2).
- **DHLP received:** refuse those entries plus both Unleash executes when the player is leashed, holder or current holder. `AnimationController(player)` returns `"DHLP"`, so struggle start/tick and the downed watcher yield.
- **DHLP sent** (user choice: short sequences only): `DhlpBegin` / `DhlpEnd` hold-counter around each apply/unleash entry touching the player and around player struggle (`StruggleExecute` → `EndStruggle` / `EndStruggleQuiet`). SNL never sends Suspend over another mod's, never sends Resume if another mod suspended meanwhile, and ignores its own echo (`sender == self as Form`). All flags reset in `RegisterLeashEvents` (init + load).
- Public signatures unchanged (SexLab TargetMenu calls them). Bodies moved into `*Apply` helpers.

## Results
- Edited [SkyrimNet_Leashed_Actions.psc](../../Scripts/Source/SkyrimNet_Leashed_Actions.psc). Added a KNOWLEDGE.md entry "Foreign leashes and DHLP".
- `compile: papyrus`: 3 files, no errors. `Scripts/SkyrimNet_Leashed_Actions.pex` rebuilt 2026-12-06 16:57.
- Deployed: the repo folder is the MO2 mod `SkyrimNet_Leashed`, enabled in profile **SkyrimNet SexLab**. Profile **SkyrimNet_Leash** uses the release copy `SkyrimNet Leashed` instead, so it does **not** have the fix.

## Not yet tested
Everything below is untested in game.

## Next (in-game test, SkyrimNet SexLab profile)
1. Foreign leash: have another mod leash the PC (or wear a DOM collar). Prompt an NPC to leash or take the PC's leash. Expected: nothing changes, notification "…'s leash belongs to another mod.", log `LeashedToHolder refused` / `TakeLeash refused`.
2. DHLP received: start a DHLP-sending scene on the PC (e.g. Milk Mod milking). Ask an NPC to leash the PC, and trigger a struggle if already SNL-leashed. Expected: refused, log `DHLP suspend received` + `refused: DHLP suspended`. After the scene, both work again.
3. Regression: normal SNL leash / take / give / tie / let hang / unleash / struggle on SNL's own leashes, on the PC and on NPCs.
4. After the test, the agent copies `Papyrus.0.log` and the SKSE plugin log into `logs/<timestamp>/` and checks the trace lines.
