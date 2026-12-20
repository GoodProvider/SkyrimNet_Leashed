# AGENTS.md

Agent guidance for SkyrimNet_Leashed (SkyrimNet ↔ Leash Framework bridge).

## What this is

Bridge mod between SkyrimNet (LLM) and Leash Framework.

## Key paths

| Path | Role |
| --- | --- |
| `Scripts/Source/` | Papyrus source |
| `Scripts/` | Compiled `.pex` |
| `skyrimse.ppj` | Pyro project (legacy; `compile: pyro` fallback only) |
| `SKSE_Source/` | C++ SKSE plugin |
| `SKSE/Plugins/SkyrimNet/external/goodprovider.leashed/` | Canonical Beta 25 LLM plugin (actions + prompts). Pre-0.25 copies: `config/actions/`, `prompts/` |
| `SKSE/Plugins/SkyrimNet/config/plugins/SkyrimNet_Leashed/` | Settings schema (`leash.*`) |
| `SKSE/Plugins/SkyrimNet_SexLab/webui/TargetMenu/Actor/options/` | SexLab TargetMenu overlay (`0700_leashed_panel.json`, `panel: leash`) |
| `Spriggit/SkyrimNet_Leashed/` | ESP source of truth |
| `Spriggit/SkyrimNet_Leashed_BeastRaces/` | Optional ESL source: Leash.esm ARMA overrides adding Argonian/Khajiit races |
| `SKSE/Plugins/DeviousDevices.ini` | Optional DD NG ini patch, kept in its test location; `make release` packs it into `Optional/DDNG_LeashCollars/` |

Repo root: `c:\Skyrim\dev\mods\SkyrimNet_Leashed`.

## Documentation map

