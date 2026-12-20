# SkyrimNet_Leashed

![image of man holding woman on leash](images/SkyrimNet_Leashed_small.png)<br/>
image provided by Gonçalo

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/goodprovider)

SkyrimNet (LLM) bridge for [Leash Framework](https://www.nexusmods.com/skyrimspecialedition/mods/187303). 
NPCs can leash and unleash through SkyrimNet actions, and the leashed characters are presented in each prompt. 

Changelog: [CHANGELOG.md](CHANGELOG.md) · [CHANGELOG-player.md](CHANGELOG-player.md) · [CHANGELOG-developer.md](CHANGELOG-developer.md)

## Play / install

Requirements:

- [SkyrimNet](https://github.com/MinLL/SkyrimNet-GamePlugin) (narration enabled). This zip ships LLM content in both layouts: 0.25+ reads plugin `goodprovider.leashed` under `Data/SKSE/Plugins/SkyrimNet/external/` (External on Installed Plugins); older SkyrimNet reads `prompts/` and `config/actions/`. Do not use **Plugins > Import Old Content** for this mod's files — that copy would hide later updates.
- [Leash Framework (Nexus 187303)](https://www.nexusmods.com/skyrimspecialedition/mods/187303) , [Leash Framework (Sexlab 50377)](https://www.loverslab.com/files/file/50377-leash-framework/) — `Leash.esm` and `SKSE\Plugins\LeashFramework.dll`. **1.1.8 or newer** to keep a worn collar (e.g. Devious Devices) on while leashed; setting **Keep worn collars**, on by default. With older versions the leash replaces the collar.
- SKSE, Address Library (matching your game version)

Optional:

| Plugin | Adds |
| --- | --- |
| [Magelight UI](https://www.nexusmods.com/skyrimspecialedition/mods/193303) (0.30.1 or newer) | Provides UI for hotkey `\` leash panel (enable/remap in SkyrimNet WebUI). YAML actions work without it. |
| [Devious Devices](https://www.loverslab.com/topic/69936-devious-devices-framework-developmentbeta) files (Assets or [DD NG](https://www.loverslab.com/files/file/29779-devious-devices-ng/)) | Standing struggle clips by body part: neck `DDCollarStruggle01`, wrists `DDRegCuffsFrontStruggle02`, waist `DDChastityBeltStruggle01`. ESMs not required. SexLab not required. Without the files, struggle stays on vanilla `IdleNervous`. |
| [Open Animation Replacer](https://www.nexusmods.com/skyrimspecialedition/mods/92109) | Ties the hands in front for a wrist leash, even if another mod (e.g. ZaZ Animation Pack) changes the bound pose to behind the back. Pose from [Bound hands - Helgen attack](https://www.nexusmods.com/skyrimspecialedition/mods/89247) by samuelga24. |

**Devious Devices animations:** Enable the DD *mod* so its animation folders are in the VFS, uncheck every DD plugin (`Assets` / `Integration` / `Expansion`), and rebuild FNIS/Nemesis/Pandora. Do not enable those ESMs unless you want full DD — that needs SexLab and the rest of DD’s masters. Neck `DDCollarStruggle01` is DD NG’s FNIS set; classic Assets still covers wrists and waist. Missing events keep `IdleNervous`.

The FOMOD installer **refuses to install** unless `Leash.esm` is active.

Load `SkyrimNet_Leashed.esp` after `Leash.esm`. Enable the mod in MO2 or Vortex.

Leash apply still needs leash bones on the target (Leash.esm armor / SMP node names). See the Leash Framework Nexus page. If you are in first person when a collar is put on you, switch to third person — first-person armor 3D has no leash nodes. On VR the mod never forces third person; a leash that needs it fails and is narrated instead. Argonian and Khajiit collars from Leash.esm often never attach those nodes; the leash is skipped and narrated instead of hanging invisibly. 

---
### Leash panel hotkey

The panel hotkey is **off by default**. Enable it in SkyrimNet’s WebUI under **Settings → Plugins → SkyrimNet_Leashed**.

SkyrimNet_SexLab’s Start Sex SkyMessage also has a **leash** button when `SkyrimNet_Leashed.esp` is loaded. That opens this same panel even if the Leashed hotkey is off.

SexLab’s PrismaUI Target Menu gets a **leash** option from this zip (`SKSE/Plugins/SkyrimNet_SexLab/webui/TargetMenu/Actor/options/0700_leashed_panel.json` plus `PrismaUI/views/SkyrimNet_SexLab/panels/leashed.js`). It opens a leash panel inside SexLab’s menu, seeded to the Target Menu actor, showing whether they are leashed, tied, or free. Picking a body part with no mesh for the current type switches the type to one that has it (wrists to chain, waist to rope).

With Magelight UI installed and the hotkey on, `\` opens a vertical leash panel in the same cascade style as SexLab’s Target Menu: **Start** and style on top, then subject, leashed, status, action, and (for a new leash) distance, type, and body rows. Each row opens columns to the right; Escape closes one column at a time, then the panel, and `\` closes the panel at once. Actions depend on whether the selected leashed actor is already collared, and picking the last item in an action branch (a holder or tie point) starts it at once. If **body** is wrists, **type** is locked to chain.

| Target | Verb | Extra choices |
| --- | --- | --- |
| Unleashed | leash | distance, type, body location, holder |
| Unleashed | leash to | distance, type, body location, tie location |
| Leashed | unleash | — (removes the collar) |
| Leashed | let hang | — (collar stays on, nothing holds or ties it) |
| Leashed | tie to | location |
| Leashed | give to | holder |

Press `\` again or Escape to close. The game pauses while the panel is focused.

**Unleash on this panel is full power**, including the player's own collar: pick yourself as the leashed actor (the default when you are leashed and not aiming at someone else) and **unleash** still disconnects and takes the collar off. **let hang** drops or unties the other end and leaves the leash dangling. LLM `leashed_escape` never does that.

Remap the key and default **distance** / **type** / **body part** / **tie point** in the same plugin page. Distance tokens have a **settle** (stop gap) and a **catch-up** bound; while the holder walks, follow sits 40% of the way between them. SkyrimNet_SexLab’s Start Sex hotkey also defaults to `\` but is off unless you turn it on — do not bind both to the same key.

**Skyrim VR (experimental, untested — please report how it works):** with the hotkey enabled, **Grip + Stick click** opens or closes the panel (Magelight UI's VR support; point with the laser, B / Y closes). Change the button, the held modifier and the hand under **VR panel button** in the same plugin page; changes apply on the next load. SkyrimNet_SexLab's menu defaults to Grip + A, so the two don't clash.

**Dragging events:** while a leash yank keeps someone knocked down and dragged along the ground, a short-lived event tells nearby NPCs about it, the first at once and then every **Dragging event interval** seconds (default 5, 0 turns it off).

**Injury Engine (optional):** with it installed, a yank that knocks someone down adds Injury Engine *falling* scrapes and each second dragged adds *leash_dragging* abrasions (`SKSE/Plugins/Injury_Engine/injuries/leash_dragging.json` ships with this mod). Both are torture damage: they heal over time and never kill. Turn it off with **Falling hurts (Injury Engine)**.

### Actions

Three categories plus one root-level action.

| Param | Values |
| --- | --- |
| Style | `forcefully` \| `normally` \| `gently` |
| Distance | `tight` \| `short` \| `middle` \| `long` |
| Type | `chain` \| `rope` \| `magic` |
| Body part | `neck` \| `wrists` \| `waist` |
| Tie point | `floor` \| `left` \| `back` \| `front` \| `right` \| `wall` |

| Distance | Settle | Catch-up | Follow (while walking) |
| --- | --- | --- | --- |
| `tight` | 50 | 120 | ~78 |
| `short` | 90 | 220 | ~142 |
| `middle` | 150 | 380 | ~242 |
| `long` | 240 | 580 | ~376 |

Settle is how close they stand when the holder stops. Catch-up is the yank bound. Existing plugin-menu catch-up overrides are kept; settle keys are new.

**Wrists is chain only** — Papyrus and the panel force type to `chain`. Distance picks the hand-chain armor: tight/short `Leash_hand_chain`, middle `Leash_hand_chain_long`, long `Leash_hand_chain_xlong` (falls back to the standard mesh if a form is missing). Holder and give-receiver may be `None` to leave the leash hanging from the collared actor (not tied to a world point). Take still picks that leash up.

**Root actions** (no category parent; `leashed_none_*`)

| Action | Effect |
| --- | --- |
| leashed_none_target_unleash | Speaker unclips a nearby collared actor (including someone held by a third party). Never the speaker themselves. |
| leashed_none_struggle_stop | Collared speaker who is already struggling gives up and returns to default stance. Opposite of Escape. |

**leashed_leashSubject** (you leash someone)

| Action | Effect |
| --- | --- |
| leashed_leash_target | Speaker leashes the target. Holder is the speaker, another nearby actor, or None (dangling). Wrists uses the chain hand mesh and prisoner cuffs / bound-standing idle. |
| leashed_leash_tie_target | Speaker ties an unleashed target to a world point. |
| leashed_leash_refused_target | A nearby actor is able to stop the speaker from leashing them (not merely unwilling). |

**leashed_leashLeashed** (you get leashed)

| Action | Effect |
| --- | --- |
| leashed_leash_speaker | A nearby actor leashes the speaker. Holder is that actor or None. Speaker must not already be leashed. |
| leashed_leash_refused_speaker | Speaker is able to stop a nearby actor from leashing them (not merely unwilling). |

**leashed_change** (move an existing leash)

| Action | Effect |
| --- | --- |
| leashed_change_take_target | Speaker takes a collared actor's leash. |
| leashed_change_take_speaker | A nearby actor takes the speaker's leash. Speaker must be leashed. |
| leashed_change_give_target | Speaker gives a collared actor's leash to another nearby actor, or to None (drops it). |
| leashed_change_give_speaker | A nearby actor gives the speaker's leash to another nearby actor, or to None. |
| leashed_change_tie_target | Speaker re-ties a collared actor's leash to a world point. |
| leashed_change_tie_speaker | A nearby actor re-ties the speaker's leash to a world point. |

**leashed_escape** (try to get free of your own leash)

| Action | Effect |
| --- | --- |
| leashed_escape_struggle | Collared speaker starts struggling: looping `IdleNervous` while standing (optional DD clip by body part if those FNIS events are registered). Ends on `leashed_none_struggle_stop`, any pull (including ordinary following, so an actor-held NPC only struggles while the holder stands still), a ragdoll or knockdown, or unclip. Always ends after **Maximum Struggle period** (`leash.escape.maxDuration`, default 7 s), and at once when SexLab, OStim, furniture, a kill move, or a mount takes over the actor (that stop leaves the other mod's animation alone). Either way a `leash` event says they stop struggling. Will not start on an actor another mod controls, or one that is knocked down or being pulled. First line is DirectNarration. The leash does not come off. |

**Enable struggle** in SkyrimNet’s plugin menu (`leash.escape.enabled`, on by default) shows this category. Off hides Escape struggle from the LLM and stops anyone already looping.

Children may be leashed. Free self-unleash is **not** an LLM action — NPCs cannot pick `leashed_escape` and come off. The player still can: the `\` panel **unleash** verb fully unclips, including the player's own leash. `leashed_escape_struggle` only plays an idle and narrates; a later minigame will be the NPC self-free path.

Higher importance uses SkyrimNet DirectNarration so nearby NPCs react immediately; lower importance records a `leash` event for context without interrupting speech. If the player is not the subject, leashed actor, or holder and has no line of sight on the leashed actor, the line is always an event.

| Importance | Lines | Narration |
| --- | --- | --- |
| 1 | Apply, take, give, tie, refuse, unleash, or start struggling while the player is subject, leashed, holder, or give-receiver | Always DirectNarration |
| 2 | Those same actions without the player, a ragdoll stumble, stop struggling, or a later struggle beat while the speech queue is empty | DirectNarration if SkyrimNet’s speech queue is empty, otherwise a `leash` event |
| 3 | Taut (non-ragdoll) pull, an in-progress struggle pulse, or a later struggle beat / stop struggling while the speech queue is busy | Short-lived `leash` event (taut and struggle pulse) or a `leash` event (optional) |

## Build from clone

Prerequisites: Git, Visual Studio 2022 (Desktop C++), CMake 3.21+, [vcpkg](https://github.com/microsoft/vcpkg) with `VCPKG_ROOT` set. Use an “x64 Native Tools” / Developer PowerShell prompt so `cl.exe` is on PATH.

```text
git clone --recurse-submodules https://github.com/GoodProvider/SkyrimNet_Leash.git
cd SkyrimNet_Leash
```

If you already cloned without submodules:

```text
git submodule update --init --recursive
```

Later updates:

```text
git pull
git submodule update --init --recursive
git submodule update --remote --merge
```

### Papyrus

VS Code / Cursor task **`compile: papyrus`** (`papyrus.exe compile -nocache`: `Scripts/Source` → `Scripts`, headers from `Headers/`, the Leash Framework, SkyrimNet-GamePlugin, and SKSE64). `compile: pyro` (`skyrimse.ppj`) remains as a fallback.

### SKSE plugin

VS Code / Cursor tasks **`CMake: Configure (Debug)`** then **`CMake: Build SKSE (Debug)`**, or CLI:

```text
cd SKSE_Source
cmake --preset debug
cmake --build --preset build-debug
```

Release: `--preset release` / `build-release`.

Those tasks copy `SkyrimNet_Leashed.dll` to `SKSE/Plugins/`. If `SKYRIM_MODS_FOLDER` is set to your MO2 mods folder, CMake also deploys into `SKYRIM_MODS_FOLDER/SkyrimNet_Leashed/SKSE/Plugins/`.

Confirm the mod folder contains:

- `SKSE/Plugins/SkyrimNet_Leashed.dll`
- `SKSE/Plugins/SkyrimNet/external/goodprovider.leashed/` (actions + prompts + `manifest.json`)
- `SKSE/Plugins/SkyrimNet/config/actions/` and `SKSE/Plugins/SkyrimNet/prompts/` (pre-0.25 copies; edit the plugin then run `tools/sync_legacy_skyrimnet_content.py`)
- `SKSE/Plugins/SkyrimNet/config/plugins/SkyrimNet_Leashed/manifest.yaml`
- `Magelight/SkyrimNet_Leashed/views/panel/index.html`
- `PrismaUI/views/SkyrimNet_SexLab/panels/leashed.js` (SexLab overlay, read by SexLab under either UI host)
- `SkyrimNet_Leashed.esp`
- compiled `Scripts/SkyrimNet_Leashed_Actions.pex`, `Scripts/SkyrimNet_Leashed_PlayerAlias.pex`, and `Scripts/SkyrimNet_Leashed_Native.pex`

### ESP from Spriggit

`Spriggit/SkyrimNet_Leashed/` is the ESP source. Deserialize with Spriggit when you need a binary `.esp`:

```text
dotnet tool run spriggit deserialize -i Spriggit/SkyrimNet_Leashed -o SkyrimNet_Leashed.esp
```

### Package

`make release` stamps FOMOD from `Makefile` `VERSION` and packs `versions/SkyrimNet_Leashed ${VERSION}.7z` (no PDBs). GitHub Actions **Package** (`workflow_dispatch`) builds Release SKSE and uploads that zip as a private artifact for MO2 playtesting, plus a separate PDB artifact. Play the zip before tagging.
