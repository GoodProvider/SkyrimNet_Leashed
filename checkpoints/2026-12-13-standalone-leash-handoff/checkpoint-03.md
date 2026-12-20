# Checkpoint 03: chain starts at the collar, wrists tied in front, no weapons; not yet tested in game

Repo `SkyrimNet_Leashed` · branch `main` · baseline `d0240d2` · uncommitted · 2026-12-19

Supersedes [checkpoint-02.md](checkpoint-02.md).

## Goal

Keep a worn collar on while leashed, with a leash that looks right. Wrist leashes must suit a chain that pulls forward.

## Results of the checkpoint-02 test

| Step | Result |
| --- | --- |
| 2. No collar, rope leash | Passed |
| 3. Collared, leash | Passed |
| 4. Collared, tied to the floor | Passed |
| 5. Collar removed, someone takes the leash | Failed: the worn chain went on but hung from the waist |
| 6. Wrist leash | Problem: hands behind the back at first, in front after a weapon was equipped and unequipped |

## Findings

Logs: [logs/2026-12-19-09-37-22/](logs/2026-12-19-09-37-22/).

- **Step 5:** Leash Framework bound 25 bones containing `Leash1` ([LeashFramework.log:31](logs/2026-12-19-09-37-22/LeashFramework.log#L31)). That includes `Leash1_0`, a bone about 22 units below the collar. The framework holds the first matched bone still and swings the rest, so the chain hung from the torso. The worn rope had the same fault.
- **Step 6:** our idle plays `offsetboundstanding.hkx`. ZaZ Animation Pack replaces that file with a behind-the-back pose. The front pose came from the DOM and "Bound hands - Helgen attack" animations, which react to the prisoner cuffs. Equipping a weapon most likely ended our idle and let that pose show (inferred, not logged).

## Decisions (maintainer, 2026-12-19)

- A wrist-leashed actor cannot equip weapons, modelled on Devious Devices NG.
- No DOM dependency: the front pose is copied into this mod.

## What changed

- [SkyrimNet_Leashed_Actions.psc](../../Scripts/Source/SkyrimNet_Leashed_Actions.psc): `LeashBoneMatch(kind, bodyPart)` uses `Leash1_1` for neck and waist. New `StripHands` empties the hands. `ApplyWristBind` waits for the cuffs, then starts the pose.
- [EquipBlock.cpp](../../SKSE_Source/src/Leash/EquipBlock.cpp) (new): hooks the engine's equip function and refuses weapons, torches and shields while wrist-leashed. Leash meshes and bare fists are allowed. New build dependency `detours`.
- [OpenAnimationReplacer/SkyrimNet_Leashed](../../meshes/actors/character/animations/OpenAnimationReplacer/SkyrimNet_Leashed/): one pose file, used while the prisoner cuffs are worn. The cuffs are vanilla, so no mesh was copied.
- Packaging (`FOMOD/ModuleConfig.xml`, `pack_release.ps1`) includes `meshes`. `README.md`, `KNOWLEDGE.md`, `CHANGELOG.md` and `CHANGELOG-developer.md` updated.

Papyrus and the Release DLL built clean and were in place in this repo folder at 09:38.

## Not yet tested

- Everything above, in game.
- The equip hook on VR. It uses the address DD NG uses.
- The packaging change: no release was packed.

## Known limits

- Spells are cleared when the wrists are tied but can be re-equipped, and fists can still be raised.
- Weapons are not put back on after unleashing.
- Without Open Animation Replacer, the pose is whatever the load order has (behind the back with ZaZ).

## Before a public release

The pose is by samuelga24 ([Nexus 89247](https://www.nexusmods.com/skyrimspecialedition/mods/89247)). Its permissions have not been checked: check them, and ask the author if needed.

## Next

1. Unleash DoDo first: the old bone match is stored in the save.
2. No collar: rope leash, then chain leash. Each starts at the collar.
3. Leash while collared, remove the collar, have someone take the leash. The chain starts at the collar.
4. Waist leash: the rope starts at the front of the waist.
5. Wrist leash with a weapon drawn: the weapon is put away and the hands are in front straight away. Walk and get pulled.
6. Give DoDo a weapon, or start a fight: not equipped. Same for a torch and a shield.
7. Player wrist-leashed: equipping from the inventory and favourites is refused with a message.
8. Disable DOM's "Bound Hands" in the Open Animation Replacer menu, and both "Bound hands" mods: hands still in front, standing and walking.
9. Unleash: hands free, weapons equip again.
10. Save and load while wrist-leashed: pose and block still hold.
11. Agent: snapshot the logs. Expect `Bound 24` (neck chain) and `Bound 12` (neck rope) `containing 'Leash1_1'` in `LeashFramework.log`, and `EquipBlock: equip hook installed` in `SkyrimNet_Leashed.log`.
