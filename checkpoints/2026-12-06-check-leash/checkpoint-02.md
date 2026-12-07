# checkpoint-02: any mod's leash mesh is a leash

Repo `SkyrimNet_Leashed` · branch `main` · baseline `ff4cc93` (Release 0.5.2) · uncommitted (includes checkpoint-01's work).

## Goal
Act on the checkpoint-01 test results:
1. Coralyn already wore a leash collar. The SexLab hotkey panel didn't see it and put a second one on her.
2. Nia leashed with DOM's hotkey: the YAML leash action was rejected. That's the expected result.
3. User, mid-session: **a leashed actor's default panel action is `unleash`.**

## Findings (logs: [logs/2026-12-06-17-23-37/](logs/2026-12-06-17-23-37/))
- Coralyn wore DOM's **"Neck Chain"** = `DOMLeashNeckChain` (DiaryOfMine.esm, model `Leash\neckchain.nif`), left over from an earlier session. There was no Framework leash ([LeashFramework.log](logs/2026-12-06-17-23-37/LeashFramework.log) "Loaded 0 persistent leash(es)") and no SNL record. The SexLab panel dispatched `LeashedToHolder` ([SkyrimNet_SexLab.log:176-178](logs/2026-12-06-17-23-37/SkyrimNet_SexLab.log)). SNL equipped `Leash_neck` in the same slot ([SkyrimNet.log:4848](logs/2026-12-06-17-23-37/SkyrimNet.log) unequipped Neck Chain, :4995 equipped Neck Rope; [Papyrus.0.log:1214-1215](logs/2026-12-06-17-23-37/Papyrus.0.log)). Cause: `WearsLeashArmorGlobal` / `DetectKind` knew only Leash.esm's 7 forms.
- Nia: DOM leashed her through the Framework at 17:04:32 ([Papyrus.0.log:1291-1295](logs/2026-12-06-17-23-37/Papyrus.0.log)). "!bob leashes nia" (SkyrimNet.log:10813) never reached SNL Papyrus (no `refused` trace), so the list or eligibility hid her. Correct.
- DOM leash-mesh armors: `DOMLeashNeckChain` 0x27586B, `DOMLeashNeckRope` 0x27586A, `DOMLeashNeckRunic` 0x289C87, `DOMLeashBodyRope` 0x275869. DOM's plain collars use non-`Leash\` nifs and are not leashes.

## Decisions (user)
- Detect a LeashFramework mesh from any mod. When one is worn, the actor counts as leashed and gets every leashed option (unleash, let hang, tie, give); it is not refused.
- Plain collars without a leash mesh: unchanged.
- "Foreign" (refused) now means only an active Framework leash with no SNL record.
- Default panel action for a leashed actor: `unleash`.

## Results
- Native: new [LeashMeshes.cpp](../../SKSE_Source/src/Leash/LeashMeshes.cpp) scans every ARMO at kDataLoaded for a `Leash\*.nif` addon model, reading kind and body from the nif name. StateCache `StatusOf` and WebUI `isLeashed` count a worn one as leashed; leash holders are excluded because of the holder_shield hand chain. A mesh-only actor shows as a dangling pair with kind and body. New natives `ForeignLeashMesh`, `LeashMeshKind`, `LeashMeshBody`.
- Papyrus ([SkyrimNet_Leashed_Actions.psc](../../Scripts/Source/SkyrimNet_Leashed_Actions.psc)):
  - `WearsLeashArmorGlobal` also checks `ForeignLeashMesh`, so `LeashStatus` returns `dangling`.
  - `HasForeignLeash` is Framework-only.
  - `DetectKind` / `DetectBodyPart` read the foreign mesh.
  - New `UnequipForeignLeashMesh`, called from `UnequipStaleBodyArmor` (adopt) and `UnequipPairArmor` (every unleash).
  - `LeashedToHolderApply` keeps the worn kind/body on an untracked worn leash.
- [leashed.js](../../PrismaUI/views/SkyrimNet_SexLab/panels/leashed.js): the action resets to `unleash` or `give to` on each status result. The Magelight panel already defaulted to `unleash`.
- KNOWLEDGE.md ("Foreign leashes and DHLP" plus a superseded note on the untracked-mesh entry), CHANGELOG.md, CHANGELOG-developer.md: unreleased entries.
- Build: `CMake: Build SKSE (Release)` OK (one fix: slot mask via `bipedModelData.bipedObjectSlots.underlying()`). `SKSE/Plugins/SkyrimNet_Leashed.dll` 17:27:08. `compile: papyrus`: 3 files, no errors, `.pex` 17:27:13. Deployed through the repo MO2 mod `SkyrimNet_Leashed` (profile **SkyrimNet SexLab**).

## Not yet tested
All of checkpoint-02 is untested in game. From checkpoint-01, still untested: DHLP received/sent, and the regression pass.

## Next (in-game test, SkyrimNet SexLab profile)
1. Load a save with Coralyn in DOM's Neck Chain and no leash. The SexLab leash panel shows `leash: dangling` with **unleash** preselected. SkyrimNet_Leashed.log has `LeashMeshes: … leash-mesh armors (4 outside Leash.esm)`.
2. Give to Bob: she ends with **one** chain collar. Narration says chain. Papyrus shows `adopted Neck Chain from Coralyn`.
3. LLM "leash Coralyn" while she wears only DOM's chain: she is adopted with the chain, no rope (`LeashedToHolder adopts worn leash`).
4. Unleash on an untracked DOM chain: it comes off (`unequipped Neck Chain`).
5. Nia under an active DOM leash: take/give/leash are still refused. Normal SNL leash/unleash/struggle on a fresh actor works.
6. Watch whether DOM re-equips its Neck Chain over SNL's mesh (DOM `ApplyEquipmentEffects`).
7. After the test, the agent snapshots Papyrus.0.log, SkyrimNet_Leashed.log, LeashFramework.log, SkyrimNet_SexLab.log and SkyrimNet.log into `logs/<timestamp>/`.
