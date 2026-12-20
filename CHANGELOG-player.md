## [0.5.3](https://github.com/GoodProvider/SkyrimNet_Leash/releases/tag/0.5.3)

- Collars from Devious Devices stay on when leashed (needs Leash Framework 1.1.8 or newer).
- New setting **Keep worn collars (standalone leash)**, on by default.
- Wrist leash: hands are tied in front (needs Open Animation Replacer).
- Wrist leash: no weapons, torches or shields until unleashed; held items are then given back.
- Neck and waist leashes now start at the collar or the front of the waist.
- Another mod's leash mesh (e.g. Diary of Mine) counts as a leash, and **unleash** removes it.
- Actors held on a leash by another mod can no longer be re-leashed or taken.
- SexLab Target Menu leash panel: **unleash** is preselected for a leashed actor.
- Guards against a crash when unleashing.
- SeverActions outfits should no longer take the leash off (restart the game after installing).

## [0.5.2](https://github.com/GoodProvider/SkyrimNet_Leash/releases/tag/0.5.2)

- Leash panels: **unleash** now always takes the collar off; it no longer sometimes stays dangling.
- Leash panels: new **let hang** leaves the collar on with nothing holding or tying the other end.
- SexLab Target Menu leash panel: an NPC wearing a collar from another mod (e.g. Diary of Mine) now shows as dangling and offers **unleash** and **let hang**.
- **let hang** stops a struggle and no longer repeats a "leash comes loose" line a few seconds later.

## [0.5.1](https://github.com/GoodProvider/SkyrimNet_Leash/releases/tag/0.5.1)

- NPCs on a wrist leash now play the Devious Devices cuffs struggle instead of just fidgeting.
- Wrist struggle needs the classic DD animation files and an FNIS/Nemesis/Pandora rebuild.
- SexLab Target Menu leash panel: wrists and waist are always pickable; the type switches to match.

## [0.5.0](https://github.com/GoodProvider/SkyrimNet_Leash/releases/tag/0.5.0)

## Magelight UI 
We have moved to Magelight UI to bring this inline with SkyrimNet
- The `\` leash panel now needs Magelight UI instead of PrismaUI. Without it the panel is off; everything else still works.

## VR support
- Skyrim VR (untested, please report): Grip + Stick click opens or closes the leash panel.
- VR: needs the panel hotkey on; change the chord in Controls. Point with the laser; B / Y closes.


## Struggling
- NPCs stop struggling as soon as the leash pulls them, including when they start following you. They only struggle while you stand still.
- NPCs no longer start struggling while knocked down or being dragged.
- Should fix a long freeze when tabbing back in and a small stutter every 3/4 second in busy areas.

## Bug Fixes 
- Leashes that no longer exist are cleared when you load a save, so NPCs stop mentioning them.
- After loading a save from an earlier session, leash pull lines and injuries no longer stop for a while.
- Changing a neck or waist leash to wrists no longer leaves the old leash on.
- NPCs far away, including leashed NPCs left in another area, no longer show up as nearby.
- Loading a save no longer narrates a downed NPC as being dragged.
- Typing `\` in the console no longer opens the leash panel.

## [0.4.4](https://github.com/GoodProvider/SkyrimNet_Leash/releases/tag/0.4.4)

- Leashing a fresh Diary of Mine captive no longer fights DOM's pose (needs SkyrimNet DOM update).
- The leash no longer tries to "unstick" an NPC that DOM is posing, tying, or holding cowering.
- NPCs who are already leashed are not leashed again every few lines.

## [0.4.3](https://github.com/GoodProvider/SkyrimNet_Leash/releases/tag/0.4.3)

### Injury Engine (optional plugin support) 

- Optional Injury Engine: being yanked off your feet scrapes you, dragging adds abrasions. They heal, never kill.
- With Injury Engine, the yank and its scrapes are narrated as one line (setting "Falling hurts").
- NPCs notice when someone is dragged along by a leash (setting "Dragging event interval").

### NPC Struggling 

- Struggling against a leash stops on its own after 7 seconds (setting "Maximum Struggle period"). It also stops right away when OStim, SexLab, furniture, or a mount takes over the NPC, so their animation is not interrupted.

## [0.4.2](https://github.com/GoodProvider/SkyrimNet_Leash/releases/tag/0.4.2)

- The leash panel (`\` hotkey) is now a vertical menu like SexLab's Target Menu.
- SexLab's Target Menu has a leash option: leash, tie, give, or unleash from there.
- If a leash won't fit (Argonian, Khajiit), the mod tries other leashes, closest match first.
- Devious Devices-bound NPCs keep a visible leash; an optional patch shows collars and ropes.
- Optional beast-race plugin shows leash meshes on Argonians and Khajiit.
- Leashed NPCs knocked down no longer stay stuck on the ground; they get up or are reset.
- When a holder-less leash comes undone, the narration matches what you see.
- On VR the mod never forces third person; a leash that needs it fails and is narrated.
- Spoken lines say "middle length" and so on, so distances are not read as leash types.
- Built on CommonLibVR 4.39.5, so match your Address Library to your game version. Now MIT licensed.
