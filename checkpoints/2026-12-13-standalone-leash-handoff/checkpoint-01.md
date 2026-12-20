# Checkpoint 01: standalone leashes keep DD collars

Repo `SkyrimNet_Leashed` · branch `main` · baseline `d0240d2` · uncommitted

## Goal

Leytra (user report) said a neck leash breaks any Devious Devices collar, because SNL equips a Leash.esm armor in the same slot (45). Leash Framework 1.1.7+ has standalone ("world") ropes that equip nothing, and LF's author recommends them. Switch to them.

## Decisions (maintainer, 2026-12-13)

- Plugin setting `leash.standalone`, **default on**. Off means the equipped path, unchanged.
- Let hang / drop still equips the dangling Leash.esm mesh, **unless** its slot already holds a non-leash item. In that case the leash is released ("falls away").
- Require LF **1.1.8**, installed at `../Leash Framework`. The script API is the same as 1.1.7; 1.1.8 fixes standalone rope bounds.

## Results (built, not tested)

- `Headers/LeashFramework.psc` = LF 1.1.8. Drift notes in [../leashframework-1.1.8.md](../leashframework-1.1.8.md).
- Native: `LeashFrameworkAtLeast` (DLL FileVersion) in [LeashConstants.cpp](../../SKSE_Source/src/Leash/LeashConstants.cpp); `Config::StandaloneLeash`; Papyrus native `StandaloneLeash()` in [Bridge.cpp](../../SKSE_Source/src/Papyrus/Bridge.cpp). The setting is in `SKSE/Plugins/SkyrimNet/config/plugins/SkyrimNet_Leashed/manifest.yaml`.
- Papyrus [SkyrimNet_Leashed_Actions.psc](../../Scripts/Source/SkyrimNet_Leashed_Actions.psc):
  - `TryApplyStandaloneToHolder` / `TryApplyStandaloneToTiePoint` run first in `ApplyToHolder` / `ApplyToTiePoint`, and fall back to the equipped path.
  - `CachedStandalone` per pair; `StandaloneModelFor` / `StandaloneAttachBoneFor`.
  - `LeashSlotTaken` + `DanglingBlocked` in `ApplyDangling`, with narration in `LetLeashHangApply`, `GiveLeashApply` (drop) and `LeashedToHolderApply` (a notification).
  - Guards in `UnequipPairArmor`, `UnequipStaleBodyArmor`, `DetectKind` / `DetectBodyPart` and `NarrateUnleash`.
  - `OnLeashFrameworkPulled` ignores strArg `"holder"`.
- Docs: KNOWLEDGE.md "Standalone leashes keep worn collars", CHANGELOG.md, CHANGELOG-developer.md, README requirements, AGENTS.md pin row.
- `compile: papyrus`: clean (all three scripts). The task's `SkyrimNet-GamePlugin` header dir is missing, so I compiled with `-h C:/Skyrim/dev/mods/SkyrimNet/Source/Scripts`.
- `CMake: Build SKSE (Release)`: the DLL compiled and was copied to `SKSE/Plugins/SkyrimNet_Leashed.dll` (12/13 8:47). The post-build `copy_directory ../PrismaUI` step failed because that folder is missing (see Findings).

## Findings

- The working tree has deletions this session did not make: `Magelight/SkyrimNet_Leashed/views/panel/index.html`, `PrismaUI/views/SkyrimNet_SexLab/panels/leashed.js`, and both submodule folders. `.gitignore` gained `extern`, and `checkpoints/2026-12-13-severactions-bug/` is new. Another session or the user is working here. While those files are missing, the `\` panel and the SexLab TargetMenu leash panel have no view. They're tracked in git and restorable (`git checkout -- Magelight PrismaUI`) if the deletion was accidental.
- The visual fit of `neck_chain.nif` / `neck_rope.nif` / `magic_leash.nif` used as standalone ropes is unknown. They contain the collar geometry, and LF's own preset uses `neck_chain.nif`. `neck_rope.nif` has an HDT-SMP block and may be refused ("contains collision objects"); the code then falls back to the equipped leash.
- Still conflicting: the wrist bind equips prisoner cuffs (`ApplyWristBind`) over whatever is worn in that slot, including DD cuffs.

## Not yet tested

Everything in game.

## Next

1. Decide whether to restore the deleted panel files (needed for the panel-driven test).
2. In-game test with `leash.standalone` on:
   - NPC wearing a DD collar, leashed to a holder as rope / chain / magic, then tied to the floor: the collar stays on, the rope is visible, and pulls work.
   - Waist and wrists leashes.
   - Let hang on the DD-collared NPC (released, "falls away") and on a bare NPC (dangling mesh, as before).
   - Unleash leaves the inventory untouched.
   - Save, load, then unleash.
   - Setting off: old behavior.
3. After the test, snapshot `SkyrimNet_Leashed.log`, `LeashFramework.log` and `Papyrus.0.log` into `logs/<timestamp>/`. Look for `Standalone rope: cloned` / `creation failed` and `ApplyToHolder standalone`.
4. If the neck NIFs look wrong, switch `StandaloneModelFor` to `world_chain*.nif`.
