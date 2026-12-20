Scriptname SkyrimNet_Leashed_Native Hidden

;/
Native helpers implemented by SkyrimNet_Leashed.dll.

LeashFramework exposes its leash table only through Papyrus, so the SKSE side cannot ask
it who holds a given leash. These functions let the Papyrus side push the authoritative
holder reported by LeashFramework.GetLeashHolder into the plugin, which serves it to
SkyrimNet decorators and character bios.
/;

;/
Records holder as the actor holding leashed's leash, plus the kind, distance, and body-part
tokens used in character bios.

Pass None for holder to record a holderless leash. tied true is a world-position anchor;
tied false is a dangling (unheld) collar. A non-None holder ignores tied.

kind: chain, rope, magic, or holder_shield. leashDistance: tight, short, middle, or long.
bodyPart: neck, wrists, or waist. Empty strings are allowed when the values are not yet known.
/;
Function NotifyLeash(Actor holder, Actor leashed, String kind, String leashDistance, String bodyPart, Bool tied) Global Native

;/
Drops the recorded holder for leashed.
/;
Function NotifyUnleash(Actor leashed) Global Native

;/
True while who's recorded leash is on the wrists: weapons, torches and shields are refused.
/;
Bool Function HandsBlocked(Actor who) Global Native

;/
Lifts that block while the wrists are being untied, before the record itself is dropped.
/;
Function FreeHands(Actor who) Global Native

;/
Keeps a standalone rope's mesh alive for a moment after LeashFramework lets go of it, which
otherwise can crash the renderer. Call right before ending or replacing leashed's leash.
Does nothing when there is no standalone rope.
/;
Function HoldRope(Actor leashed) Global Native

;/
Marks who as currently in the looping struggle idle, or clears that mark.
/;
Function NotifyStruggle(Actor who, Bool struggling) Global Native

;/
Whether Escape struggle is on in the SkyrimNet plugin menu (leash.escape.enabled).
Unknown values use true.
/;
Bool Function StruggleEnabled() Global Native

;/
True when new leashes should be standalone ropes (LeashFramework.ApplyStandalone*): the plugin
menu's leash.standalone is on (default) and LeashFramework.dll is 1.1.8 or newer.
/;
Bool Function StandaloneLeash() Global Native

;/
Seconds between optional DirectNarration lines while struggling. Reads the SkyrimNet
plugin config (leash.escape.narrationInterval). Unknown or out-of-range values use 5.
/;
Float Function StruggleNarrationInterval() Global Native

;/
Minimum seconds between struggle DirectNarration lines. Reads the SkyrimNet
plugin config (leash.escape.cooldown). Unknown or out-of-range values use 20.
/;
Float Function StruggleCooldown() Global Native

;/
Seconds before a struggle always ends on its own with a "stops struggling" leash event.
Reads leash.escape.maxDuration. Unknown or out-of-range values use 7.
/;
Float Function StruggleMaxDuration() Global Native

;/
Seconds between short-lived "being dragged" events while a knocked-down actor is dragged.
Reads leash.dragEventInterval; 0 = off. Unknown or out-of-range values use 5.
/;
Float Function DragEventInterval() Global Native

;/
True when Injury Engine is installed (with External_Damage) and the setting
leash.injuryengine.fallDamage is on.
/;
Bool Function InjuryEngineFallDamage() Global Native

;/
count Injury Engine hits of injury type type ("falling", "leash_dragging") on victim,
dispatched to Injury_Engine_Main.External_Damage. The hits are always applied.
narrate: Injury Engine's torture narration rules (a DirectNarration or a short-lived event),
with cause ("Bob yanks Nina off her feet") leading its own text; false is silent.
False when Injury Engine is missing, the setting is off, or the call was not dispatched.
If External_Damage rejects a narrated hit (-1), mod event SkyrimNet_Leashed_InjuryRejected
(strArg = cause, sender = victim) hands the cause back to be narrated here.
/;
Bool Function InjuryEngineInjure(Actor victim, String type, Int count, Actor attacker = None, String cause = "", Bool narrate = true) Global Native