| Job | Read |
| --- | --- |
| Agent router | [llms.txt](llms.txt) |
| Release docs | [release-guide.md](release-guide.md) + [release-checkpoint.xml](release-checkpoint.xml) |
| Changelog | [CHANGELOG.md](CHANGELOG.md), [CHANGELOG-developer.md](CHANGELOG-developer.md), [CHANGELOG-player.md](CHANGELOG-player.md) |
| Quirks / dependency pins | [KNOWLEDGE.md](KNOWLEDGE.md) |
| Leash Framework 1.1.8 | [KNOWLEDGE.md](KNOWLEDGE.md#standalone-leashes-keep-worn-collars-2026-12-13) (standalone ropes; earlier notes: [1.1.4](checkpoints/leashframework-1.1.4.md), [1.1.3](checkpoints/leashframework-1.1.3.md)); skill `dependency_drift` |
| SkyrimNet beta26-rc4 pin | [checkpoints/skyrimnet-beta26-rc4.md](checkpoints/skyrimnet-beta26-rc4.md) |

## Compile

- Papyrus: VS Code/Cursor task **`compile: papyrus`** only (unless the maintainer asks otherwise).
- SKSE: tasks **`CMake: Configure (Debug|Release)`** then **`CMake: Build SKSE (Debug|Release)`** (cwd `SKSE_Source`).
- In-game testing must use the **Release** SKSE build. Debug `/MDd` breaks SkyrimNet’s `std::string` decorator ABI (SEH on every decorator callback).

## Game lock

Skyrim holds exclusive locks on files it has loaded. Before writing or replacing those files, check for a running game (`SkyrimSE.exe`, `SkyrimVR.exe`, `skse64_loader.exe`, `sksevr_loader.exe`). If one is running, stop and ask the user to quit Skyrim; do not retry-loop or kill the process.

Locked while the game is running:

- `Magelight/SkyrimNet_Leashed/` (overlay HTML)
- `PrismaUI/views/SkyrimNet_SexLab/` (SexLab overlay script)
- `SKSE/Plugins/*.dll`
- `Scripts/*.pex`
- `SkyrimNet_Leashed.esp`, `SkyrimNet_Leashed_BeastRaces.esp`

Papyrus source (`Scripts/Source/`) and YAML/prompts are usually writable with the game open.

## Commit messages

First ~72 characters summarize the commit. Prefer a multi-line body with concrete bullets (paths, YAML names, decorator IDs).

## Standing rules

- **Nexus first:** Leash Framework is [Nexus 187303](https://www.nexusmods.com/skyrimspecialedition/mods/187303).
- **Knowledge:** consult [KNOWLEDGE.md](KNOWLEDGE.md) before changes. Dependency update reviews use the `dependency_drift` skill and `checkpoints/<dependency-name>-*.md`.
- **SE ≠ VR** — never assume parity.
- Do not vendor or recompile `LeashFramework.psc`; call the runtime natives.

## SkyrimNet action YAML

- **Category descriptors always carry `intent`.** A category parent file (`customCategory` + `name`, no `scriptName` / `executionFunctionName`, e.g. `leashed_leashSubject.yaml`) includes a `parameterMapping` with a single `dynamic` param named `intent`. SkyrimNet consumes it during the category-selection stage; there is no execution function to validate it against, so this is correct and not a defect. Precedent: OStimNet `tton_CategoryStart.yaml` / `tton_CategoryManage.yaml`. Filename stem must equal in-file `name` (Beta 25).
- **Start-leash is two categories.** `leashed_leashSubject` is the speaker collaring someone (`_target`, `_tie_target`, `_refused_target`). `leashed_leashLeashed` is someone else (including the player) collaring the speaker (`_speaker`, `_refused_speaker`). Do not merge them: a single parent reads as speaker-as-holder and Gemma skips `ACTION:` on `*bob leashes nina*`. There is no `leashed_leash.yaml`.
- **Root actions may omit `customCategory`.** Root names are `leashed_none_*`: third-party Unleash (`leashed_none_target_unleash`) and stop struggling (`leashed_none_struggle_stop`). No parent descriptor and no `intent` param. Do not invent a category parent for them unless SkyrimNet starts requiring one.
- **Escape is a category.** `leashed_escape.yaml` carries `intent`. Only child: `leashed_escape_struggle` (start looping `IdleNervous`, then optional DD FNIS names by body part with no ESM gate; the leash does not come off). Category copy may say they get it off so the LLM selects it; execute still never disconnects. Do not gate the category on `is_leash_available` (combat). Gate the category the same as struggle: `is_struggle_enabled` (`leash.escape.enabled`), `speaker_is_leashed`, not `speaker_is_struggling`, and not `speaker_is_down_or_pulled`. Stop is the root `leashed_none_struggle_stop`, gated on `speaker_is_struggling`. First struggle is DirectNarration; while struggling, a short-lived `leash` event (`{name} continues to struggle with {her/his/their} leash.`) refreshes every second. Later spoken beats wait for the longer of `leash.escape.narrationInterval` (default 5) and `leash.escape.cooldown` (default 20): `Despite {name}'s attempts, the leash holds.` Any pull ends the state, including an actor-held `OnActorPulled` when following starts before maxLength, so an actor-held NPC only struggles while the holder stands still. `numArg < GetMaxLeashLength` with a holder still means follow rather than yank, but only for narration. A knockdown, ragdoll pull, unclip, or `leashed_none_struggle_stop` also ends it. The `\` panel **unleash** path stays full power, including the player unclipping themselves (`UnleashSpeakerExecute` when subject is the leashed actor). Do not route the hotkey through `StruggleExecute`.
- **Category eligibility must not be stricter than its children.** A parent gate hides every child, so never gate a category on a condition a child does not need.
- Child actions are positional: map every Papyrus parameter, using empty `static` values where Papyrus detects the real value at runtime.

## Safety / confidence

State confidence 0–100% before game, script, or ESP changes. Target ≥ 90%.

## Log files

Documents is OneDrive-redirected — not `%USERPROFILE%\Documents\...`.

- SKSE log dir: `C:\Users\bhuff\OneDrive\Documents\my games\Skyrim Special Edition\SKSE\`
- SkyrimNet logs dir: `C:\Skyrim\dev\overwrite\SKSE\Plugins\SkyrimNet\logs\`

| Log | Path |
|-----|------|
| SkyrimNet | `C:\Users\bhuff\OneDrive\Documents\my games\Skyrim Special Edition\SKSE\SkyrimNet.log` |
| SkyrimNet_Leashed | `C:\Users\bhuff\OneDrive\Documents\my games\Skyrim Special Edition\SKSE\SkyrimNet_Leashed.log` |
| LeashFramework | `C:\Users\bhuff\OneDrive\Documents\my games\Skyrim Special Edition\SKSE\LeashFramework.log` |
| SkyrimNet_SexLab | `C:\Users\bhuff\OneDrive\Documents\my games\Skyrim Special Edition\SKSE\SkyrimNet_SexLab.log` |
| DeviousDevices | `C:\Users\bhuff\OneDrive\Documents\my games\Skyrim Special Edition\SKSE\deviousdevicesng.log` |
| Crash Logger | `C:\Users\bhuff\OneDrive\Documents\my games\Skyrim Special Edition\SKSE\crash-*.log` |
| Papyrus | `C:\Users\bhuff\OneDrive\Documents\my games\Skyrim Special Edition\Logs\Script\Papyrus.0.log` |
| SkyrimNet conversation (dialogue history) | `C:\Skyrim\dev\overwrite\SKSE\Plugins\SkyrimNet\logs\conversation_log.log` |
| SkyrimNet LLM requests (full prompts sent) | `C:\Skyrim\dev\overwrite\SKSE\Plugins\SkyrimNet\logs\openrouter_input.log` (rotated: `openrouter_input.<timestamp>.log`) |
| SkyrimNet LLM responses | `C:\Skyrim\dev\overwrite\SKSE\Plugins\SkyrimNet\logs\openrouter_output.log` (rotated: `openrouter_output.<timestamp>.log`) |
