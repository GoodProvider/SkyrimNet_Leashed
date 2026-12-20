# Checkpoint 01: SeverActions strips the leash

Repo: `c:\Skyrim\dev\mods\SkyrimNet_Leashed` · branch `main` · baseline `d0240d2` (uncommitted working tree)

## Goal
Keep the leash on a SeverActions (SA) follower who has an outfit preset. In [checkpoint-00](checkpoint-00.md), the leash on Anerchel appeared and then vanished.

## Findings
Logs: [logs/2026-12-13-09-18-37/](logs/2026-12-13-09-18-37/) ([MANIFEST](logs/2026-12-13-09-18-37/MANIFEST.txt)).

- The leash lands at 08:19:03 ([SkyrimNet_Leashed.log:38](logs/2026-12-13-09-18-37/SkyrimNet_Leashed.log#L38)). At 08:19:05 SA's `OutfitSettle` reports "preset 0 not worn (1 missing, 6 intruders: FE0CA8DC, 0010E039, …)" and `DirectEquip` strips 8 worn pieces ([SeverActionsNative.log:1156-1160](logs/2026-12-13-09-18-37/SeverActionsNative.log#L1156)). That removes the Leash.esm mesh and the prisoner cuffs. `0010E039` is `PrisonerCuffsArmor()`, which `ApplyWristBind` equips.
- On the second strip, `OutfitContention` backs off ("leaving their outfit alone until they arrive somewhere", [line 1162](logs/2026-12-13-09-18-37/SeverActionsNative.log#L1162)). That is why attempt 3 worked.
- After the cell load at 08:23:49, SA enforces the outfit again ([line 1187](logs/2026-12-13-09-18-37/SeverActionsNative.log#L1187)). The leash at 08:24:06 is stripped at 08:24:09 ([line 1200](logs/2026-12-13-09-18-37/SeverActionsNative.log#L1200)).
- SA keeps only blacklisted pieces and Devious Devices. It documents an API for other mods in `SeverActions - SkyrimNet Action Pack/SKSE/Plugins/SeverActions/API/UNDRESS_PROTECTION.md`: put `.ini` files in `SKSE/Plugins/SeverActions/UndressProtection/`, which SA reads at game start. During this session SA loaded 0 such files ([line 237](logs/2026-12-13-09-18-37/SeverActionsNative.log#L237)).

## Decisions / changes
- New file [SKSE/Plugins/SeverActions/UndressProtection/SkyrimNet_Leashed.ini](../../SKSE/Plugins/SeverActions/UndressProtection/SkyrimNet_Leashed.ini) with `Plugin = Leash.esm` and `Item = Skyrim.esm|0x10E039`. It is data only: no script change, no dependency on SA, and the player's own blacklist is untouched. Releases ship it with `SKSE/`.
- Rejected: calling `SeverActionsNative.Native_Blacklist_AddItem` at runtime, because it writes into the player's own blacklist and adds a script dependency on SA. Also rejected: `Native_SetOutfitExcluded`, which is a per-actor user setting and too broad.
- Added a [KNOWLEDGE.md](../../KNOWLEDGE.md) entry: "SeverActions outfit enforcement strips leashes".

## Not yet tested
- Everything: the fix has not been tested in game.
- Possible remaining problem: the cuffs share a slot with the preset's Brown Gloves. SA promises that a protected item's slots are kept free of preset pieces, but `OutfitSettle` might still count the gloves as "1 missing" and retry in a loop.

## Next
1. User: **restart Skyrim fully** (SA reads the ini only at startup). Leash Anerchel with a wrist bind and wait about 10 s. Then load a new cell while she is still leashed. Report whether the leash and cuffs stay on.
2. Agent: snapshot `SeverActionsNative.log`, `SkyrimNet_Leashed.log` and `Papyrus.0.log` into a new `logs/<timestamp>/`. Check for:
   - `BlacklistStore: 1 undress protection list file(s) … 2 entries (0 not in this load order)`;
   - no leash or cuff forms among the intruders after a leash;
   - no `OutfitContention` back-off or "1 missing" retry loop.
3. If a gloves/cuffs settle loop shows up, consider skipping the cuffs' slot conflict, or call `Native_OutfitSlot_HoldActivePreset` while leashed.