;/
Folds value to lower case and collapses every run of spaces, tabs, hyphens, and
underscores into a single underscore, with leading and trailing separators removed.

Used to normalize the free-text style and leash type tokens supplied by the LLM.
/;
String Function NormalizeToken(String value) Global Native

;/
Settle (minLength) in game units for tight, short/close, middle, or long.
Reads the SkyrimNet plugin config; unknown tokens use middle. Clamped to DistanceMax.
/;
Float Function DistanceMin(String leashDistance) Global Native

;/
Catch-up (maxLength) in game units for tight, short/close, middle, or long.
Reads the SkyrimNet plugin config; unknown tokens use middle.
/;
Float Function DistanceMax(String leashDistance) Global Native

;/
Maps a measured maxLength back to tight, short, middle, or long by nearest
configured length.
/;
String Function DistanceFromLength(Float maxLength) Global Native

;/
Logs every third-person node whose name contains "Leash", plus how many of those
sit under NPC Neck, NPC Spine1, and NPC Spine2. Used to diagnose Framework bind.
/;
Function TraceLeashBones(Actor who) Global Native

;/
True when the actor's third-person 3D has any node whose name contains "Leash".
Framework bind needs Leash1 children under the parent bone; IsEquipped is not enough.
/;
Bool Function HasLeashBones(Actor who) Global Native

;/
A worn armor from a plugin other than Leash.esm whose model is a LeashFramework mesh
(Leash\*.nif, e.g. DOM's DOMLeashNeckChain). None if the actor wears none.
/;
Armor Function ForeignLeashMesh(Actor who) Global Native

;/
For an armor ForeignLeashMesh returned: "chain" / "magic" / "rope" and "neck" / "waist" / "wrists",
read from its nif name. "" for any other armor.
/;
String Function LeashMeshKind(Armor leashArmor) Global Native
String Function LeashMeshBody(Armor leashArmor) Global Native

;/
True when running under Skyrim VR. Third person is unavailable there, so callers must not force it.
/;
Bool Function IsVR() Global Native

;/
True when any slot in slotMask (Armor.GetSlotMask) is listed in DeviousDevices.ini
[DeviceHider] aiHiderOverrideSlots, so DD NG's hider leaves that armor visible on bound NPCs.
Read once per game session, as DD does. False without the ini.
/;
Bool Function DDHiderOverridesSlotMask(Int slotMask) Global Native

;/
True when who has loaded 3D and is ragdolled or in any knock state other than normal
(knockdown, get-up, explode). Animation events sent in that state can stop the actor
from ever getting up.
/;
Bool Function IsKnockedDown(Actor who) Global Native

;/
True while LeashFramework is pulling who: between LeashFramework_OnActorPulled and
LeashFramework_OnActorStopPull. Set natively, ahead of the Papyrus handlers. Not saved.
/;
Bool Function IsBeingPulled(Actor who) Global Native

;/
Raw KNOCK_STATE_ENUM value for who (0 normal, 1 explode, 2 explode lead-in, 3 out,
4 out lead-in, 5 queued, 6 get-up, 7 down, 8 wait for task queue). -1 when who is None
or has no 3D. For logs.
/;
Int Function KnockState(Actor who) Global Native

;/
Shows the Magelight UI leash panel (same as the panel hotkey open path). Does not
require leash.controls.hotkeyEnabled. No-ops if Magelight UI is missing or no save
is loaded.
/;
Function OpenPanel() Global Native

;/
Shows the Magelight UI leash panel seeded to leashed, with layout ("vertical" or empty)
and verb ("leash" / "unleash" / empty). Defers Show to the next SKSE task so a
caller that is about to hide another overlay (SexLab TargetMenu) can Unfocus first.
/;
Function OpenPanelFor(Actor leashed, String layout, String verb) Global Native

;/
Leash status from the plugin's own tracking (leashed faction or a pair recorded via
NotifyLeash), the same check the hotkey panel uses. '' = not leashed, 'world' = no
holder, '<holderFormId>|<holderName>' = held.
/;
String Function LeashStatus(Actor leashed) Global Native
