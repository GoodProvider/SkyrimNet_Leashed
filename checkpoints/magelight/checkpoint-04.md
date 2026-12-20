# Checkpoint 04: `\` panel confirmed in game

Repo: `c:\Skyrim\dev\mods\SkyrimNet_Leashed` | Branch: `main` | Baseline: `d0240d2`, changes uncommitted | Date: 2026-12-19

Supersedes [checkpoint-03.md](checkpoint-03.md).

## Results

Numbered as in checkpoint-03 "Next":

1. MO2 reorder: not done and not needed. The panels work on Magelight 1.11.0, the version SeverActions bundles.
2. `\` panel: verified.
3. Leash from the panel: the panel works, but the leash mesh was wrong. Cause and fix are in [the standalone leash checkpoint](../2026-12-13-standalone-leash-handoff/checkpoint-02.md), with the logs.

## Not yet reported

- SexLab TargetMenu → leash.
- SeverActions' own menu.
- This mod on Magelight 1.12.5.

## Next

1. Test the two menus above.
2. Decide whether to delete the redundant `extern/Magelight` and `extern/PrismaUI` copies.
