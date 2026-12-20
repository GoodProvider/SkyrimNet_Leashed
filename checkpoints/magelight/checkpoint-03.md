# Checkpoint 03: missing panel files restored, not yet tested in game

Repo: `c:\Skyrim\dev\mods\SkyrimNet_Leashed` | Branch: `main` | Baseline: `d0240d2`, changes uncommitted | Date: 2026-12-19

Supersedes [checkpoint-02.md](checkpoint-02.md).

## Goal

Fix two reports made after updating Magelight UI: SexLab's TargetMenu leash says "Unknown panel: leash", and the `\` hotkey opens "Magelight UI — input playground" instead of the leash panel.

## Results

**Cause of both: the panel files were missing from the mod folder.** On 2026-12-13, about 08:41, `Magelight/` and `PrismaUI/` ended up in the new git-ignored `extern/` folder. Who or what moved them is not known; [the 12-13 checkpoint](../2026-12-13-standalone-leash-handoff/checkpoint-01.md) had already noted them missing. The Magelight update did not cause it.

Restored from git, with hashes checked against HEAD:

- [index.html](../../Magelight/SkyrimNet_Leashed/views/panel/index.html) (`3a5f1af`), the `\` panel
- [leashed.js](../../PrismaUI/views/SkyrimNet_SexLab/panels/leashed.js) (`3d14b41`), the SexLab panel

Two notes added to `KNOWLEDGE.md`, "Leash panel on Magelight UI". No DLL or Papyrus rebuild was needed. No commit, no release.

## Findings

Logs: [logs/2026-12-19-08-55-06/](logs/2026-12-19-08-55-06/), from the failing session.

- [Magelight.log:378](logs/2026-12-19-08-55-06/Magelight.log#L378): our page is missing, "inline banner fallback". That fallback is the playground page.
- [Magelight.log:569](logs/2026-12-19-08-55-06/Magelight.log#L569): `openLeashPanel` not found when the hotkey was pressed.
- [Magelight.log:547](logs/2026-12-19-08-55-06/Magelight.log#L547): `failed to load panel script panels/leashed.js`.
- [Magelight.log:1](logs/2026-12-19-08-55-06/Magelight.log#L1): **the game ran Magelight 1.11.0, not the installed 1.12.5.** `SeverActions - SkyrimNet Action Pack` 4.9.3 bundles 1.11.0 and has higher priority than `Magelight UI` in the `SkyrimNet SexLab` profile. It overrides `Magelight.dll`, `MagelightGPU.dll` and `Magelight.pex`. This caused neither report.
- Nothing found in 1.12.5 that needs a code change here. That rests on our 0.30.1 minimum and on the DLL still containing `__escapecapture`; 1.12.5 has not been run with this mod.

## Left alone

- `extern/Magelight` and `extern/PrismaUI`: now redundant, identical to the restored files.
- The submodule folders `Skyrim-Leash-Framework` and `SkyrimNet-GamePlugin` are still missing from the repo root. `compile: papyrus` therefore lacks the `SkyrimNet-GamePlugin` headers; the 12-13 checkpoint has a workaround.

## Not yet tested

Everything in game since the restore, including SeverActions 4.9.3 on Magelight 1.12.5.

## Next

1. MO2, `SkyrimNet SexLab` profile: make `Magelight UI` override `SeverActions - SkyrimNet Action Pack`, then refresh (F5). Only needed to run 1.12.5; the panels should work either way.
2. `\` opens the leash panel. Escape steps back, then closes. `\` closes it without reopening.
3. Leash, then unleash, from that panel.
4. SexLab TargetMenu → leash shows the panel and starts a leash.
5. SeverActions' own menu still opens.
6. Agent: snapshot the logs. Expect `Magelight v1.12.5` on line 1 if reordered, and none of the three errors above.
7. Decide whether to delete the `extern/` copies.
