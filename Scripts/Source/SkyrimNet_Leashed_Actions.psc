Scriptname SkyrimNet_Leashed_Actions extends Quest

Float Property PullCooldown = 8.0 Auto Hidden
Float Property NarrateSuppressWindow = 2.0 Auto Hidden

Actor[] CachedLeashed
Actor[] CachedHolders
String[] CachedKinds
String[] CachedBodyParts
String[] CachedDistances
String[] CachedStyles
Bool[] CachedTied
Int[] CachedArmorCounts
; True for a standalone rope (LeashFramework.ApplyStandalone*): no Leash.esm item was equipped.
Bool[] CachedStandalone
; What StripHands took out of each hand (weapon, torch, shield or spell); given back when the wrists are untied.
Form[] StrippedLeft
Form[] StrippedRight
Float[] LastPullTimes
Float[] LastTautTimes
Actor[] SuppressActors
Float[] SuppressTimes
Actor[] StrugglingActors
Float[] StruggleLastNarrate
Float[] StruggleStarted
; Other animation controllers struggle yields to; resolved on init / load (see ResolveControllers).
Faction SexLabAnimatingFaction
Bool OStimLoaded
Faction DOMActionPosing
Faction DOMActionTied
Faction DOMActionFleeing
Actor[] DownedActors
Float[] DownedStarted
Float[] DownedStuckTime
Int[] DownedStage
; Position at the last downed tick (drag detection) and the last "being dragged" event time.
Float[] DownedLastX
Float[] DownedLastY
Float[] DownedLastZ
Float[] DownedLastDragEvent
Bool DeviceHiderHintShown
; Set by TryApplyToHolder when the mesh was fine but LeashFramework's apply returned false.
Bool FrameworkRefused
; Set by ApplyDangling when standalone mode found the dangling mesh's slot taken (e.g. a DD collar)
; and released the leash instead of hanging it.
Bool DanglingBlocked
; DHLP (dhlp-Suspend / dhlp-Resume): another mod has suspended others for a player scene.
Bool DhlpSuspended
; Our own player sequences: open holds, and whether the Suspend in force is ours.
Int DhlpHolds
Bool DhlpSentByUs
Bool StruggleDhlpHeld

Event OnInit()
    EnsureCache()
    RegisterLeashEvents()
EndEvent

Function RegisterLeashEvents()
    UnregisterForModEvent("LeashFramework_OnLeash")
    UnregisterForModEvent("LeashFramework_OnUnleash")
    UnregisterForModEvent("LeashFramework_OnActorPulled")
    UnregisterForModEvent("LeashFramework_OnActorRagdollPulled")
    UnregisterForModEvent("SkyrimNet_Leashed_OpenPanel")
    UnregisterForModEvent("SkyrimNet_Leashed_InjuryRejected")
    UnregisterForModEvent("dhlp-Suspend")
    UnregisterForModEvent("dhlp-Resume")

    ; A save made mid-scene must not leave us suspended (or holding a Suspend) forever.
    DhlpSuspended = false
    DhlpHolds = 0
    DhlpSentByUs = false
    StruggleDhlpHeld = false
    RegisterForModEvent("dhlp-Suspend", "OnDhlpSuspend")
    RegisterForModEvent("dhlp-Resume", "OnDhlpResume")
    RegisterForModEvent("LeashFramework_OnLeash", "OnLeashFrameworkLeash")
    RegisterForModEvent("LeashFramework_OnUnleash", "OnLeashFrameworkUnleash")
    RegisterForModEvent("LeashFramework_OnActorPulled", "OnLeashFrameworkPulled")
    RegisterForModEvent("LeashFramework_OnActorRagdollPulled", "OnLeashFrameworkRagdollPulled")
    RegisterForModEvent("SkyrimNet_Leashed_OpenPanel", "OnLeashedOpenPanel")
    RegisterForModEvent("SkyrimNet_Leashed_InjuryRejected", "OnLeashedInjuryRejected")
    ResolveControllers()
    ResetSavedClocks()
    RepushCachedPairs()
    RepushStruggling()
EndFunction

; Real time restarts each launch, so a saved time can be ahead of now. "now - saved" then stays
; negative: IsSuppressed reads true and cooldowns never expire until the new clock catches up.
Function ResetSavedClocks()
    EnsureCache()
    Float now = Utility.GetCurrentRealTime()
    Int i = 0
    while i < CacheSize()
        LastPullTimes[i] = 0.0
        LastTautTimes[i] = 0.0
        SuppressActors[i] = None
        SuppressTimes[i] = 0.0
        DownedLastDragEvent[i] = 0.0
        if DownedActors[i]
            ; Saved position and stuck counters predate the load: a settled ragdoll would read
            ; as a drag, and a stuck watch would resume near its 8 s / 14 s step.
            DownedStarted[i] = now
            DownedStuckTime[i] = 0.0
            DownedStage[i] = 0
            DownedLastX[i] = DownedActors[i].GetPositionX()
            DownedLastY[i] = DownedActors[i].GetPositionY()
            DownedLastZ[i] = DownedActors[i].GetPositionZ()
        endif
        i += 1
    endwhile
EndFunction

; Our own Suspend / Resume echo back here with sender == self; only other mods' count.
Event OnDhlpSuspend(String eventName, String strArg, Float numArg, Form sender)
    if sender == self as Form
        return
    endif
    DhlpSuspended = true
    Debug.Trace("[SkyrimNet_Leashed] DHLP suspend received")
EndEvent

Event OnDhlpResume(String eventName, String strArg, Float numArg, Form sender)
    if sender == self as Form
        return
    endif
    DhlpSuspended = false
    Debug.Trace("[SkyrimNet_Leashed] DHLP resume received")
EndEvent

Bool Function DhlpBlocks(Actor a, Actor b)
    if !DhlpSuspended
        return false
    endif
    Actor player = Game.GetPlayer()
    return (a && a == player) || (b && b == player)
EndFunction

; Suspends other DHLP mods while a short sequence touches the player. Returns whether a hold
; was taken; pass that to DhlpEnd. Never sends Suspend over another mod's suspension.
Bool Function DhlpBegin(Actor a, Actor b)
    Actor player = Game.GetPlayer()
    if !((a && a == player) || (b && b == player))
        return false
    endif
    if DhlpHolds <= 0
        if DhlpSuspended
            return false
        endif
        DhlpHolds = 0
        DhlpSentByUs = true
        SendModEvent("dhlp-Suspend")
    endif
    DhlpHolds += 1
    return true
EndFunction

; Resumes only a suspension we sent, and not if another mod suspended meanwhile.
Function DhlpEnd(Bool held)
    if !held
        return
    endif
    DhlpHolds -= 1
    if DhlpHolds > 0
        return
    endif
    DhlpHolds = 0
    if DhlpSentByUs
        DhlpSentByUs = false
        if !DhlpSuspended
            SendModEvent("dhlp-Resume")
        endif
    endif
EndFunction

; A Leash Framework leash with no record of ours: another mod holds or ties it. A worn leash
; mesh with no Framework leash (e.g. DOM's leftover Neck Chain) is not foreign: SNL adopts it.
Bool Function HasForeignLeash(Actor a)
    if a == None || FindLeashedIndex(a) >= 0
        return false
    endif
    return LeashFramework.IsLeashed(a)
EndFunction

; Apply-side guard for LLM and panel calls alike: the LLM can name actors the target list hid.
Bool Function RefuseApply(String fn, Actor leashed, Actor holder)
    if HasForeignLeash(leashed)
        Debug.Trace("[SkyrimNet_Leashed] " + fn + " refused: " + ActorLabel(leashed) + " is leashed by another mod")
        Debug.Notification(ActorLabel(leashed) + "'s leash belongs to another mod.")
        return true
    endif
    Actor current = None
    if leashed
        current = LeashFramework.GetLeashHolder(leashed)
        if current == None
            current = CachedHolder(leashed)
        endif
    endif
    if DhlpBlocks(leashed, holder) || DhlpBlocks(current, None)
        Debug.Trace("[SkyrimNet_Leashed] " + fn + " refused: DHLP suspended (another mod's player scene)")
        return true
    endif
    return false
EndFunction

Event OnLeashedOpenPanel()
    SkyrimNet_Leashed_Native.OpenPanel()
EndEvent

; Injury Engine rejected a hit whose cause line was held back for it (see OnLeashFrameworkRagdollPulled).
Event OnLeashedInjuryRejected(String eventName, String strArg, Float numArg, Form sender)
    Actor leashed = sender as Actor
    if leashed && strArg != ""
        Actor holder = PullHolder(leashed)
        Narrate(strArg, holder, leashed, "stumble", leashed, holder)
    endif
EndEvent

Function TM_OpenLeash(Actor speaker, Actor target)
    SkyrimNet_Leashed_Native.OpenPanelFor(target, "vertical", "leash")
EndFunction

Function TM_OpenUnleash(Actor speaker, Actor target)
    SkyrimNet_Leashed_Native.OpenPanelFor(target, "vertical", "unleash")
EndFunction

Function RepushCachedPairs()
    EnsureCache()
    Int i = 0
    while i < CachedLeashed.Length
        Actor leashed = CachedLeashed[i]
        if leashed && ReconcileCachedPair(i)
            Actor holder = CachedHolders[i]
            Bool tied = CachedTied[i]
            String kind = CachedKinds[i]
            String bodyPart = CachedBodyParts[i]
            String distance = CachedDistances[i]
            SkyrimNet_Leashed_Native.NotifyLeash(holder, leashed, kind, distance, bodyPart, tied)
            if bodyPart == "wrists"
                ApplyWristBind(leashed)
            endif
        endif
        i += 1
    endwhile
EndFunction

; False when slot i no longer describes a real leash; the slot is then cleared. Framework restores
; its leashes from the co-save before OnPlayerLoadGame, so its answer is final here. Only a dangling
; leash is ours alone, and that exists only while its armor is worn.
Bool Function ReconcileCachedPair(Int i)
    Actor leashed = CachedLeashed[i]
    if LeashFramework.IsLeashed(leashed)
        return true
    endif
    Actor holder = CachedHolders[i]
    String kind = CachedKinds[i]
    String bodyPart = CachedBodyParts[i]
    if holder == None && !CachedTied[i]
        Armor worn = ArmorForKind(kind, bodyPart, CachedDistances[i])
        if worn && leashed.IsEquipped(worn)
            return true
        endif
        Debug.Trace("[SkyrimNet_Leashed] Forgetting dangling leash on " + ActorLabel(leashed) + ": its armor is no longer worn")
    else
        Debug.Trace("[SkyrimNet_Leashed] Forgetting leash on " + ActorLabel(leashed) + ": Framework has no such leash")
        UnequipPairArmor(holder, leashed, kind, bodyPart)
    endif
    ForgetPair(leashed)
    return false
EndFunction

Function RepushStruggling()
    EnsureCache()
    ; Real time restarts each launch, so a saved start time is meaningless after a load.
    Float now = Utility.GetCurrentRealTime()
    Int i = 0
    while i < StrugglingActors.Length
        Actor who = StrugglingActors[i]
        if who
            if !SkyrimNet_Leashed_Native.StruggleEnabled() || who.IsDead() || (!LeashFramework.IsLeashed(who) && FindLeashedIndex(who) < 0)
                EndStruggle(who, false)
            else
                StruggleStarted[i] = now
                StruggleLastNarrate[i] = now
                SkyrimNet_Leashed_Native.NotifyStruggle(who, true)
            endif
        endif
        i += 1
    endwhile
    RefreshUpdates()
EndFunction

; Leash Framework holds the first matching bone still and swings the rest. The worn neck and waist
; meshes have an extra Leash1_0 inside the torso, so match from Leash1_1_1, at the loop. The hand
; chains really start at Leash1_0. The world chains only have Leash1_1_*.
String Function LeashBoneMatch(String kind, String bodyPart)
    if IsHolderOwnedKind(kind) || NormalizeBodyPart(bodyPart) == "wrists"
        return "Leash1"
    endif
    return "Leash1_1"
EndFunction

; Papyrus requires a literal array size, so this is the one place the cache length lives.
Int Function CacheSize()
    return 32
EndFunction

Function EnsureCache()
    if CachedLeashed.Length != CacheSize()
        CachedLeashed = new Actor[32]
        CachedHolders = new Actor[32]
        CachedKinds = new String[32]
        CachedBodyParts = new String[32]
        CachedDistances = new String[32]
        CachedStyles = new String[32]
        CachedTied = new Bool[32]
        CachedArmorCounts = new Int[32]
        LastPullTimes = new Float[32]
        LastTautTimes = new Float[32]
    endif
    if CachedTied.Length != CacheSize()
        CachedTied = new Bool[32]
    endif
    if CachedArmorCounts.Length != CacheSize()
        CachedArmorCounts = new Int[32]
    endif
    if CachedStandalone.Length != CacheSize()
        CachedStandalone = new Bool[32]
    endif
    if StrippedLeft.Length != CacheSize()
        StrippedLeft = new Form[32]
        StrippedRight = new Form[32]
    endif
    if LastTautTimes.Length != CacheSize()
        LastTautTimes = new Float[32]
    endif
    if SuppressActors.Length != CacheSize()
        SuppressActors = new Actor[32]
        SuppressTimes = new Float[32]
    endif
    if StrugglingActors.Length != CacheSize()
        StrugglingActors = new Actor[32]
        StruggleLastNarrate = new Float[32]
    endif
    if StruggleStarted.Length != CacheSize()
        StruggleStarted = new Float[32]
    endif
    if DownedActors.Length != CacheSize()
        DownedActors = new Actor[32]
        DownedStarted = new Float[32]
        DownedStuckTime = new Float[32]
        DownedStage = new Int[32]
    endif
    if DownedLastX.Length != CacheSize()
        DownedLastX = new Float[32]
        DownedLastY = new Float[32]
        DownedLastZ = new Float[32]
        DownedLastDragEvent = new Float[32]
    endif
EndFunction

String Function ActorLabel(Actor who)
    if who == None
        return "someone"
    endif
    String n = who.GetDisplayName()
    if n == ""
        n = who.GetName()
    endif
    if n == ""
        return "someone"
    endif
    return n
EndFunction

String Function Possessive(Actor who)
    return ActorLabel(who) + "'s"
EndFunction

String Function PossessivePronoun(Actor who)
    if who == None
        return "their"
    endif
    ActorBase base = who.GetLeveledActorBase()
    if base == None
        base = who.GetActorBase()
    endif
    if base == None
        return "their"
    endif
    Int sex = base.GetSex()
    if sex == 1
        return "her"
    endif
    if sex == 0
        return "his"
    endif
    return "their"
EndFunction

Bool Function PlayerInFirstPerson(Actor who)
    if who == None
        return false
    endif
    return who == Game.GetPlayer() && Game.GetCameraState() == 0
EndFunction

; Leash.esm collars are human meshes. Argonian / Khajiit names (including vampires) for fail copy.
String Function BeastRaceLabel(Actor who)
    if who == None
        return ""
    endif
    Race r = who.GetRace()
    if r == None
        return ""
    endif
    String n = SkyrimNet_Leashed_Native.NormalizeToken(r.GetName())
    if StringUtil.Find(n, "argonian") >= 0
        return "Argonian"
    endif
    if StringUtil.Find(n, "khajiit") >= 0
        return "Khajiit"
    endif
    Race vanilla = Game.GetFormFromFile(0x13740, "Skyrim.esm") as Race
    if vanilla && r == vanilla
        return "Argonian"
    endif
    vanilla = Game.GetFormFromFile(0x8883A, "Skyrim.esm") as Race
    if vanilla && r == vanilla
        return "Argonian"
    endif
    vanilla = Game.GetFormFromFile(0x13745, "Skyrim.esm") as Race
    if vanilla && r == vanilla
        return "Khajiit"
    endif
    vanilla = Game.GetFormFromFile(0x88845, "Skyrim.esm") as Race
    if vanilla && r == vanilla
        return "Khajiit"
    endif
    return ""
EndFunction

String Function NormalizeKind(String leashType)
    String t = SkyrimNet_Leashed_Native.NormalizeToken(leashType)
    if t == "chain" || t == "neck_chain"
        return "chain"
    elseif t == "magic" || t == "magic_rope" || t == "runic" || t == "neck_magic"
        return "magic"
    elseif t == "holder_shield" || t == "shield"
        return "holder_shield"
    elseif t == "rope" || t == "body_rope" || t == "waist_rope" || t == "neck_rope" || t == "waist" || t == "body"
        return "rope"
    endif
    if t == ""
        return ""
    endif
    return "rope"
EndFunction

String Function NormalizeBodyPart(String bodyPart)
    String t = SkyrimNet_Leashed_Native.NormalizeToken(bodyPart)
    if t == "waist" || t == "body" || t == "body_rope" || t == "waist_rope" || t == "waist_chain" || t == "waist_magic"
        return "waist"
    endif
    if t == "wrists" || t == "wrist" || t == "hands" || t == "cuffs"
        return "wrists"
    endif
    if t == "neck" || t == "neck_rope" || t == "neck_chain" || t == "neck_magic" || t == "collar"
        return "neck"
    endif
    if t == ""
        return ""
    endif
    return "neck"
EndFunction

String Function NormalizeDistance(String leashDistance)
    String t = SkyrimNet_Leashed_Native.NormalizeToken(leashDistance)
    if t == "tight" || t == "tight_length"
        return "tight"
    elseif t == "short" || t == "close" || t == "short_length"
        return "short"
    elseif t == "long" || t == "long_length"
        return "long"
    elseif t == "middle" || t == "near" || t == "normal" || t == "medium" || t == "middle_length" || t == "medium_length"
        return "middle"
    endif
    if t == ""
        return ""
    endif
    return "middle"
EndFunction

String Function StyleWord(String style)
    String s = SkyrimNet_Leashed_Native.NormalizeToken(style)
    if s == "forceful" || s == "forcefully"
        return "forcefully"
    elseif s == "gentle" || s == "gently"
        return "gently"
    endif
    return "normally"
EndFunction

Float Function DistanceMin(String leashDistance)
    String d = NormalizeDistance(leashDistance)
    if d == ""
        d = "middle"
    endif
    return SkyrimNet_Leashed_Native.DistanceMin(d)
EndFunction

Float Function DistanceMax(String leashDistance)
    String d = NormalizeDistance(leashDistance)
    if d == ""
        d = "middle"
    endif
    return SkyrimNet_Leashed_Native.DistanceMax(d)
EndFunction

String Function DistanceFromLength(Float maxLength)
    return SkyrimNet_Leashed_Native.DistanceFromLength(maxLength)
EndFunction

String Function ParentBoneFor(String kind, String bodyPart)
    if kind == "holder_shield"
        return "NPC Spine2 [Spn2]"
    endif
    String b = NormalizeBodyPart(bodyPart)
    if b == "waist"
        return "NPC Spine1 [Spn1]"
    endif
    if b == "wrists"
        return "NPC Spine2 [Spn2]"
    endif
    return "NPC Spine2 [Spn2]"
EndFunction

String Function KindForDangling(String kind)
    if IsHolderOwnedKind(kind)
        return "rope"
    endif
    if kind == ""
        return "rope"
    endif
    return kind
EndFunction

; Wrists is chain only. Rope/magic wrist meshes do not exist. Distance picks the chain length armor.
String Function KindForBodyPart(String kind, String bodyPart)
    if NormalizeBodyPart(bodyPart) == "wrists"
        return "chain"
    endif
    return kind
EndFunction

String Function SpokenKind(String kind)
    if kind == "holder_shield"
        return "shield"
    endif
    return kind
EndFunction

; DirectNarration / bio copy: "middle" alone reads as a type, so say "middle length".
String Function SpokenDistance(String leashDistance)
    String d = NormalizeDistance(leashDistance)
    if d == ""
        return ""
    endif
    return d + " length"
EndFunction

Bool Function IsHolderOwnedKind(String kind)
    return kind == "holder_shield"
EndFunction

Actor Function MeshOwnerFor(Actor holder, Actor leashed, String kind)
    if IsHolderOwnedKind(kind)
        return holder
    endif
    return leashed
EndFunction

Armor Function WristArmorById(Int formId)
    return Game.GetFormFromFile(formId, "Leash.esm") as Armor
EndFunction

Bool Function IsWristChainArmor(Armor item)
    if item == None
        return false
    endif
    Armor standard = WristArmorById(0xD69)
    Armor longArmor = WristArmorById(0x1)
    Armor xlongArmor = WristArmorById(0x3)
    return (standard && item == standard) || (longArmor && item == longArmor) || (xlongArmor && item == xlongArmor)
EndFunction

Bool Function ActorWearsWristChain(Actor who)
    if who == None
        return false
    endif
    Armor standard = WristArmorById(0xD69)
    if standard && who.IsEquipped(standard)
        return true
    endif
    Armor longArmor = WristArmorById(0x1)
    if longArmor && who.IsEquipped(longArmor)
        return true
    endif
    Armor xlongArmor = WristArmorById(0x3)
    if xlongArmor && who.IsEquipped(xlongArmor)
        return true
    endif
    return false
EndFunction

; True while the actor wears one of the leashed-worn Leash.esm meshes (neck chain/magic/rope,
; waist rope, wrist chains). IsEquipped updates at once; leash bones lag until the 3D refreshes.
Bool Function WearsLeashArmor(Actor who)
    return WearsLeashArmorGlobal(who)
EndFunction

; Global form of WearsLeashArmor (LeashStatus is Global). Ids match ArmorForKind / WristArmorById:
; 0x806 neck chain, 0x2CE neck magic, 0x804 neck rope, 0x800 waist rope, 0xD69/0x1/0x3 wrist chains.
Bool Function WearsLeashArmorGlobal(Actor who) Global
    if who == None
        return false
    endif
    Int[] ids = new Int[7]
    ids[0] = 0x806
    ids[1] = 0x2CE
    ids[2] = 0x804
    ids[3] = 0x800
    ids[4] = 0xD69
    ids[5] = 0x1
    ids[6] = 0x3
    Int i = 0
    while i < ids.Length
        Armor a = Game.GetFormFromFile(ids[i], "Leash.esm") as Armor
        if a && who.IsEquipped(a)
            return true
        endif
        i += 1
    endwhile
    ; Another mod's copy of a Leash.esm mesh (e.g. DOM's Neck Chain) is a leash too.
    return SkyrimNet_Leashed_Native.ForeignLeashMesh(who) != None
EndFunction

; Takes off another mod's worn leash mesh so SNL's matching Leash.esm mesh replaces it
; (adopt) or nothing replaces it (unleash). The item stays in the inventory.
Function UnequipForeignLeashMesh(Actor who, String why)
    if who == None
        return
    endif
    Armor foreign = SkyrimNet_Leashed_Native.ForeignLeashMesh(who)
    if foreign == None
        return
    endif
    who.UnequipItem(foreign, false, true)
    Debug.Trace("[SkyrimNet_Leashed] " + why + " " + foreign.GetName() + " from " + ActorLabel(who))
EndFunction

Function UnequipWristChainArmors(Actor who, Armor keep, Int keepCount = 0)
    if who == None
        return
    endif
    Armor standard = WristArmorById(0xD69)
    Armor longArmor = WristArmorById(0x1)
    Armor xlongArmor = WristArmorById(0x3)
    Armor worn = None
    if standard && who.IsEquipped(standard)
        worn = standard
    elseif longArmor && who.IsEquipped(longArmor)
        worn = longArmor
    elseif xlongArmor && who.IsEquipped(xlongArmor)
        worn = xlongArmor
    endif
    if standard && standard != keep
        Int k = who.GetItemCount(standard)
        if standard == worn
            k = keepCount
        endif
        UnequipTypeArmor(who, standard, k)
    endif
    if longArmor && longArmor != keep
        Int k = who.GetItemCount(longArmor)
        if longArmor == worn
            k = keepCount
        endif
        UnequipTypeArmor(who, longArmor, k)
    endif
    if xlongArmor && xlongArmor != keep
        Int k = who.GetItemCount(xlongArmor)
        if xlongArmor == worn
            k = keepCount
        endif
        UnequipTypeArmor(who, xlongArmor, k)
    endif
EndFunction

Armor Function ArmorForWrists(String leashDistance)
    String d = NormalizeDistance(leashDistance)
    Int formId = 0xD69
    if d == "long"
        formId = 0x3
    elseif d == "middle"
        formId = 0x1
    endif
    Armor picked = WristArmorById(formId)
    if picked
        return picked
    endif
    return WristArmorById(0xD69)
EndFunction

Armor Function ArmorForKind(String kind, String bodyPart, String leashDistance)
    Int formId = 0x800
    if kind == "holder_shield"
        formId = 0xD69
    elseif bodyPart == "wrists"
        return ArmorForWrists(leashDistance)
    elseif bodyPart == "neck"
        if kind == "chain"
            formId = 0x806
        elseif kind == "magic"
            ; DOM uses 0x2CE for the same runic mesh; 0x32CE is not a Leash.esm armor.
            formId = 0x2CE
        else
            formId = 0x804
        endif
    endif
    return Game.GetFormFromFile(formId, "Leash.esm") as Armor
EndFunction

; Leash catalog: one id per distinct Leash.esm mesh. Waist chain/magic share the 0x800 rope;
; wrists is chain only (distance picks the armor).
String Function LeashIdFor(String kind, String bodyPart)
    if kind == "holder_shield"
        return "holder_shield"
    endif
    String b = NormalizeBodyPart(bodyPart)
    if b == "wrists"
        return "wrists_chain"
    elseif b == "waist"
        return "waist_rope"
    endif
    if kind == "chain"
        return "neck_chain"
    elseif kind == "magic"
        return "neck_magic"
    endif
    return "neck_rope"
EndFunction

String Function LeashIdKind(String id)
    if id == "neck_chain" || id == "wrists_chain"
        return "chain"
    elseif id == "neck_magic"
        return "magic"
    elseif id == "holder_shield"
        return "holder_shield"
    endif
    return "rope"
EndFunction

String Function LeashIdBody(String id)
    if id == "waist_rope"
        return "waist"
    elseif id == "wrists_chain"
        return "wrists"
    endif
    return "neck"
EndFunction

; Other leashes, most similar first: same body part, then same material, then leashed-worn, then holder-worn.
String[] Function LeashFallbacks(String id)
    String[] r = new String[5]
    if id == "neck_chain"
        r[0] = "neck_rope"
        r[1] = "neck_magic"
        r[2] = "wrists_chain"
        r[3] = "waist_rope"
        r[4] = "holder_shield"
    elseif id == "neck_magic"
        r[0] = "neck_rope"
        r[1] = "neck_chain"
        r[2] = "waist_rope"
        r[3] = "wrists_chain"
        r[4] = "holder_shield"
    elseif id == "waist_rope"
        r[0] = "neck_rope"
        r[1] = "neck_chain"
        r[2] = "neck_magic"
        r[3] = "wrists_chain"
        r[4] = "holder_shield"
    elseif id == "wrists_chain"
        r[0] = "neck_chain"
        r[1] = "neck_rope"
        r[2] = "neck_magic"
        r[3] = "waist_rope"
        r[4] = "holder_shield"
    elseif id == "holder_shield"
        r[0] = "neck_chain"
        r[1] = "neck_rope"
        r[2] = "neck_magic"
        r[3] = "wrists_chain"
        r[4] = "waist_rope"
    else
        r[0] = "neck_chain"
        r[1] = "neck_magic"
        r[2] = "waist_rope"
        r[3] = "wrists_chain"
        r[4] = "holder_shield"
    endif
    return r
EndFunction

; True when the leash should be a standalone rope: worn on the wrists, or the equipped mesh would
; knock off what the leashed actor wears in its slot (e.g. a DD collar) or be hidden by DD.
; Otherwise the equipped mesh, with its own loop, is the right one.
Bool Function WantsStandalone(Actor leashed, String kind, String bodyPart, String leashDistance)
    if leashed == None || IsHolderOwnedKind(kind) || !SkyrimNet_Leashed_Native.StandaloneLeash()
        return false
    endif
    String b = NormalizeBodyPart(bodyPart)
    if b == ""
        b = "neck"
    endif
    if b == "wrists"
        return true
    endif
    return LeashSlotTaken(leashed, ArmorForKind(kind, b, leashDistance)) || DDHidesLeash(leashed, LeashIdFor(kind, b))
EndFunction

; Standalone rope NIF (LeashFramework.ApplyStandalone*), length by distance (same mapping as
; ArmorForWrists). Only the loop-less world chains work: the worn neck / body meshes have a loop
; skinned to bones inside the NIF, which lands beside the neck when nothing is equipped.
String Function StandaloneModelFor(String leashDistance)
    String d = NormalizeDistance(leashDistance)
    if d == "long"
        return "Leash/world_chain_xlong.nif"
    elseif d == "middle"
        return "Leash/world_chain_long.nif"
    endif
    return "Leash/world_chain.nif"
EndFunction

; Bone on the leashed actor where the standalone rope's first bone attaches.
String Function StandaloneAttachBoneFor(String bodyPart)
    String b = NormalizeBodyPart(bodyPart)
    if b == "waist"
        return "NPC Spine1 [Spn1]"
    elseif b == "wrists"
        return "NPC R Hand [RHnd]"
    endif
    return "NPC Neck [Neck]"
EndFunction

; Offset from StandaloneAttachBoneFor, in that bone's local space (Y forward, Z up), to the front of
; the body. Taken from where the worn meshes start their rope (Leash1_1_1) on the XPMSE female skeleton.
Float Function StandaloneOffsetY(String bodyPart)
    String b = NormalizeBodyPart(bodyPart)
    if b == "waist"
        return 13.0
    elseif b == "wrists"
        return 0.0
    endif
    return 8.0
EndFunction

Float Function StandaloneOffsetZ(String bodyPart)
    String b = NormalizeBodyPart(bodyPart)
    if b == "waist"
        return 2.3
    elseif b == "wrists"
        return 0.0
    endif
    return 1.5
EndFunction

; One of Leash.esm's seven leash meshes (ids as in WearsLeashArmorGlobal).
Bool Function IsLeashEsmArmor(Armor item)
    if item == None
        return false
    endif
    Int[] ids = new Int[7]
    ids[0] = 0x806
    ids[1] = 0x2CE
    ids[2] = 0x804
    ids[3] = 0x800
    ids[4] = 0xD69
    ids[5] = 0x1
    ids[6] = 0x3
    Int i = 0
    while i < ids.Length
        if item == Game.GetFormFromFile(ids[i], "Leash.esm") as Armor
            return true
        endif
        i += 1
    endwhile
    return false
EndFunction

; True when who wears something other than a leash mesh in leashArmor's slot (e.g. a DD collar).
Bool Function LeashSlotTaken(Actor who, Armor leashArmor)
    if who == None || leashArmor == None
        return false
    endif
    Armor worn = who.GetWornForm(leashArmor.GetSlotMask()) as Armor
    if worn == None || worn == leashArmor || IsLeashEsmArmor(worn)
        return false
    endif
    return worn != SkyrimNet_Leashed_Native.ForeignLeashMesh(who)
EndFunction

Armor Function PrisonerCuffsArmor()
    return Game.GetFormFromFile(0x10E039, "Skyrim.esm") as Armor
EndFunction

Idle Function BoundStandingIdle()
    ; OffsetBoundStandingStart (0xB600A) only applies while walking.
    return Game.GetFormFromFile(0x109837, "Skyrim.esm") as Idle
EndFunction

Idle Function BoundStandingCutIdle()
    return Game.GetFormFromFile(0x109B6A, "Skyrim.esm") as Idle
EndFunction

; Empties both hands and sheathes, retrying while the engine catches up (as zadLibs.stripweapons).
; The native EquipBlock keeps weapons, torches and shields off afterwards.
; blocked: the native block was on when the bind started; stop if the wrists are untied meanwhile.
Function StripHands(Actor who, Bool blocked)
    Int tries = 0
    while tries < 10
        if blocked && !SkyrimNet_Leashed_Native.HandsBlocked(who)
            return
        endif
        Bool busy = false
        Int hand = 0
        while hand < 2
            Spell held = who.GetEquippedSpell(hand)
            Form item = who.GetEquippedObject(hand)
            if held
                RememberStripped(who, held, hand)
                who.UnequipSpell(held, hand)
                busy = true
            elseif item && !IsLeashEsmArmor(item as Armor) && item != SkyrimNet_Leashed_Native.ForeignLeashMesh(who)
                RememberStripped(who, item, hand)
                who.UnequipItem(item, false, true)
                busy = true
            endif
            hand += 1
        endwhile
        if who.IsWeaponDrawn() && !SkyrimNet_Leashed_Native.IsKnockedDown(who)
            who.SheatheWeapon()
            busy = true
        endif
        if !busy
            return
        endif
        Utility.Wait(0.1)
        tries += 1
    endwhile
    Debug.Trace("[SkyrimNet_Leashed] StripHands gave up on " + ActorLabel(who) + ": left=" + who.GetEquippedObject(0) + " right=" + who.GetEquippedObject(1) + " drawn=" + who.IsWeaponDrawn())
EndFunction

; hand: 0 left, 1 right. The first item wins: a later bind (get-up, load) must not overwrite it.
Function RememberStripped(Actor who, Form item, Int hand)
    Int i = FindLeashedIndex(who)
    if i < 0
        return
    endif
    if hand == 0
        if StrippedLeft[i] == None
            StrippedLeft[i] = item
        endif
    elseif StrippedRight[i] == None
        StrippedRight[i] = item
    endif
EndFunction

; Gives back what StripHands took. Safe to call twice.
Function RestoreHands(Actor who)
    ; Our own equip block would refuse the items.
    SkyrimNet_Leashed_Native.FreeHands(who)
    Int i = FindLeashedIndex(who)
    if i < 0
        return
    endif
    Form left = StrippedLeft[i]
    Form right = StrippedRight[i]
    StrippedLeft[i] = None
    StrippedRight[i] = None
    if (left == None && right == None) || who.IsDead()
        return
    endif
    ; A two-handed weapon can be reported in both hands.
    if left && left == right && !(left as Spell) && (!IsOneHanded(left) || who.GetItemCount(left) < 2)
        left = None
    endif
    Debug.Trace("[SkyrimNet_Leashed] RestoreHands " + ActorLabel(who) + ": left=" + left + " right=" + right)
    RestoreHand(who, right, 1)
    RestoreHand(who, left, 0)
EndFunction

Bool Function IsOneHanded(Form item)
    Weapon w = item as Weapon
    if w == None
        return false
    endif
    Int type = w.GetWeaponType()
    ; 1-4 sword, dagger, war axe, mace; 8 staff.
    return (type >= 1 && type <= 4) || type == 8
EndFunction

Function RestoreHand(Actor who, Form item, Int hand)
    if item == None
        return
    endif
    Spell held = item as Spell
    if held
        if who.HasSpell(held)
            who.EquipSpell(held, hand)
        endif
        return
    endif
    if who.GetItemCount(item) < 1
        return
    endif
    ; EquipItemEx slots: 0 the item's own, 1 right hand, 2 left hand.
    Int slot = 0
    if IsOneHanded(item)
        slot = 2 - hand
    endif
    who.EquipItemEx(item, slot, false, false)
EndFunction

Function ApplyWristBind(Actor leashed)
    if leashed == None
        return
    endif
    ; The waits below yield: stop if the wrist leash ends meanwhile.
    Bool recorded = CachedBodyPart(leashed) == "wrists"
    Bool blocked = SkyrimNet_Leashed_Native.HandsBlocked(leashed)
    ; A drawn weapon drops the bound pose.
    StripHands(leashed, blocked)
    if WristBindEnded(leashed, recorded, blocked)
        return
    endif
    Armor cuffs = PrisonerCuffsArmor()
    if cuffs
        Armor worn = leashed.GetWornForm(cuffs.GetSlotMask()) as Armor
        if worn && worn != cuffs && !IsWristChainArmor(worn)
            leashed.UnequipItem(worn, false, true)
        endif
        if leashed.GetItemCount(cuffs) < 1
            leashed.AddItem(cuffs, 1, true)
        endif
        if !leashed.IsEquipped(cuffs)
            leashed.EquipItem(cuffs, true, true)
        endif
        ; Our hands-in-front pose (OpenAnimationReplacer/SkyrimNet_Leashed) needs the cuffs on before the idle starts.
        Int tries = 0
        while tries < 10 && !leashed.IsEquipped(cuffs)
            Utility.Wait(0.1)
            tries += 1
        endwhile
        if WristBindEnded(leashed, recorded, blocked)
            return
        endif
    else
        Debug.Trace("[SkyrimNet_Leashed] ApplyWristBind missing PrisonerCuffsPlayer 0x10E039")
    endif
    ; Ends a pose that started before the cuffs were on (e.g. hands behind the back from an older save).
    Debug.SendAnimationEvent(leashed, "OffsetStop")
    Idle boundIdle = BoundStandingIdle()
    Bool played = false
    if boundIdle
        played = leashed.PlayIdle(boundIdle)
    endif
    if !played
        Debug.SendAnimationEvent(leashed, "OffsetBoundStandingPlayerInstant")
    endif
EndFunction

Bool Function WristBindEnded(Actor leashed, Bool recorded, Bool blocked)
    return (recorded && CachedBodyPart(leashed) != "wrists") || (blocked && !SkyrimNet_Leashed_Native.HandsBlocked(leashed))
EndFunction

Function ClearWristBind(Actor leashed)
    if leashed == None
        return
    endif
    ; First, so a bind still running stops before it ties the wrists again.
    SkyrimNet_Leashed_Native.FreeHands(leashed)
    UnregisterForAnimationEvent(leashed, "GetUpEnd")
    Idle cutIdle = BoundStandingCutIdle()
    Bool cut = false
    if cutIdle
        cut = leashed.PlayIdle(cutIdle)
    endif
    if !cut
        Debug.SendAnimationEvent(leashed, "BoundStandingCut")
    endif
    leashed.SetRestrained(false)
    Armor cuffs = PrisonerCuffsArmor()
    if cuffs
        if leashed.IsEquipped(cuffs)
            leashed.UnequipItem(cuffs, false, true)
        endif
        if leashed.GetItemCount(cuffs) > 0
            leashed.RemoveItem(cuffs, 1, true)
        endif
    endif
    RestoreHands(leashed)
EndFunction

Int Function EquipTypeArmor(Actor meshOwner, Armor leashArmor)
    if meshOwner == None || leashArmor == None
        return 0
    endif
    Int keepCount = meshOwner.GetItemCount(leashArmor)
    Armor worn = meshOwner.GetWornForm(leashArmor.GetSlotMask()) as Armor
    if worn && worn != leashArmor
        meshOwner.UnequipItem(worn, false, true)
    endif
    if meshOwner.GetItemCount(leashArmor) < 1
        meshOwner.AddItem(leashArmor, 1, true)
    endif
    if !meshOwner.IsEquipped(leashArmor)
        meshOwner.EquipItem(leashArmor, true, true)
    endif
    ; EquipItem can spawn a spare; restore to the pre-apply count, or one worn copy if we added it.
    Int target = keepCount
    if target < 1
        target = 1
    endif
    Int extra = meshOwner.GetItemCount(leashArmor) - target
    if extra > 0
        meshOwner.RemoveItem(leashArmor, extra, true)
        if !meshOwner.IsEquipped(leashArmor)
            meshOwner.EquipItem(leashArmor, true, true)
        endif
    endif
    extra = meshOwner.GetItemCount(leashArmor) - target
    if extra > 0
        meshOwner.RemoveItem(leashArmor, extra, true)
        if !meshOwner.IsEquipped(leashArmor)
            meshOwner.EquipItem(leashArmor, true, true)
        endif
    endif
    return keepCount
EndFunction

; DD NG's DeviceHider renders no non-device armor on a bound NPC (sBoundNakedNPCs), so a
; Leash.esm mesh worn by one vanishes on the next 3D update unless its slot is in
; DeviousDevices.ini aiHiderOverrideSlots. The player is exempt. No hard DD dependency:
; the keyword is looked up by EditorID and is None without DD.
Bool Function IsDeviousBoundNPC(Actor who)
    if who == None || who == Game.GetPlayer()
        return false
    endif
    Keyword heavy = Keyword.GetKeyword("zad_DeviousHeavyBondage")
    return heavy && who.WornHasKeyword(heavy)
EndFunction

; True when the DD hider will hide this armor on who: a bound NPC and no armor slot in aiHiderOverrideSlots.
Bool Function DDHidesArmor(Actor who, Armor leashArmor)
    if leashArmor == None || !IsDeviousBoundNPC(who)
        return false
    endif
    return !SkyrimNet_Leashed_Native.DDHiderOverridesSlotMask(leashArmor.GetSlotMask())
EndFunction

; DDHidesArmor for a catalog leash id (see LeashIdFor).
Bool Function DDHidesLeash(Actor who, String id)
    return DDHidesArmor(who, ArmorForKind(LeashIdKind(id), LeashIdBody(id), ""))
EndFunction

; After Framework bound the mesh on a DD-bound NPC, wait out DD's next 3D update and
; report whether the leash bones survived it.
Bool Function LeashMeshSurvivesHider(Actor meshOwner)
    if !IsDeviousBoundNPC(meshOwner)
        return true
    endif
    Utility.Wait(3.0)
    if SkyrimNet_Leashed_Native.HasLeashBones(meshOwner)
        return true
    endif
    Debug.Trace("[SkyrimNet_Leashed] DD hider removed leash 3D on bound NPC " + ActorLabel(meshOwner) + "; add 45 and 58 to aiHiderOverrideSlots in DeviousDevices.ini")
    SkyrimNet_Leashed_Native.TraceLeashBones(meshOwner)
    return false
EndFunction

Bool Function WaitForLeashMesh(Actor meshOwner, Armor leashArmor)
    if meshOwner == None || leashArmor == None
        Debug.Trace("[SkyrimNet_Leashed] WaitForLeashMesh skipped: missing owner or armor")
        return false
    endif
    meshOwner.QueueNiNodeUpdate()
    Int tries = 0
    while tries < 8 && !SkyrimNet_Leashed_Native.HasLeashBones(meshOwner)
        Utility.Wait(0.25)
        tries += 1
    endwhile
    Bool ready = SkyrimNet_Leashed_Native.HasLeashBones(meshOwner)
    Bool worn = meshOwner.IsEquipped(leashArmor)
    Debug.Trace("[SkyrimNet_Leashed] WaitForLeashMesh armor=" + leashArmor + " equipped=" + worn + " bones=" + ready)
    if !ready
        SkyrimNet_Leashed_Native.TraceLeashBones(meshOwner)
        if PlayerInFirstPerson(meshOwner)
            if SkyrimNet_Leashed_Native.IsVR()
                Debug.Notification("This leash needs third person view, which VR does not support")
            else
                Debug.Notification("You must be in third person view for the leash to work")
            endif
            Debug.Trace("[SkyrimNet_Leashed] WaitForLeashMesh no Leash1 bones on " + ActorLabel(meshOwner) + "; player is in first person. Skip Framework apply.")
        elseif DDHidesArmor(meshOwner, leashArmor)
            Debug.Trace("[SkyrimNet_Leashed] WaitForLeashMesh no Leash1 bones on " + ActorLabel(meshOwner) + "; DD hider hides armor on bound NPCs (add 45 and 58 to aiHiderOverrideSlots). Skip Framework apply.")
        elseif !worn
            Debug.Trace("[SkyrimNet_Leashed] WaitForLeashMesh no Leash1 bones on " + ActorLabel(meshOwner) + "; the leash armor did not equip (slot taken by a device?). Skip Framework apply.")
        else
            Debug.Trace("[SkyrimNet_Leashed] WaitForLeashMesh no Leash1 bones on " + ActorLabel(meshOwner) + "; collar NIF did not attach (beast/male race or missing mesh). Skip Framework apply.")
        endif
    endif
    return ready
EndFunction

Function UnequipTypeArmor(Actor meshOwner, Armor leashArmor, Int keepCount = 0)
    if meshOwner == None || leashArmor == None
        return
    endif
    if meshOwner.IsEquipped(leashArmor)
        meshOwner.UnequipItem(leashArmor, false, true)
    endif
    ; keepCount < 0: unrecorded. Unequip, but leave a single copy if one remains (may be pre-owned).
    if keepCount < 0
        Int count = meshOwner.GetItemCount(leashArmor)
        if count > 1
            keepCount = 1
        else
            keepCount = count
        endif
    endif
    Int extra = meshOwner.GetItemCount(leashArmor) - keepCount
    if extra > 0
        meshOwner.RemoveItem(leashArmor, extra, true)
    endif
EndFunction

Int Function FindLeashedIndex(Actor leashed)
    EnsureCache()
    Int i = 0
    while i < CachedLeashed.Length
        if CachedLeashed[i] == leashed
            return i
        endif
        i += 1
    endwhile
    return -1
EndFunction

Int Function FindStruggleIndex(Actor who)
    EnsureCache()
    Int i = 0
    while i < StrugglingActors.Length
        if StrugglingActors[i] == who
            return i
        endif
        i += 1
    endwhile
    return -1
EndFunction

Int Function EnsureStruggleIndex(Actor who)
    Int i = FindStruggleIndex(who)
    if i >= 0
        return i
    endif
    i = FindStruggleIndex(None)
    if i < 0
        return -1
    endif
    StrugglingActors[i] = who
    StruggleLastNarrate[i] = 0.0
    StruggleStarted[i] = Utility.GetCurrentRealTime()
    return i
EndFunction

Function ClearStruggleSlot(Int i)
    if i < 0 || i >= StrugglingActors.Length
        return
    endif
    StrugglingActors[i] = None
    StruggleLastNarrate[i] = 0.0
    StruggleStarted[i] = 0.0
EndFunction

Int Function CountStruggling()
    EnsureCache()
    Int n = 0
    Int i = 0
    while i < StrugglingActors.Length
        if StrugglingActors[i]
            n += 1
        endif
        i += 1
    endwhile
    return n
EndFunction

; One 1s tick drives both the struggle loop and the stuck-knockdown watchdog.
Function RefreshUpdates()
    if CountStruggling() > 0 || CountDowned() > 0
        RegisterForUpdate(1.0)
    else
        UnregisterForUpdate()
    endif
EndFunction

Int Function FindDownedIndex(Actor who)
    EnsureCache()
    Int i = 0
    while i < DownedActors.Length
        if DownedActors[i] == who
            return i
        endif
        i += 1
    endwhile
    return -1
EndFunction

Int Function CountDowned()
    EnsureCache()
    Int n = 0
    Int i = 0
    while i < DownedActors.Length
        if DownedActors[i]
            n += 1
        endif
        i += 1
    endwhile
    return n
EndFunction

Function ClearDownedSlot(Int i)
    if i < 0 || i >= DownedActors.Length
        return
    endif
    DownedActors[i] = None
    DownedStarted[i] = 0.0
    DownedStuckTime[i] = 0.0
    DownedStage[i] = 0
    DownedLastX[i] = 0.0
    DownedLastY[i] = 0.0
    DownedLastZ[i] = 0.0
    DownedLastDragEvent[i] = 0.0
EndFunction

; Starts (or restarts) the stuck-knockdown watch after a Framework ragdoll pull.
Function WatchDowned(Actor who)
    if who == None
        return
    endif
    Int i = FindDownedIndex(who)
    if i < 0
        i = FindDownedIndex(None)
    endif
    if i < 0
        return
    endif
    DownedActors[i] = who
    DownedStarted[i] = Utility.GetCurrentRealTime()
    DownedStuckTime[i] = 0.0
    DownedStage[i] = 0
    DownedLastX[i] = who.GetPositionX()
    DownedLastY[i] = who.GetPositionY()
    DownedLastZ[i] = who.GetPositionZ()
    DownedLastDragEvent[i] = 0.0
    RefreshUpdates()
EndFunction

Function UnwatchDowned(Actor who)
    Int i = FindDownedIndex(who)
    if i >= 0
        ClearDownedSlot(i)
        RefreshUpdates()
    endif
EndFunction

; Port of PAH Diary of Mine "Fix unresponsive or invisible actor" (DOM_Keys.SpecialReset).
Function ResetStuckActor(Actor who)
    if who == None
        return
    endif
    Debug.Trace("[SkyrimNet_Leashed] ResetStuckActor " + ActorLabel(who) + " knock=" + SkyrimNet_Leashed_Native.KnockState(who))
    ; Never Disable/Enable the player.
    if who != Game.GetPlayer()
        who.Disable()
        who.Enable()
    endif
    who.SetAlpha(1.0)
    Debug.SendAnimationEvent(who, "IdleForceDefaultState")
    who.QueueNiNodeUpdate()
    if CachedBodyPart(who) == "wrists"
        ApplyWristBind(who)
    endif
EndFunction

; A ragdoll pull normally ends in a get-up within a few seconds. Time only counts while the
; actor is down inside leash range (Framework is no longer dragging), with 3D loaded.
Function TickDowned()
    Float now = Utility.GetCurrentRealTime()
    Bool changed = false
    Int i = 0
    while i < DownedActors.Length
        Actor who = DownedActors[i]
        if who
            if who.IsDead() || who.IsDisabled() || (now - DownedStarted[i]) > 60.0
                ClearDownedSlot(i)
                changed = true
            elseif who.Is3DLoaded()
                if !SkyrimNet_Leashed_Native.IsKnockedDown(who)
                    if (now - DownedStarted[i]) >= 1.0
                        ClearDownedSlot(i)
                        changed = true
                    endif
                else
                    Actor holder = LeashFramework.GetLeashHolder(who)
                    Float maxLen = LeashFramework.GetMaxLeashLength(who)
                    Bool beyond = holder && maxLen > 0.0 && holder.GetDistance(who) > maxLen
                    ; Dragged: the holder is past leash range, or the body slid along (world ties have no holder).
                    Float dx = who.GetPositionX() - DownedLastX[i]
                    Float dy = who.GetPositionY() - DownedLastY[i]
                    Float dz = who.GetPositionZ() - DownedLastZ[i]
                    DownedLastX[i] = who.GetPositionX()
                    DownedLastY[i] = who.GetPositionY()
                    DownedLastZ[i] = who.GetPositionZ()
                    ; An unleashed actor can still slide while ragdolled, but no leash is dragging them.
                    if LeashFramework.IsLeashed(who) && (beyond || (dx * dx + dy * dy + dz * dz) >= 1600.0)
                        SkyrimNet_Leashed_Native.InjuryEngineInjure(who, "leash_dragging", 1, None, "", false)
                        PulseDragEvent(who, holder, i, now)
                    endif
                    ; Paralysis is a legitimate long knockdown, not a stuck one. Another controller's pose
                    ; (DOM's flee_and_cower bleedout) is not stuck either: BleedOutStop / Disable would fight it.
                    if beyond || who.GetActorValue("Paralysis") > 0.0 || AnimationController(who) != ""
                        DownedStuckTime[i] = 0.0
                    else
                        DownedStuckTime[i] = DownedStuckTime[i] + 1.0
                        if DownedStage[i] == 0 && DownedStuckTime[i] >= 8.0
                            DownedStage[i] = 1
                            Debug.Trace("[SkyrimNet_Leashed] stuck knockdown " + ActorLabel(who) + " knock=" + SkyrimNet_Leashed_Native.KnockState(who) + "; BleedOutStop")
                            Debug.SendAnimationEvent(who, "BleedOutStop")
                        elseif DownedStage[i] == 1 && DownedStuckTime[i] >= 14.0
                            ClearDownedSlot(i)
                            changed = true
                            ResetStuckActor(who)
                        endif
                    endif
                endif
            endif
        endif
        i += 1
    endwhile
    if changed
        RefreshUpdates()
    endif
EndFunction

; Short-lived "being dragged" event: the first dragged tick, then every DragEventInterval seconds (0 = off).
Function PulseDragEvent(Actor who, Actor holder, Int i, Float now)
    Float interval = SkyrimNet_Leashed_Native.DragEventInterval()
    if interval <= 0.0 || (DownedLastDragEvent[i] > 0.0 && (now - DownedLastDragEvent[i]) < interval)
        return
    endif
    DownedLastDragEvent[i] = now
    Actor target = holder
    String content
    if holder && holder != who
        content = ActorLabel(who) + " is dragged along the ground by " + ActorLabel(holder) + "'s leash."
    else
        target = None
        content = ActorLabel(who) + " is dragged along the ground by " + PossessivePronoun(who) + " leash."
    endif
    Debug.Trace("[SkyrimNet_Leashed] PulseDragEvent " + content)
    SkyrimNetApi.RegisterShortLivedEvent("leash_drag_" + who.GetFormID(), "leash", content, "", (interval * 1000.0) as Int + 500, who, target)
EndFunction

Function RememberPair(Actor holder, Actor leashed, String kind, String bodyPart, String style, String leashDistance, Bool tied, Int armorCount = -1, Bool standalone = false)
    if leashed == None
        return
    endif
    EnsureCache()
    Int i = FindLeashedIndex(leashed)
    Bool existed = i >= 0
    String prevKind = ""
    String prevBody = ""
    String prevDistance = ""
    if existed
        prevKind = CachedKinds[i]
        prevBody = CachedBodyParts[i]
        prevDistance = CachedDistances[i]
    else
        i = FindLeashedIndex(None)
    endif
    if i < 0
        return
    endif
    CachedLeashed[i] = leashed
    CachedHolders[i] = holder
    CachedKinds[i] = kind
    CachedBodyParts[i] = bodyPart
    CachedStyles[i] = style
    CachedDistances[i] = leashDistance
    CachedTied[i] = holder == None && tied
    CachedStandalone[i] = standalone
    if armorCount >= 0
        Bool sameMesh = existed && prevKind == kind && prevBody == bodyPart && prevDistance == leashDistance
        if !sameMesh
            CachedArmorCounts[i] = armorCount
        endif
    elseif !existed
        CachedArmorCounts[i] = 0
    endif
EndFunction

Function ForgetPair(Actor leashed)
    Int i = FindLeashedIndex(leashed)
    if i < 0
        return
    endif
    ; A failed re-leash gets here without ClearWristBind.
    if StrippedLeft[i] || StrippedRight[i]
        RestoreHands(leashed)
    endif
    CachedLeashed[i] = None
    CachedHolders[i] = None
    CachedKinds[i] = ""
    CachedBodyParts[i] = ""
    CachedDistances[i] = ""
    CachedStyles[i] = ""
    CachedTied[i] = false
    CachedArmorCounts[i] = 0
    CachedStandalone[i] = false
    LastPullTimes[i] = 0.0
    LastTautTimes[i] = 0.0
    UnwatchDowned(leashed)
EndFunction

Int Function EnsureLeashedSlot(Actor leashed)
    if leashed == None
        return -1
    endif
    EnsureCache()
    Int i = FindLeashedIndex(leashed)
    if i >= 0
        return i
    endif
    Actor holder = LeashFramework.GetLeashHolder(leashed)
    Bool tied = holder == None && LeashFramework.IsLeashed(leashed)
    String kind = DetectKind(holder, leashed)
    String bodyPart = DetectBodyPart(holder, leashed)
    String distance = ResolveDistance(leashed, "")
    RememberPair(holder, leashed, kind, bodyPart, "normally", distance, tied, OwnedArmorCount(holder, leashed, kind, bodyPart, distance))
    return FindLeashedIndex(leashed)
EndFunction

String Function CachedKind(Actor leashed)
    Int i = FindLeashedIndex(leashed)
    if i >= 0 && CachedKinds[i] != ""
        return CachedKinds[i]
    endif
    return ""
EndFunction

String Function CachedBodyPart(Actor leashed)
    Int i = FindLeashedIndex(leashed)
    if i >= 0 && CachedBodyParts[i] != ""
        return CachedBodyParts[i]
    endif
    return ""
EndFunction

String Function CachedDistance(Actor leashed)
    Int i = FindLeashedIndex(leashed)
    if i >= 0 && CachedDistances[i] != ""
        return CachedDistances[i]
    endif
    return ""
EndFunction

Actor Function CachedHolder(Actor leashed)
    Int i = FindLeashedIndex(leashed)
    if i >= 0
        return CachedHolders[i]
    endif
    return None
EndFunction

String Function CachedStyle(Actor leashed)
    Int i = FindLeashedIndex(leashed)
    if i >= 0 && CachedStyles[i] != ""
        return CachedStyles[i]
    endif
    return "normally"
EndFunction

Bool Function CachedIsTied(Actor leashed)
    Int i = FindLeashedIndex(leashed)
    if i >= 0
        return CachedTied[i]
    endif
    return false
EndFunction

Bool Function CachedIsStandalone(Actor leashed)
    Int i = FindLeashedIndex(leashed)
    if i >= 0
        return CachedStandalone[i]
    endif
    return false
EndFunction

Int Function CachedArmorCount(Actor leashed)
    Int i = FindLeashedIndex(leashed)
    if i >= 0
        return CachedArmorCounts[i]
    endif
    return -1
EndFunction

Int Function OwnedArmorCount(Actor holder, Actor leashed, String kind, String bodyPart, String leashDistance)
    Actor owner = MeshOwnerFor(holder, leashed, kind)
    Armor item = ArmorForKind(kind, bodyPart, leashDistance)
    if owner == None || item == None
        return 0
    endif
    return owner.GetItemCount(item)
EndFunction

String Function DetectKind(Actor holder, Actor leashed)
    ; A standalone rope is not worn, so only the record knows what it is.
    if leashed && CachedIsStandalone(leashed) && CachedKind(leashed) != ""
        return CachedKind(leashed)
    endif
    Armor shieldArmor = ArmorForKind("holder_shield", "waist", "")
    if holder && shieldArmor && holder.IsEquipped(shieldArmor)
        return "holder_shield"
    endif
    if leashed
        ; Leashed-worn hand-chain armors (0xD69 / 0x1 / 0x3) are wrists chain, not holder_shield.
        if ActorWearsWristChain(leashed)
            return "chain"
        endif
        Armor chainArmor = ArmorForKind("chain", "neck", "")
        if chainArmor && leashed.IsEquipped(chainArmor)
            return "chain"
        endif
        Armor magicArmor = ArmorForKind("magic", "neck", "")
        if magicArmor && leashed.IsEquipped(magicArmor)
            return "magic"
        endif
        Armor neckArmor = ArmorForKind("rope", "neck", "")
        if neckArmor && leashed.IsEquipped(neckArmor)
            return "rope"
        endif
        Armor bodyArmor = ArmorForKind("rope", "waist", "")
        if bodyArmor && leashed.IsEquipped(bodyArmor)
            return "rope"
        endif
        Armor foreign = SkyrimNet_Leashed_Native.ForeignLeashMesh(leashed)
        if foreign
            return SkyrimNet_Leashed_Native.LeashMeshKind(foreign)
        endif
    endif
    String cached = CachedKind(leashed)
    if cached != ""
        return cached
    endif
    return "rope"
EndFunction

String Function DetectBodyPart(Actor holder, Actor leashed)
    if leashed && CachedIsStandalone(leashed) && CachedBodyPart(leashed) != ""
        return CachedBodyPart(leashed)
    endif
    Armor shieldArmor = ArmorForKind("holder_shield", "waist", "")
    ; Leashed-worn hand-chain armors are the wrists body part, not holder_shield.
    if ActorWearsWristChain(leashed)
        return "wrists"
    endif
    if holder && shieldArmor && holder.IsEquipped(shieldArmor)
        return "waist"
    endif
    if leashed
        Armor chainArmor = ArmorForKind("chain", "neck", "")
        Armor magicArmor = ArmorForKind("magic", "neck", "")
        Armor neckArmor = ArmorForKind("rope", "neck", "")
        if (chainArmor && leashed.IsEquipped(chainArmor)) || (magicArmor && leashed.IsEquipped(magicArmor)) || (neckArmor && leashed.IsEquipped(neckArmor))
            return "neck"
        endif
        Armor bodyArmor = ArmorForKind("rope", "waist", "")
        if bodyArmor && leashed.IsEquipped(bodyArmor)
            return "waist"
        endif
        Armor foreign = SkyrimNet_Leashed_Native.ForeignLeashMesh(leashed)
        if foreign
            return SkyrimNet_Leashed_Native.LeashMeshBody(foreign)
        endif
    endif
    String cached = CachedBodyPart(leashed)
    if cached != ""
        return cached
    endif
    return "neck"
EndFunction

String Function ResolveKind(Actor holder, Actor leashed, String leashType)
    String k = NormalizeKind(leashType)
    if k != ""
        return k
    endif
    return DetectKind(holder, leashed)
EndFunction

String Function ResolveBodyPart(Actor holder, Actor leashed, String bodyPart)
    String b = NormalizeBodyPart(bodyPart)
    if b != ""
        return b
    endif
    return DetectBodyPart(holder, leashed)
EndFunction

String Function ResolveDistance(Actor leashed, String leashDistance)
    String d = NormalizeDistance(leashDistance)
    if d != ""
        return d
    endif
    String cached = CachedDistance(leashed)
    if cached != ""
        return cached
    endif
    if leashed
        Float maxLength = LeashFramework.GetMaxLeashLength(leashed)
        if maxLength > 0.0
            return DistanceFromLength(maxLength)
        endif
    endif
    return "middle"
EndFunction

Function UnequipPairArmor(Actor holder, Actor leashed, String kind, String bodyPart)
    ; A standalone rope equipped nothing: never run the count-restoring unequip on real items.
    if CachedIsStandalone(leashed)
        UnequipForeignLeashMesh(leashed, "unequipped")
        if CachedBodyPart(leashed) == "wrists"
            ClearWristBind(leashed)
        endif
        return
    endif
    String wornKind = DetectKind(holder, leashed)
    String wornBody = DetectBodyPart(holder, leashed)
    if wornKind != ""
        kind = wornKind
    endif
    if wornBody != ""
        bodyPart = wornBody
    endif
    UnequipForeignLeashMesh(leashed, "unequipped")
    Actor meshOwner = MeshOwnerFor(holder, leashed, kind)
    Int keepCount = CachedArmorCount(leashed)
    if NormalizeBodyPart(bodyPart) == "wrists"
        UnequipWristChainArmors(meshOwner, None, keepCount)
        ClearWristBind(leashed)
        return
    endif
    UnequipTypeArmor(meshOwner, ArmorForKind(kind, bodyPart, CachedDistance(leashed)), keepCount)
EndFunction

; nextStandalone: the next leash is a standalone rope, so every mesh of the previous one comes off.
Function UnequipStaleBodyArmor(Actor leashed, String kind, String bodyPart, String leashDistance, Bool nextStandalone = false)
    ; Every apply comes through here, and LeashFramework drops the old rope when the new leash goes on.
    SkyrimNet_Leashed_Native.HoldRope(leashed)
    UnequipForeignLeashMesh(leashed, "adopted")
    String prevKind = CachedKind(leashed)
    String prevBody = CachedBodyPart(leashed)
    if prevKind == "" && prevBody == ""
        return
    endif
    String nextBody = NormalizeBodyPart(bodyPart)
    if prevBody == "wrists" && nextBody != "wrists"
        ClearWristBind(leashed)
    endif
    if CachedIsStandalone(leashed)
        return
    endif
    if nextStandalone
        Actor staleOwner = MeshOwnerFor(CachedHolder(leashed), leashed, prevKind)
        Int staleCount = CachedArmorCount(leashed)
        if prevBody == "wrists"
            UnequipWristChainArmors(staleOwner, None, staleCount)
        else
            UnequipTypeArmor(staleOwner, ArmorForKind(prevKind, prevBody, CachedDistance(leashed)), staleCount)
        endif
        return
    endif
    Armor prevArmor = ArmorForKind(prevKind, prevBody, CachedDistance(leashed))
    Armor nextArmor = ArmorForKind(kind, bodyPart, leashDistance)
    Actor prevOwner = MeshOwnerFor(CachedHolder(leashed), leashed, prevKind)
    if prevBody == "wrists" || nextBody == "wrists"
        Int keepCount = CachedArmorCount(leashed)
        UnequipWristChainArmors(prevOwner, nextArmor, keepCount)
        ; A neck or waist leash becoming wrists: the call above only handles wrist chains.
        if prevArmor && !IsWristChainArmor(prevArmor)
            UnequipTypeArmor(prevOwner, prevArmor, keepCount)
        endif
        Actor nextOwner = MeshOwnerFor(CachedHolder(leashed), leashed, kind)
        if nextOwner != prevOwner
            UnequipWristChainArmors(nextOwner, nextArmor, keepCount)
        endif
        return
    endif
    if prevArmor == None
        return
    endif
    ; 0xD69 can be holder-owned (legacy shield) or leashed-worn (wrists).
    if prevArmor == nextArmor && prevOwner == leashed
        return
    endif
    UnequipTypeArmor(prevOwner, prevArmor, CachedArmorCount(leashed))
EndFunction

Function UnequipTrackedFor(Actor who)
    if who == None
        return
    endif
    EnsureCache()
    Int i = 0
    while i < CachedLeashed.Length
        Actor leashed = CachedLeashed[i]
        Actor holder = CachedHolders[i]
        if leashed && (leashed == who || holder == who)
            UnequipPairArmor(holder, leashed, CachedKinds[i], CachedBodyParts[i])
            ForgetPair(leashed)
            SkyrimNet_Leashed_Native.NotifyUnleash(leashed)
        endif
        i += 1
    endwhile
EndFunction

Int Function FindSuppressIndex(Actor who)
    EnsureCache()
    Int i = 0
    while i < SuppressActors.Length
        if SuppressActors[i] == who
            return i
        endif
        i += 1
    endwhile
    return -1
EndFunction

Int Function FindSuppressSlot(Actor leashed)
    Int existing = FindSuppressIndex(leashed)
    if existing >= 0
        return existing
    endif
    Int empty = FindSuppressIndex(None)
    if empty >= 0
        return empty
    endif
    Float now = Utility.GetCurrentRealTime()
    Int best = 0
    Float bestTime = SuppressTimes[0]
    Int i = 0
    while i < SuppressActors.Length
        Float t = SuppressTimes[i]
        if now - t >= NarrateSuppressWindow
            return i
        endif
        if t < bestTime
            bestTime = t
            best = i
        endif
        i += 1
    endwhile
    return best
EndFunction

Function MarkSuppressed(Actor leashed)
    if leashed == None
        return
    endif
    Int i = FindSuppressSlot(leashed)
    if i < 0
        return
    endif
    SuppressActors[i] = leashed
    SuppressTimes[i] = Utility.GetCurrentRealTime()
EndFunction

Bool Function IsSuppressed(Actor leashed)
    if leashed == None
        return false
    endif
    Int i = FindSuppressIndex(leashed)
    if i < 0
        return false
    endif
    Float last = SuppressTimes[i]
    if last <= 0.0
        return false
    endif
    return Utility.GetCurrentRealTime() - last < NarrateSuppressWindow
EndFunction

Function OffsetTiePoint(Actor leashed, String tiePoint, Float[] xyz)
    Float x = leashed.GetPositionX()
    Float y = leashed.GetPositionY()
    Float z = leashed.GetPositionZ()
    Float a = leashed.GetAngleZ()
    Float h = 100.0
    Float d = 50.0
    String t = SkyrimNet_Leashed_Native.NormalizeToken(tiePoint)
    if t == "wall"
        t = "front"
    endif
    if t == "left"
        x += d * Math.Cos(a)
        y -= d * Math.Sin(a)
    elseif t == "back"
        x -= d * Math.Sin(a)
        y -= d * Math.Cos(a)
    elseif t == "front"
        x += d * Math.Sin(a)
        y += d * Math.Cos(a)
    elseif t == "right"
        x -= d * Math.Cos(a)
        y += d * Math.Sin(a)
    else
        h = 1.0
    endif
    xyz[0] = x
    xyz[1] = y
    xyz[2] = z + h
EndFunction

String Function NormalizeTiePoint(String tiePoint)
    String t = SkyrimNet_Leashed_Native.NormalizeToken(tiePoint)
    if t == "left" || t == "back" || t == "front" || t == "right" || t == "floor" || t == "wall"
        return t
    endif
    return "floor"
EndFunction

; Returns the leash id that went on, or "" if the requested leash and every fallback failed.
String Function ApplyToHolder(Actor holder, Actor leashed, String style, String leashDistance, String kind, String bodyPart)
    if holder == None || leashed == None
        return ""
    endif
    if holder == leashed
        Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder refused: " + ActorLabel(holder) + " cannot leash themselves")
        return ""
    endif
    Bool triedStandalone = WantsStandalone(leashed, kind, bodyPart, leashDistance)
    if triedStandalone
        if TryApplyStandaloneToHolder(holder, leashed, style, leashDistance, bodyPart)
            return LeashIdFor("chain", bodyPart)
        endif
        Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder standalone rope failed; using the equipped leash")
    endif
    String requested = LeashIdFor(kind, bodyPart)
    if TryApplyToHolder(holder, leashed, style, leashDistance, kind, bodyPart)
        return requested
    endif
    ; Framework refused the pair: no other mesh will change that, and it is not a mesh failure.
    if FrameworkRefused
        return ""
    endif
    ; On a DD-bound NPC the hider eats every mesh whose slot is not in aiHiderOverrideSlots.
    Actor requestedOwner = MeshOwnerFor(holder, leashed, LeashIdKind(requested))
    Bool requestedHidden = DDHidesLeash(requestedOwner, requested)
    String[] fallbacks = LeashFallbacks(requested)
    Int i = 0
    while i < fallbacks.Length
        String id = fallbacks[i]
        String k = LeashIdKind(id)
        Actor owner = MeshOwnerFor(holder, leashed, k)
        Bool idHidden = DDHidesLeash(owner, id)
        ; The fallback mesh would hit the same worn collar (e.g. holder_shield failed): rope first.
        if !triedStandalone && WantsStandalone(leashed, k, LeashIdBody(id), leashDistance)
            triedStandalone = true
            if TryApplyStandaloneToHolder(holder, leashed, style, leashDistance, LeashIdBody(id))
                return LeashIdFor("chain", LeashIdBody(id))
            endif
        endif
        if requestedHidden && !idHidden && id == "holder_shield" && PlayerInFirstPerson(owner)
            ; The hand chain is the only mesh DD leaves visible; it needs third-person 3D.
            if SkyrimNet_Leashed_Native.IsVR()
                Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder VR: third person unavailable, not forcing it for holder_shield (DD hides the leash on " + ActorLabel(requestedOwner) + ")")
            else
                Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder forcing third person for holder_shield (DD hides the leash on " + ActorLabel(requestedOwner) + ")")
                Game.ForceThirdPerson()
                Utility.Wait(0.5)
            endif
        endif
        if idHidden
            Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder skipping " + id + ": DD hider hides it on " + ActorLabel(owner))
        elseif !PlayerInFirstPerson(owner)
            Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder " + requested + " failed; trying " + id)
            if TryApplyToHolder(holder, leashed, style, leashDistance, k, LeashIdBody(id))
                return id
            endif
            if FrameworkRefused
                return ""
            endif
        endif
        i += 1
    endwhile
    ; A DD failure is not a camera problem, so it narrates even in first person.
    if requestedHidden || (!PlayerInFirstPerson(leashed) && !PlayerInFirstPerson(holder))
        NarrateMeshFailed(holder, leashed, requested)
    endif
    return ""
EndFunction

; Standalone rope from the leashed actor's body to the holder's left hand. Equips nothing, so a
; worn collar (e.g. Devious Devices) stays on. False leaves no record; the caller falls back.
Bool Function TryApplyStandaloneToHolder(Actor holder, Actor leashed, String style, String leashDistance, String bodyPart)
    bodyPart = NormalizeBodyPart(bodyPart)
    if bodyPart == ""
        bodyPart = "neck"
    endif
    ; The only loop-less rope meshes are chains.
    String kind = "chain"
    String model = StandaloneModelFor(leashDistance)
    String attach = StandaloneAttachBoneFor(bodyPart)
    UnequipStaleBodyArmor(leashed, kind, bodyPart, leashDistance, true)
    RememberPair(holder, leashed, kind, bodyPart, style, leashDistance, false, 0, true)
    MarkSuppressed(leashed)
    Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder standalone holder=" + ActorLabel(holder) + " leashed=" + ActorLabel(leashed) + " kind=" + kind + " body=" + bodyPart + " distance=" + leashDistance + " model=" + model)
    Bool ok = LeashFramework.ApplyStandaloneLeash(holder, leashed, model, attach, "", LeashBoneMatch(kind, bodyPart), DistanceMin(leashDistance), DistanceMax(leashDistance), true, false, 0.0, StandaloneOffsetY(bodyPart), StandaloneOffsetZ(bodyPart))
    if !ok
        Debug.Trace("[SkyrimNet_Leashed] ApplyStandaloneLeash returned false (see LeashFramework.log)")
        ForgetPair(leashed)
        return false
    endif
    ; Always give slack: the holder can keep walking once the rope is fully extended.
    LeashFramework.SetPreventOverstretchOverride(leashed, 0)
    SkyrimNet_Leashed_Native.NotifyLeash(holder, leashed, kind, leashDistance, bodyPart, false)
    if bodyPart == "wrists"
        ApplyWristBind(leashed)
    endif
    return true
EndFunction

Bool Function TryApplyToHolder(Actor holder, Actor leashed, String style, String leashDistance, String kind, String bodyPart)
    FrameworkRefused = false
    bodyPart = NormalizeBodyPart(bodyPart)
    if bodyPart == ""
        bodyPart = "neck"
    endif
    kind = KindForBodyPart(kind, bodyPart)
    Armor leashArmor = ArmorForKind(kind, bodyPart, leashDistance)
    if leashArmor == None
        Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder missing armor kind=" + kind + " body=" + bodyPart)
        return false
    endif
    UnequipStaleBodyArmor(leashed, kind, bodyPart, leashDistance)
    Actor meshOwner = MeshOwnerFor(holder, leashed, kind)
    Int keepCount = EquipTypeArmor(meshOwner, leashArmor)
    if !WaitForLeashMesh(meshOwner, leashArmor)
        Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder skipped Framework apply: no leash bones on " + ActorLabel(meshOwner))
        UnequipTypeArmor(meshOwner, leashArmor, keepCount)
        ForgetPair(leashed)
        return false
    endif
    RememberPair(holder, leashed, kind, bodyPart, style, leashDistance, false, keepCount)
    MarkSuppressed(leashed)
    Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder holder=" + ActorLabel(holder) + " leashed=" + ActorLabel(leashed) + " kind=" + kind + " body=" + bodyPart + " distance=" + leashDistance)
    String bone = ParentBoneFor(kind, bodyPart)
    Float minLen = DistanceMin(leashDistance)
    Float maxLen = DistanceMax(leashDistance)
    Bool ok = false
    if IsHolderOwnedKind(kind)
        ok = LeashFramework.ApplyHolderOwnedLeashToBone(holder, leashed, bone, bone, LeashBoneMatch(kind, bodyPart), minLen, maxLen, true, 0.0, 0.0, 0.0, 2)
    else
        ok = LeashFramework.ApplyLeashToHand(holder, leashed, bone, LeashBoneMatch(kind, bodyPart), minLen, maxLen, true, false)
    endif
    if !ok
        Debug.Trace("[SkyrimNet_Leashed] ApplyToHolder returned false")
        UnequipTypeArmor(meshOwner, leashArmor, keepCount)
        ForgetPair(leashed)
        FrameworkRefused = true
        return false
    endif
    if !LeashMeshSurvivesHider(meshOwner)
        ; A fallback or NarrateMeshFailed speaks for this; skip the OnUnleash line.
        MarkSuppressed(leashed)
        DisconnectFramework(leashed)
        UnequipTypeArmor(meshOwner, leashArmor, keepCount)
        ForgetPair(leashed)
        return false
    endif
    ; Always give slack: the holder can keep walking once the rope is fully extended.
    LeashFramework.SetPreventOverstretchOverride(leashed, 0)
    SkyrimNet_Leashed_Native.NotifyLeash(holder, leashed, kind, leashDistance, bodyPart, false)
    if bodyPart == "wrists"
        ApplyWristBind(leashed)
    endif
    return true
EndFunction

Function DisconnectFramework(Actor leashed)
    if leashed == None || !LeashFramework.IsLeashed(leashed)
        return
    endif
    Actor holder = LeashFramework.GetLeashHolder(leashed)
    SkyrimNet_Leashed_Native.HoldRope(leashed)
    if holder
        LeashFramework.DisconnectLeash(holder, leashed)
    else
        LeashFramework.DisconnectLeash(None, leashed)
    endif
EndFunction

Bool Function ApplyDangling(Actor leashed, String style, String leashDistance, String kind, String bodyPart)
    if leashed == None
        return false
    endif
    kind = KindForDangling(kind)
    bodyPart = NormalizeBodyPart(bodyPart)
    if bodyPart == ""
        bodyPart = "neck"
    endif
    kind = KindForBodyPart(kind, bodyPart)
    Armor leashArmor = ArmorForKind(kind, bodyPart, leashDistance)
    DanglingBlocked = false
    ; Standalone mode never knocks a worn collar off to hang a leash: release the leash instead.
    if SkyrimNet_Leashed_Native.StandaloneLeash() && LeashSlotTaken(leashed, leashArmor)
        DanglingBlocked = true
        Debug.Trace("[SkyrimNet_Leashed] ApplyDangling slot taken on " + ActorLabel(leashed) + " by " + leashed.GetWornForm(leashArmor.GetSlotMask()).GetName() + "; releasing the leash")
        MarkSuppressed(leashed)
        DisconnectFramework(leashed)
        if FindLeashedIndex(leashed) >= 0
            UnequipPairArmor(CachedHolder(leashed), leashed, CachedKind(leashed), CachedBodyPart(leashed))
            ForgetPair(leashed)
        endif
        SkyrimNet_Leashed_Native.NotifyUnleash(leashed)
        return false
    endif
    MarkSuppressed(leashed)
    DisconnectFramework(leashed)
    UnequipStaleBodyArmor(leashed, kind, bodyPart, leashDistance)
    Int keepCount = EquipTypeArmor(leashed, leashArmor)
    RememberPair(None, leashed, kind, bodyPart, style, leashDistance, false, keepCount)
    MarkSuppressed(leashed)
    Debug.Trace("[SkyrimNet_Leashed] ApplyDangling leashed=" + ActorLabel(leashed) + " kind=" + kind + " body=" + bodyPart + " distance=" + leashDistance)
    SkyrimNet_Leashed_Native.NotifyLeash(None, leashed, kind, leashDistance, bodyPart, false)
    if bodyPart == "wrists"
        ApplyWristBind(leashed)
    endif
    return true
EndFunction

; Returns the leash id that went on, or "" if the requested leash and every fallback failed.
; holder_shield needs a holder, so tie points never use it: a retie of a holder_shield
; leash requests its first fallback (a leashed-worn leash) instead.
String Function ApplyToTiePoint(Actor leashed, String style, String leashDistance, String kind, String bodyPart, String tiePoint)
    if leashed == None
        return ""
    endif
    String requested = LeashIdFor(kind, bodyPart)
    if requested == "holder_shield"
        String[] shieldFallbacks = LeashFallbacks(requested)
        requested = shieldFallbacks[0]
        kind = LeashIdKind(requested)
        bodyPart = LeashIdBody(requested)
        Debug.Trace("[SkyrimNet_Leashed] ApplyToTiePoint holder_shield needs a holder; using " + requested)
    endif
    if WantsStandalone(leashed, kind, bodyPart, leashDistance)
        if TryApplyStandaloneToTiePoint(leashed, style, leashDistance, bodyPart, tiePoint)
            return LeashIdFor("chain", bodyPart)
        endif
        Debug.Trace("[SkyrimNet_Leashed] ApplyToTiePoint standalone rope failed; using the equipped leash")
    endif
    ; Every tie-point mesh is worn by the leashed actor; on a DD-bound NPC skip the ones the hider hides.
    if DDHidesLeash(leashed, requested)
        Debug.Trace("[SkyrimNet_Leashed] ApplyToTiePoint skipping " + requested + ": DD hider hides it on " + ActorLabel(leashed))
    elseif TryApplyToTiePoint(leashed, style, leashDistance, kind, bodyPart, tiePoint)
        return requested
    elseif PlayerInFirstPerson(leashed)
        return ""
    endif
    String[] fallbacks = LeashFallbacks(requested)
    Int i = 0
    while i < fallbacks.Length
        String id = fallbacks[i]
        if id == "holder_shield"
        elseif DDHidesLeash(leashed, id)
            Debug.Trace("[SkyrimNet_Leashed] ApplyToTiePoint skipping " + id + ": DD hider hides it on " + ActorLabel(leashed))
        else
            Debug.Trace("[SkyrimNet_Leashed] ApplyToTiePoint " + requested + " failed; trying " + id)
            if TryApplyToTiePoint(leashed, style, leashDistance, LeashIdKind(id), LeashIdBody(id), tiePoint)
                return id
            endif
        endif
        i += 1
    endwhile
    NarrateMeshFailed(None, leashed, requested)
    return ""
EndFunction

Bool Function TryApplyStandaloneToTiePoint(Actor leashed, String style, String leashDistance, String bodyPart, String tiePoint)
    if leashed == None
        return false
    endif
    Cell parentCell = leashed.GetParentCell()
    if parentCell == None
        return false
    endif
    bodyPart = NormalizeBodyPart(bodyPart)
    if bodyPart == ""
        bodyPart = "neck"
    endif
    ; The only loop-less rope meshes are chains.
    String kind = "chain"
    String model = StandaloneModelFor(leashDistance)
    String attach = StandaloneAttachBoneFor(bodyPart)
    UnequipStaleBodyArmor(leashed, kind, bodyPart, leashDistance, true)
    RememberPair(None, leashed, kind, bodyPart, style, leashDistance, true, 0, true)
    MarkSuppressed(leashed)
    Float[] xyz = new Float[3]
    OffsetTiePoint(leashed, tiePoint, xyz)
    Debug.Trace("[SkyrimNet_Leashed] ApplyToTiePoint standalone leashed=" + ActorLabel(leashed) + " kind=" + kind + " body=" + bodyPart + " distance=" + leashDistance + " model=" + model)
    Bool ok = LeashFramework.ApplyStandaloneLeashAtPosition(leashed, parentCell, xyz[0], xyz[1], xyz[2], model, attach, "", LeashBoneMatch(kind, bodyPart), DistanceMin(leashDistance), DistanceMax(leashDistance), true, 0.0, StandaloneOffsetY(bodyPart), StandaloneOffsetZ(bodyPart))
    if !ok
        Debug.Trace("[SkyrimNet_Leashed] ApplyStandaloneLeashAtPosition returned false (see LeashFramework.log)")
        ForgetPair(leashed)
        return false
    endif
    SkyrimNet_Leashed_Native.NotifyLeash(None, leashed, kind, leashDistance, bodyPart, true)
    if bodyPart == "wrists"
        ApplyWristBind(leashed)
    endif
    return true
EndFunction

Bool Function TryApplyToTiePoint(Actor leashed, String style, String leashDistance, String kind, String bodyPart, String tiePoint)
    if leashed == None
        return false
    endif
    Cell parentCell = leashed.GetParentCell()
    if parentCell == None
        return false
    endif
    bodyPart = NormalizeBodyPart(bodyPart)
    if bodyPart == ""
        bodyPart = "neck"
    endif
    kind = KindForBodyPart(kind, bodyPart)
    Armor leashArmor = ArmorForKind(kind, bodyPart, leashDistance)
    if leashArmor == None
        Debug.Trace("[SkyrimNet_Leashed] ApplyToTiePoint missing armor kind=" + kind + " body=" + bodyPart)
        return false
    endif
    UnequipStaleBodyArmor(leashed, kind, bodyPart, leashDistance)
    Int keepCount = EquipTypeArmor(leashed, leashArmor)
    if !WaitForLeashMesh(leashed, leashArmor)
        Debug.Trace("[SkyrimNet_Leashed] ApplyToTiePoint skipped Framework apply: no leash bones on " + ActorLabel(leashed))
        UnequipTypeArmor(leashed, leashArmor, keepCount)
        ForgetPair(leashed)
        return false
    endif
    RememberPair(None, leashed, kind, bodyPart, style, leashDistance, true, keepCount)
    MarkSuppressed(leashed)
    Float[] xyz = new Float[3]
    OffsetTiePoint(leashed, tiePoint, xyz)
    String bone = ParentBoneFor(kind, bodyPart)
    Bool ok = LeashFramework.ApplyLeashAtPosition(leashed, parentCell, xyz[0], xyz[1], xyz[2], bone, LeashBoneMatch(kind, bodyPart), DistanceMin(leashDistance), DistanceMax(leashDistance), true)
    if !ok
        Debug.Trace("[SkyrimNet_Leashed] ApplyToTiePoint returned false")
        UnequipTypeArmor(leashed, leashArmor, keepCount)
        ForgetPair(leashed)
        return false
    endif
    if !LeashMeshSurvivesHider(leashed)
        ; A fallback or NarrateMeshFailed speaks for this; skip the OnUnleash line.
        MarkSuppressed(leashed)
        DisconnectFramework(leashed)
        UnequipTypeArmor(leashed, leashArmor, keepCount)
        ForgetPair(leashed)
        return false
    endif
    SkyrimNet_Leashed_Native.NotifyLeash(None, leashed, kind, leashDistance, bodyPart, true)
    if bodyPart == "wrists"
        ApplyWristBind(leashed)
    endif
    return true
EndFunction

; kind: "playerSensitive" (1 if player involved else 2), "stumble" (always 2), "taut" (short-lived event),
; "optional" (DirectNarration only when the player can see and the speech queue is empty).
; extra is the holder or give-receiver so a player in that role counts as involved / able to see.
Function Narrate(String content, Actor originator, Actor target, String kind, Actor leashed, Actor extra)
    if content == ""
        return
    endif
    if kind == "taut"
        String eventId = "leash_taut"
        if leashed
            eventId = "leash_taut_" + leashed.GetFormID()
        endif
        Int ttlMs = (PullCooldown * 1000.0) as Int
        if ttlMs < 1000
            ttlMs = 8000
        endif
        Actor source = originator
        if source == None
            source = leashed
        endif
        SkyrimNetApi.RegisterShortLivedEvent(eventId, "leash", content, "", ttlMs, source, target)
        return
    endif
    if WouldDirectNarrate(originator, target, kind, leashed, extra)
        SkyrimNetApi.DirectNarration(content, originator, target)
    else
        SkyrimNetApi.RegisterEvent("leash", content, originator, target)
    endif
EndFunction

; Narrate's choice for a non-"taut" kind: true for DirectNarration, false for RegisterEvent.
Bool Function WouldDirectNarrate(Actor originator, Actor target, String kind, Actor leashed, Actor extra)
    Actor player = Game.GetPlayer()
    Bool playerCanSee = originator == player || leashed == player || extra == player
    if !playerCanSee && leashed && player.HasLOS(leashed)
        playerCanSee = true
    endif
    if !playerCanSee
        return false
    endif
    if kind == "optional" || kind == "stumble"
        return SkyrimNetApi.GetSpeechQueueSize() == 0
    endif
    Bool includesPlayer = originator == player || target == player || leashed == player || extra == player
    return includesPlayer || SkyrimNetApi.GetSpeechQueueSize() == 0
EndFunction

Actor Function NarrateListener(Actor subject, Actor leashed, Actor holder)
    if leashed && leashed != subject
        return leashed
    endif
    if holder && holder != subject
        return holder
    endif
    return None
EndFunction

; id: the requested catalog leash (LeashIdFor). The DD wording and hint only apply when the
; hider hides that leash; with its slot in aiHiderOverrideSlots the failure is something else.
Function NarrateMeshFailed(Actor holder, Actor leashed, String id)
    if leashed == None
        return
    endif
    String kind = LeashIdKind(id)
    String raceLabel = BeastRaceLabel(leashed)
    String content
    if DDHidesLeash(MeshOwnerFor(holder, leashed, kind), id)
        if holder
            content = ActorLabel(holder) + " tries and fails to leash " + ActorLabel(leashed) + " with a " + SpokenKind(kind) + " leash."
        else
            content = "The collar will not stay on over " + Possessive(leashed) + " bindings."
        endif
        if !DeviceHiderHintShown
            DeviceHiderHintShown = true
            Debug.MessageBox("Devious Devices hides normal armor on bound NPCs, including leash collars and ropes. To show leashes on them, add 45 (collars, neck ropes) and 58 (waist rope) to aiHiderOverrideSlots in SKSE/Plugins/DeviousDevices.ini, or install the optional 'Devious Devices NG: show leash collars and ropes' patch from the SkyrimNet Leashed installer. Restart the game afterwards.")
        endif
    elseif holder
        if raceLabel == "Argonian"
            content = ActorLabel(holder) + " tries to leash " + ActorLabel(leashed) + ", but the collar will not sit on Argonian scales."
        elseif raceLabel == "Khajiit"
            content = ActorLabel(holder) + " tries to leash " + ActorLabel(leashed) + ", but the collar will not sit on Khajiit fur."
        else
            content = ActorLabel(holder) + " tries to leash " + ActorLabel(leashed) + ", but the collar will not stay on."
        endif
    else
        if raceLabel == "Argonian"
            content = "The collar will not sit on " + Possessive(leashed) + " Argonian scales."
        elseif raceLabel == "Khajiit"
            content = "The collar will not sit on " + Possessive(leashed) + " Khajiit fur."
        else
            content = "The collar will not stay on " + ActorLabel(leashed) + "."
        endif
    endif
    Debug.Notification(content)
    Narrate(content, holder, leashed, "playerSensitive", leashed, holder)
EndFunction

Function NarrateApply(Actor subject, Actor leashed, Actor holder, String style, String leashDistance, String kind, String bodyPart)
    String spokenKind = SpokenKind(kind)
    String content = ActorLabel(subject) + " " + StyleWord(style) + " leashes " + Possessive(leashed) + " " + bodyPart + " with a " + SpokenDistance(leashDistance) + " " + spokenKind + " leash"
    if holder
        content += "."
    else
        content += " and leaves it hanging."
    endif
    Narrate(content, subject, NarrateListener(subject, leashed, holder), "playerSensitive", leashed, holder)
EndFunction

Function LeashedToHolder(Actor subject, Actor leashed, Actor holder, String style, String leashDistance, String leashType, String body_part)
    if leashed == None
        Debug.Trace("[SkyrimNet_Leashed] LeashedToHolder skipped: missing leashed")
        return
    endif
    if holder == leashed
        Debug.Trace("[SkyrimNet_Leashed] LeashedToHolder refused: " + ActorLabel(holder) + " cannot leash themselves")
        return
    endif
    if RefuseApply("LeashedToHolder", leashed, holder)
        return
    endif
    Bool held = DhlpBegin(leashed, holder)
    LeashedToHolderApply(subject, leashed, holder, style, leashDistance, leashType, body_part)
    DhlpEnd(held)
EndFunction

Function LeashedToHolderApply(Actor subject, Actor leashed, Actor holder, String style, String leashDistance, String leashType, String body_part)
    String kind = ResolveKind(holder, leashed, leashType)
    String bodyPart = ResolveBodyPart(holder, leashed, body_part)
    ; An untracked worn leash (e.g. DOM's Neck Chain): pick it up as it is, never add a second collar.
    if FindLeashedIndex(leashed) < 0 && !LeashFramework.IsLeashed(leashed) && WearsLeashArmor(leashed)
        kind = DetectKind(holder, leashed)
        bodyPart = DetectBodyPart(holder, leashed)
        Debug.Trace("[SkyrimNet_Leashed] LeashedToHolder adopts worn leash on " + ActorLabel(leashed) + " kind=" + kind + " body=" + bodyPart)
    endif
    String distance = ResolveDistance(leashed, leashDistance)
    if subject == None
        if holder
            subject = holder
        else
            subject = leashed
        endif
    endif
    if holder == None
        kind = KindForDangling(kind)
        if !ApplyDangling(leashed, style, distance, kind, bodyPart)
            Debug.Trace("[SkyrimNet_Leashed] LeashedToHolder dangling failed for " + ActorLabel(leashed))
            if DanglingBlocked
                Debug.Notification("The leash can't hang from " + Possessive(leashed) + " " + bodyPart + ": something is already worn there.")
            endif
            return
        endif
        NarrateApply(subject, leashed, None, style, distance, kind, bodyPart)
        return
    endif
    String used = ApplyToHolder(holder, leashed, style, distance, kind, bodyPart)
    if used == ""
        Debug.Trace("[SkyrimNet_Leashed] LeashedToHolder failed for " + ActorLabel(holder) + " -> " + ActorLabel(leashed))
        return
    endif
    ; Another leash went on (standalone chain or a fallback): narrate that one, not the requested one.
    if CachedIsStandalone(leashed)
        kind = CachedKind(leashed)
        bodyPart = CachedBodyPart(leashed)
    elseif used != LeashIdFor(kind, bodyPart)
        kind = LeashIdKind(used)
        bodyPart = LeashIdBody(used)
    endif
    NarrateApply(subject, leashed, holder, style, distance, kind, bodyPart)
EndFunction

; SexLab TargetMenu leash panel (papyrusQuery): '' = not leashed, 'world' = tied to a point,
; '<holderFormId>|<holderName>' = held, 'dangling' = wears a Leash.esm leash mesh nothing tracks
; (e.g. DOM's collar). Falls back to the plugin's faction / recorded-pair check (same as the
; hotkey panel) when LeashFramework does not report the leash.
String Function LeashStatus(Actor leashed) Global
    if leashed == None
        return ""
    endif
    if !LeashFramework.IsLeashed(leashed)
        String nativeStatus = SkyrimNet_Leashed_Native.LeashStatus(leashed)
        if nativeStatus == "" && WearsLeashArmorGlobal(leashed)
            return "dangling"
        endif
        return nativeStatus
    endif
    Actor holder = LeashFramework.GetLeashHolder(leashed)
    if holder == None
        return "world"
    endif
    return holder.GetFormID() + "|" + holder.GetDisplayName()
EndFunction

Function TakeLeash(Actor subject, Actor leashed)
    if subject == None || leashed == None
        return
    endif
    if RefuseApply("TakeLeash", leashed, subject)
        return
    endif
    Bool held = DhlpBegin(leashed, subject)
    TakeLeashApply(subject, leashed)
    DhlpEnd(held)
EndFunction

Function TakeLeashApply(Actor subject, Actor leashed)
    String kind = DetectKind(subject, leashed)
    String bodyPart = DetectBodyPart(subject, leashed)
    String distance = ResolveDistance(leashed, "")
    String style = CachedStyle(leashed)
    if ApplyToHolder(subject, leashed, style, distance, kind, bodyPart) == ""
        Debug.Trace("[SkyrimNet_Leashed] TakeLeash failed for " + ActorLabel(subject) + " -> " + ActorLabel(leashed))
        return
    endif
    Narrate(ActorLabel(subject) + " takes " + Possessive(leashed) + " leash.", subject, NarrateListener(subject, leashed, subject), "playerSensitive", leashed, subject)
EndFunction

Function GiveLeash(Actor subject, Actor leashed, Actor receiver)
    if subject == None || leashed == None
        return
    endif
    if receiver == leashed
        Debug.Trace("[SkyrimNet_Leashed] GiveLeash skipped: receiver cannot be the leashed actor")
        return
    endif
    if receiver && receiver == subject
        Debug.Trace("[SkyrimNet_Leashed] GiveLeash skipped: receiver cannot be the subject")
        return
    endif
    if RefuseApply("GiveLeash", leashed, receiver)
        return
    endif
    Bool held = DhlpBegin(leashed, receiver)
    GiveLeashApply(subject, leashed, receiver)
    DhlpEnd(held)
EndFunction

Function GiveLeashApply(Actor subject, Actor leashed, Actor receiver)
    String kind = DetectKind(receiver, leashed)
    String bodyPart = DetectBodyPart(receiver, leashed)
    String distance = ResolveDistance(leashed, "")
    String style = CachedStyle(leashed)
    if receiver == None
        kind = KindForDangling(kind)
        if !ApplyDangling(leashed, style, distance, kind, bodyPart)
            Debug.Trace("[SkyrimNet_Leashed] GiveLeash dangling failed for " + ActorLabel(leashed))
            if DanglingBlocked
                Narrate(ActorLabel(subject) + " drops " + Possessive(leashed) + " leash, and it falls away. " + ActorLabel(leashed) + " is no longer leashed.", subject, NarrateListener(subject, leashed, None), "playerSensitive", leashed, None)
            endif
            return
        endif
        Narrate(ActorLabel(subject) + " drops " + Possessive(leashed) + " leash.", subject, NarrateListener(subject, leashed, None), "playerSensitive", leashed, None)
        return
    endif
    if ApplyToHolder(receiver, leashed, style, distance, kind, bodyPart) == ""
        Debug.Trace("[SkyrimNet_Leashed] GiveLeash failed for " + ActorLabel(subject) + " -> " + ActorLabel(receiver))
        return
    endif
    Narrate(ActorLabel(subject) + " gives " + Possessive(leashed) + " leash to " + ActorLabel(receiver) + ".", subject, leashed, "playerSensitive", leashed, receiver)
EndFunction

; Panel "let hang": the collar stays on, nothing holds or ties the other end.
Function LetLeashHang(Actor subject, Actor leashed)
    if leashed == None
        Debug.Trace("[SkyrimNet_Leashed] LetLeashHang skipped: missing leashed")
        return
    endif
    if subject == None
        subject = leashed
    endif
    Bool frameworkLeashed = LeashFramework.IsLeashed(leashed)
    Bool recorded = FindLeashedIndex(leashed) >= 0
    if frameworkLeashed && !recorded
        Debug.Trace("[SkyrimNet_Leashed] LetLeashHang refused: " + ActorLabel(leashed) + " is leashed by another mod")
        Debug.Notification(ActorLabel(leashed) + "'s leash belongs to another mod.")
        return
    endif
    if DhlpBlocks(leashed, CachedHolder(leashed))
        Debug.Trace("[SkyrimNet_Leashed] LetLeashHang refused: DHLP suspended (another mod's player scene)")
        return
    endif
    Bool held = DhlpBegin(leashed, None)
    LetLeashHangApply(subject, leashed, frameworkLeashed, recorded)
    DhlpEnd(held)
EndFunction

Function LetLeashHangApply(Actor subject, Actor leashed, Bool frameworkLeashed, Bool recorded)
    if !frameworkLeashed && !recorded
        if WearsLeashArmor(leashed)
            ; Untracked collar (e.g. DOM's) already dangles; don't adopt it.
            Debug.Trace("[SkyrimNet_Leashed] LetLeashHang skipped: leash already hangs from " + ActorLabel(leashed) + " (untracked)")
        else
            Debug.Trace("[SkyrimNet_Leashed] LetLeashHang skipped: " + ActorLabel(leashed) + " is not leashed")
        endif
        return
    endif
    Actor holder = None
    if frameworkLeashed
        holder = LeashFramework.GetLeashHolder(leashed)
    endif
    if holder == None
        holder = CachedHolder(leashed)
    endif
    ; Holder-less here means tied: by the Framework, or by a record the Framework has dropped.
    Bool tied = holder == None
    if !frameworkLeashed && holder == None && !CachedIsTied(leashed)
        Debug.Trace("[SkyrimNet_Leashed] LetLeashHang skipped: leash already hangs from " + ActorLabel(leashed))
        return
    endif
    String kind = KindForDangling(DetectKind(holder, leashed))
    String bodyPart = DetectBodyPart(holder, leashed)
    String distance = ResolveDistance(leashed, "")
    String style = CachedStyle(leashed)
    ; Nothing holds the other end any more, so there is nothing to struggle against.
    EndStruggle(leashed, false)
    Bool hung = ApplyDangling(leashed, style, distance, kind, bodyPart)
    if !hung && !DanglingBlocked
        Debug.Trace("[SkyrimNet_Leashed] LetLeashHang dangling failed for " + ActorLabel(leashed))
        return
    endif
    String content = ""
    if !hung
        ; Something else is worn where the leash would hang (standalone mode): the leash comes off.
        String gone = ActorLabel(leashed) + " is no longer leashed."
        if tied
            content = ActorLabel(subject) + " unties " + Possessive(leashed) + " leash, and it falls away. " + gone
        elseif holder && holder != subject
            content = ActorLabel(subject) + " takes " + Possessive(leashed) + " leash from " + ActorLabel(holder) + " and lets it fall away. " + gone
        else
            content = ActorLabel(subject) + " lets go of " + Possessive(leashed) + " leash, and it falls away. " + gone
        endif
    elseif tied
        content = ActorLabel(subject) + " unties " + Possessive(leashed) + " leash and leaves it hanging from " + Possessive(leashed) + " " + bodyPart + "."
    elseif holder && holder != subject
        content = ActorLabel(subject) + " takes " + Possessive(leashed) + " leash from " + ActorLabel(holder) + " and leaves it hanging."
    else
        content = ActorLabel(subject) + " lets go of " + Possessive(leashed) + " leash and leaves it hanging."
    endif
    Narrate(content, subject, NarrateListener(subject, leashed, holder), "playerSensitive", leashed, holder)
EndFunction

Function LeashedToTiePoint(Actor subject, Actor leashed, String style, String leashDistance, String leashType, String body_part, String tiePoint)
    if leashed == None
        return
    endif
    if RefuseApply("LeashedToTiePoint", leashed, None)
        return
    endif
    Bool held = DhlpBegin(leashed, None)
    LeashedToTiePointApply(subject, leashed, style, leashDistance, leashType, body_part, tiePoint)
    DhlpEnd(held)
EndFunction

Function LeashedToTiePointApply(Actor subject, Actor leashed, String style, String leashDistance, String leashType, String body_part, String tiePoint)
    ; Retie only moves the world anchor. Keep the current mesh/length even if the
    ; panel sent its default type (rope) because the type pulldown is hidden.
    Bool alreadyLeashed = LeashFramework.IsLeashed(leashed) || FindLeashedIndex(leashed) >= 0
    String kind = ""
    String bodyPart = ""
    String distance = ""
    if alreadyLeashed
        kind = DetectKind(None, leashed)
        bodyPart = DetectBodyPart(None, leashed)
        distance = ResolveDistance(leashed, "")
    else
        kind = ResolveKind(None, leashed, leashType)
        bodyPart = ResolveBodyPart(None, leashed, body_part)
        distance = ResolveDistance(leashed, leashDistance)
    endif
    String point = NormalizeTiePoint(tiePoint)
    if subject == None
        subject = leashed
    endif
    if ApplyToTiePoint(leashed, style, distance, kind, bodyPart, point) == ""
        Debug.Trace("[SkyrimNet_Leashed] LeashedToTiePoint failed for " + ActorLabel(leashed))
        return
    endif
    Narrate(ActorLabel(subject) + " ties " + Possessive(leashed) + " leash to the " + point + ".", subject, NarrateListener(subject, leashed, None), "playerSensitive", leashed, None)
EndFunction

Function LeashedRefused(Actor subject, Actor leashed)
    if subject == None || leashed == None
        return
    endif
    Narrate(ActorLabel(leashed) + " refused to be leashed by " + ActorLabel(subject) + ".", leashed, subject, "playerSensitive", leashed, subject)
EndFunction

String Function StruggleAnimEvent(String bodyPart)
    if bodyPart == "wrists"
        return "DDRegCuffsFrontStruggle02"
    elseif bodyPart == "waist"
        return "DDChastityBeltStruggle01"
    endif
    return "DDCollarStruggle01"
EndFunction

String Function StruggleBodyPart(Actor who)
    Actor holder = LeashFramework.GetLeashHolder(who)
    if holder == None
        holder = CachedHolder(who)
    endif
    return DetectBodyPart(holder, who)
EndFunction

Function ResolveControllers()
    ; SexLab "AnimatingFaction", the same form LeashFramework's ActorRestrictions blocks.
    SexLabAnimatingFaction = None
    if Game.GetModByName("SexLab.esm") != 255
        SexLabAnimatingFaction = Game.GetFormFromFile(0xE50F, "SexLab.esm") as Faction
    endif
    ; OActor.IsInOStim is native in OStim.dll; only call it when OStim is loaded.
    OStimLoaded = Game.GetModByName("OStim.esp") != 255
    ; Diary of Mine poses, ties and flee_and_cower (its default pose is Anim_BleedOutStart).
    DOMActionPosing = None
    DOMActionTied = None
    DOMActionFleeing = None
    if Game.GetModByName("DiaryOfMine.esm") != 255
        DOMActionPosing = Game.GetFormFromFile(0x58AB48, "DiaryOfMine.esm") as Faction
        DOMActionTied = Game.GetFormFromFile(0x58AB49, "DiaryOfMine.esm") as Faction
        DOMActionFleeing = Game.GetFormFromFile(0x58AB4A, "DiaryOfMine.esm") as Faction
    endif
EndFunction

; Something else owns the actor's animation: OStim, SexLab, Diary of Mine, furniture, a kill move, or a mount.
; Struggle idles would fight it, and IdleForceDefaultState would break it.
String Function AnimationController(Actor who)
    if who == None
        return ""
    endif
    if DhlpSuspended && who == Game.GetPlayer()
        return "DHLP"
    endif
    if SexLabAnimatingFaction && who.IsInFaction(SexLabAnimatingFaction)
        return "SexLab"
    endif
    if OStimLoaded && OActor.IsInOStim(who)
        return "OStim"
    endif
    if (DOMActionPosing && who.IsInFaction(DOMActionPosing)) || (DOMActionTied && who.GetFactionRank(DOMActionTied) > 0) || (DOMActionFleeing && who.GetFactionRank(DOMActionFleeing) == 1)
        return "Diary of Mine"
    endif
    if who.GetSitState() != 0
        return "furniture"
    endif
    if who.IsInKillMove()
        return "kill move"
    endif
    if who.IsOnMount()
        return "mount"
    endif
    return ""
EndFunction

Function PlayStruggleAnim(Actor who)
    if who == None
        return
    endif
    ; Idle events into a ragdolled/knocked-down actor can leave it unable to get up.
    if !who.Is3DLoaded() || SkyrimNet_Leashed_Native.IsKnockedDown(who)
        Debug.Trace("[SkyrimNet_Leashed] PlayStruggleAnim skipped: knocked down or no 3D " + ActorLabel(who))
        return
    endif
    if AnimationController(who) != ""
        Debug.Trace("[SkyrimNet_Leashed] PlayStruggleAnim skipped: " + ActorLabel(who) + " is controlled by " + AnimationController(who))
        return
    endif
    String eventName = StruggleAnimEvent(StruggleBodyPart(who))
    Bool moving = ActorIsLocomoting(who)
    ; The calls above yield, and a ragdoll or pull can land during them.
    if SkyrimNet_Leashed_Native.IsKnockedDown(who) || FindStruggleIndex(who) < 0
        Debug.Trace("[SkyrimNet_Leashed] PlayStruggleAnim skipped: no longer struggling " + ActorLabel(who))
        return
    endif
    Debug.Trace("[SkyrimNet_Leashed] PlayStruggleAnim " + ActorLabel(who) + " " + eventName)
    if !moving
        Debug.SendAnimationEvent(who, "IdleNervous")
    endif
    Debug.SendAnimationEvent(who, eventName)
EndFunction

Function StopStruggleAnim(Actor who)
    ; Knocked down: the get-up resets the graph; GetUpEnd / the watchdog reapply the wrist bind.
    if who && !SkyrimNet_Leashed_Native.IsKnockedDown(who)
        Debug.SendAnimationEvent(who, "IdleForceDefaultState")
        if StruggleBodyPart(who) == "wrists"
            ApplyWristBind(who)
        endif
    endif
EndFunction

Bool Function ActorIsLocomoting(Actor who)
    if who == None
        return false
    endif
    if who.IsRunning() || who.IsSprinting() || who.IsSwimming()
        return true
    endif
    return who.GetAnimationVariableFloat("Speed") > 10.0
EndFunction

Function EndStruggle(Actor who, Bool narrateStop)
    if who == None
        return
    endif
    Int i = FindStruggleIndex(who)
    if i < 0
        return
    endif
    ClearStruggleSlot(i)
    SkyrimNet_Leashed_Native.NotifyStruggle(who, false)
    StopStruggleAnim(who)
    RefreshUpdates()
    ReleaseStruggleDhlp(who)
    if narrateStop
        Actor holder = LeashFramework.GetLeashHolder(who)
        if holder == None
            holder = CachedHolder(who)
        endif
        Narrate(ActorLabel(who) + " stops struggling against the leash.", who, NarrateListener(who, who, holder), "playerSensitive", who, holder)
    endif
EndFunction

; Ends the struggle without touching the animation graph (another mod owns it).
Function EndStruggleQuiet(Actor who)
    Int i = FindStruggleIndex(who)
    if i < 0
        return
    endif
    ClearStruggleSlot(i)
    SkyrimNet_Leashed_Native.NotifyStruggle(who, false)
    RefreshUpdates()
    ReleaseStruggleDhlp(who)
EndFunction

Function ReleaseStruggleDhlp(Actor who)
    if StruggleDhlpHeld && who == Game.GetPlayer()
        StruggleDhlpHeld = false
        DhlpEnd(true)
    endif
EndFunction

; Always tell the LLM the struggle is over, or it keeps acting as if it is still going.
Function StruggleStoppedEvent(Actor who)
    if who == None
        return
    endif
    Actor holder = LeashFramework.GetLeashHolder(who)
    if holder == None
        holder = CachedHolder(who)
    endif
    Actor target = holder
    if holder == who
        target = None
    endif
    String content = ActorLabel(who) + " stops struggling against the leash."
    Debug.Trace("[SkyrimNet_Leashed] StruggleStoppedEvent " + content)
    SkyrimNetApi.RegisterEvent("leash", content, who, target)
EndFunction

Float Function EscapeDirectNarrateWait()
    Float interval = SkyrimNet_Leashed_Native.StruggleNarrationInterval()
    if interval < 1.0
        interval = 5.0
    endif
    Float cooldown = SkyrimNet_Leashed_Native.StruggleCooldown()
    if cooldown < 1.0
        cooldown = 20.0
    endif
    if cooldown > interval
        return cooldown
    endif
    return interval
EndFunction

Function PulseStruggleEvent(Actor subject)
    if subject == None
        return
    endif
    String eventId = "leash_struggle_" + subject.GetFormID()
    Actor holder = LeashFramework.GetLeashHolder(subject)
    if holder == None
        holder = CachedHolder(subject)
    endif
    Actor target = holder
    if holder == None || holder == subject
        target = None
    endif
    String content = ActorLabel(subject) + " continues to struggle with " + PossessivePronoun(subject) + " leash."
    Debug.Trace("[SkyrimNet_Leashed] PulseStruggleEvent " + content)
    SkyrimNetApi.RegisterShortLivedEvent(eventId, "leash", content, "", 1500, subject, target)
EndFunction

Function NarrateStillStruggling(Actor subject)
    if subject == None
        return
    endif
    Actor holder = LeashFramework.GetLeashHolder(subject)
    if holder == None
        holder = CachedHolder(subject)
    endif
    String content = "Despite " + Possessive(subject) + " attempts, the leash holds."
    Debug.Trace("[SkyrimNet_Leashed] NarrateStillStruggling " + content)
    Narrate(content, subject, NarrateListener(subject, subject, holder), "optional", subject, holder)
EndFunction

Event OnUpdate()
    EnsureCache()
    Float now = Utility.GetCurrentRealTime()
    Float wait = EscapeDirectNarrateWait()
    Float maxDuration = SkyrimNet_Leashed_Native.StruggleMaxDuration()
    Int i = 0
    while i < StrugglingActors.Length
        Actor who = StrugglingActors[i]
        if who
            if now < StruggleStarted[i]
                StruggleStarted[i] = now
            endif
            String controller = AnimationController(who)
            if !SkyrimNet_Leashed_Native.StruggleEnabled() || who.IsDead() || (!LeashFramework.IsLeashed(who) && FindLeashedIndex(who) < 0)
                EndStruggle(who, false)
            elseif controller != ""
                Debug.Trace("[SkyrimNet_Leashed] Struggle ended: " + ActorLabel(who) + " is controlled by " + controller)
                EndStruggleQuiet(who)
                StruggleStoppedEvent(who)
            elseif SkyrimNet_Leashed_Native.IsKnockedDown(who)
                ; Covers engine ragdolls that send no LeashFramework event. The get-up resets the graph.
                Debug.Trace("[SkyrimNet_Leashed] Struggle ended: " + ActorLabel(who) + " is knocked down")
                EndStruggleQuiet(who)
                StruggleStoppedEvent(who)
            elseif SkyrimNet_Leashed_Native.IsBeingPulled(who)
                ; A struggle that started as the pull began, after its handler found no slot to end.
                Debug.Trace("[SkyrimNet_Leashed] Struggle ended: " + ActorLabel(who) + " is being pulled")
                EndStruggle(who, false)
                StruggleStoppedEvent(who)
            elseif (now - StruggleStarted[i]) >= maxDuration
                Debug.Trace("[SkyrimNet_Leashed] Struggle ended: " + ActorLabel(who) + " reached " + maxDuration + "s")
                EndStruggle(who, false)
                StruggleStoppedEvent(who)
            else
                PlayStruggleAnim(who)
                PulseStruggleEvent(who)
                if (now - StruggleLastNarrate[i]) >= wait
                    StruggleLastNarrate[i] = now
                    NarrateStillStruggling(who)
                endif
            endif
        endif
        i += 1
    endwhile
    TickDowned()
EndEvent

Function StruggleExecute(Actor subject)
    if subject == None
        Debug.Trace("[SkyrimNet_Leashed] StruggleExecute skipped: missing subject")
        return
    endif
    Debug.Trace("[SkyrimNet_Leashed] StruggleExecute " + ActorLabel(subject) + " dd")
    if !SkyrimNet_Leashed_Native.StruggleEnabled()
        Debug.Trace("[SkyrimNet_Leashed] StruggleExecute skipped: struggle disabled")
        return
    endif
    if !LeashFramework.IsLeashed(subject) && FindLeashedIndex(subject) < 0
        Debug.Trace("[SkyrimNet_Leashed] StruggleExecute skipped: " + ActorLabel(subject) + " is not leashed")
        return
    endif
    if FindStruggleIndex(subject) >= 0
        Debug.Trace("[SkyrimNet_Leashed] StruggleExecute skipped: already struggling " + ActorLabel(subject))
        return
    endif
    String controller = AnimationController(subject)
    if controller != ""
        Debug.Trace("[SkyrimNet_Leashed] StruggleExecute skipped: " + ActorLabel(subject) + " is controlled by " + controller)
        return
    endif
    if SkyrimNet_Leashed_Native.IsKnockedDown(subject) || SkyrimNet_Leashed_Native.IsBeingPulled(subject)
        Debug.Trace("[SkyrimNet_Leashed] StruggleExecute skipped: " + ActorLabel(subject) + " is knocked down or being pulled")
        return
    endif
    Int i = EnsureStruggleIndex(subject)
    if i < 0
        Debug.Trace("[SkyrimNet_Leashed] StruggleExecute skipped: no struggle slot for " + ActorLabel(subject))
        return
    endif
    Actor holder = LeashFramework.GetLeashHolder(subject)
    if holder == None
        holder = CachedHolder(subject)
    endif
    String kind = SpokenKind(DetectKind(holder, subject))
    String bodyPart = DetectBodyPart(holder, subject)
    StruggleLastNarrate[i] = Utility.GetCurrentRealTime()
    if !StruggleDhlpHeld
        StruggleDhlpHeld = DhlpBegin(subject, None)
    endif
    SkyrimNet_Leashed_Native.NotifyStruggle(subject, true)
    RefreshUpdates()
    PlayStruggleAnim(subject)
    PulseStruggleEvent(subject)
    Narrate(ActorLabel(subject) + " struggles against the " + kind + " leash at their " + bodyPart + ", but it holds.", subject, NarrateListener(subject, subject, holder), "playerSensitive", subject, holder)
EndFunction

Function StopStruggleExecute(Actor subject)
    if subject == None
        Debug.Trace("[SkyrimNet_Leashed] StopStruggleExecute skipped: missing subject")
        return
    endif
    Debug.Trace("[SkyrimNet_Leashed] StopStruggleExecute " + ActorLabel(subject))
    if FindStruggleIndex(subject) < 0
        Debug.Trace("[SkyrimNet_Leashed] StopStruggleExecute skipped: not struggling " + ActorLabel(subject))
        return
    endif
    Actor holder = LeashFramework.GetLeashHolder(subject)
    if holder == None
        holder = CachedHolder(subject)
    endif
    EndStruggle(subject, false)
    Narrate(ActorLabel(subject) + " stops struggling to remove their leash.", subject, NarrateListener(subject, subject, holder), "optional", subject, holder)
EndFunction

Function UnleashTargetExecute(Actor subject, Actor target)
    if subject == None || target == None
        return
    endif
    if DhlpBlocks(subject, target)
        Debug.Trace("[SkyrimNet_Leashed] UnleashTargetExecute refused: DHLP suspended (another mod's player scene)")
        return
    endif
    Bool held = DhlpBegin(subject, target)
    UnleashTargetApply(subject, target)
    DhlpEnd(held)
EndFunction

Function UnleashTargetApply(Actor subject, Actor target)
    Actor holder = None
    Actor leashed = None
    Bool untracked = false
    if LeashFramework.IsLeashed(subject) && LeashFramework.GetLeashHolder(subject) == target
        holder = target
        leashed = subject
    elseif LeashFramework.IsLeashed(target)
        leashed = target
        holder = LeashFramework.GetLeashHolder(target)
        if holder == None
            holder = CachedHolder(target)
        endif
    elseif FindLeashedIndex(subject) >= 0 && CachedHolder(subject) == None
        leashed = subject
        holder = None
    elseif FindLeashedIndex(target) >= 0
        leashed = target
        holder = CachedHolder(target)
    elseif WearsLeashArmor(target)
        ; Leash mesh nothing tracks (e.g. DOM's collar): just take it off.
        leashed = target
        holder = None
        untracked = true
    endif
    if leashed == None
        Debug.Trace("[SkyrimNet_Leashed] UnleashTargetExecute skipped: could not resolve leashed")
        return
    endif
    if leashed == subject
        Debug.Trace("[SkyrimNet_Leashed] UnleashTargetExecute rejected: speaker cannot free themselves")
        return
    endif
    String kind = DetectKind(holder, leashed)
    String bodyPart = DetectBodyPart(holder, leashed)
    MarkSuppressed(leashed)
    Bool ok = false
    SkyrimNet_Leashed_Native.HoldRope(leashed)
    if holder == None
        ok = LeashFramework.DisconnectLeash(None, leashed)
    else
        ok = LeashFramework.DisconnectLeash(holder, leashed)
    endif
    if !ok
        ok = LeashFramework.DisconnectLeash(subject, target)
    endif
    if !ok
        ok = LeashFramework.DisconnectLeash(target, subject)
    endif
    Bool recorded = FindLeashedIndex(leashed) >= 0
    if ok || recorded || untracked
        EndStruggle(leashed, false)
        ; Take the armor off before narrating so a late OnUnleash finds nothing to re-dangle.
        UnequipPairArmor(holder, leashed, kind, bodyPart)
        ForgetPair(leashed)
        SkyrimNet_Leashed_Native.NotifyUnleash(leashed)
        Narrate(ActorLabel(subject) + " unclips the " + kind + " leash from " + Possessive(leashed) + " " + bodyPart + ".", subject, NarrateListener(subject, leashed, holder), "playerSensitive", leashed, holder)
    endif
EndFunction

Function UnleashSpeakerExecute(Actor subject)
    if subject == None
        return
    endif
    ; The speaker's pairs: as leashed, or as holder of a player's leash.
    Bool touchesPlayer = subject == Game.GetPlayer() || CachedHolder(Game.GetPlayer()) == subject || LeashFramework.GetLeashHolder(Game.GetPlayer()) == subject
    if DhlpSuspended && touchesPlayer
        Debug.Trace("[SkyrimNet_Leashed] UnleashSpeakerExecute refused: DHLP suspended (another mod's player scene)")
        return
    endif
    Bool held = false
    if touchesPlayer
        held = DhlpBegin(Game.GetPlayer(), None)
    endif
    UnleashSpeakerApply(subject)
    DhlpEnd(held)
EndFunction

Function UnleashSpeakerApply(Actor subject)
    EnsureCache()
    ; Collect the lines first; narrate only after the armor is off so a late OnUnleash
    ; finds nothing to re-dangle.
    Actor[] lineLeashed = new Actor[32]
    Actor[] lineHolders = new Actor[32]
    String[] lines = new String[32]
    Int lineCount = 0
    Int i = 0
    while i < CachedLeashed.Length
        Actor leashed = CachedLeashed[i]
        Actor holder = CachedHolders[i]
        if leashed && (leashed == subject || holder == subject)
            String kind = DetectKind(holder, leashed)
            String bodyPart = DetectBodyPart(holder, leashed)
            MarkSuppressed(leashed)
            EndStruggle(leashed, false)
            if lineCount < lines.Length
                lineLeashed[lineCount] = leashed
                lineHolders[lineCount] = holder
                lines[lineCount] = ActorLabel(subject) + " unclips the " + kind + " leash from " + Possessive(leashed) + " " + bodyPart + "."
                lineCount += 1
            endif
        endif
        i += 1
    endwhile
    Bool cacheMiss = LeashFramework.IsLeashed(subject) && FindLeashedIndex(subject) < 0
    Actor missHolder = None
    String missKind = ""
    String missBody = ""
    if cacheMiss
        missHolder = LeashFramework.GetLeashHolder(subject)
        missKind = DetectKind(missHolder, subject)
        missBody = DetectBodyPart(missHolder, subject)
        MarkSuppressed(subject)
    endif
    ; Untracked leash mesh on the speaker (e.g. DOM's collar): take it off too.
    Bool untracked = !cacheMiss && !LeashFramework.IsLeashed(subject) && FindLeashedIndex(subject) < 0 && WearsLeashArmor(subject)
    if untracked
        missKind = DetectKind(None, subject)
        missBody = DetectBodyPart(None, subject)
        MarkSuppressed(subject)
    endif
    i = 0
    while i < lineCount
        SkyrimNet_Leashed_Native.HoldRope(lineLeashed[i])
        i += 1
    endwhile
    if cacheMiss
        SkyrimNet_Leashed_Native.HoldRope(subject)
    endif
    LeashFramework.UnleashAll(subject)
    UnequipTrackedFor(subject)
    if cacheMiss || untracked
        UnequipPairArmor(missHolder, subject, missKind, missBody)
    endif
    EndStruggle(subject, false)
    SkyrimNet_Leashed_Native.NotifyUnleash(subject)
    i = 0
    while i < lineCount
        Narrate(lines[i], subject, NarrateListener(subject, lineLeashed[i], lineHolders[i]), "playerSensitive", lineLeashed[i], lineHolders[i])
        i += 1
    endwhile
    if cacheMiss || untracked
        Narrate(ActorLabel(subject) + " unclips the " + missKind + " leash from " + Possessive(subject) + " " + missBody + ".", subject, missHolder, "playerSensitive", subject, missHolder)
    endif
EndFunction

Function NarrateLeash(Actor leashed, String reason)
    if leashed == None || reason == "loaded" || IsSuppressed(leashed)
        return
    endif
    Actor holder = LeashFramework.GetLeashHolder(leashed)
    if holder == None
        holder = CachedHolder(leashed)
    endif
    String kind = DetectKind(holder, leashed)
    String bodyPart = DetectBodyPart(holder, leashed)
    String distance = SpokenDistance(ResolveDistance(leashed, ""))
    String style = CachedStyle(leashed)
    Actor originator = holder
    Actor targetActor = leashed
    String content = ""
    if holder == None
        if CachedIsTied(leashed) || FindLeashedIndex(leashed) < 0
            content = "A " + distance + " " + kind + " leash is tied to " + Possessive(leashed) + " " + bodyPart + "."
        else
            content = "A " + distance + " " + kind + " leash hangs from " + Possessive(leashed) + " " + bodyPart + "."
        endif
        originator = None
        targetActor = leashed
    else
        content = ActorLabel(holder) + " " + StyleWord(style) + " leashes " + Possessive(leashed) + " " + bodyPart + " with a " + distance + " " + kind + " leash."
    endif
    Narrate(content, originator, targetActor, "playerSensitive", leashed, holder)
EndFunction

Function NarrateUnleash(Actor leashed, String reason)
    if leashed == None || reason == "replaced"
        return
    endif
    ; ApplyDangling / explicit unleash MarkSuppressed then Disconnect. The delayed
    ; OnUnleash must not unequip the new collar or wipe the dangling/held cache.
    if IsSuppressed(leashed)
        return
    endif
    Actor holder = CachedHolder(leashed)
    if holder == None
        holder = LeashFramework.GetLeashHolder(leashed)
    endif
    String kind = DetectKind(holder, leashed)
    String bodyPart = DetectBodyPart(holder, leashed)
    Actor originator = holder
    Actor targetActor = leashed
    String content = ""
    if holder == None
        ; An explicit unleash has already unequipped the armor and forgotten the pair. A late
        ; OnUnleash (past the suppress window) must not re-dangle it from bones that have not
        ; refreshed yet, and must not speak again.
        Bool worn = WearsLeashArmor(leashed)
        Bool recorded = FindLeashedIndex(leashed) >= 0
        ; Already dangling (record with no holder, not tied): a dangling leash has no Framework
        ; connection, so this is the late OnUnleash of let hang / drop / ApplyDangling. The
        ; handler just ran NotifyUnleash; restore the native record and stay quiet.
        if recorded && CachedHolder(leashed) == None && !CachedIsTied(leashed) && !LeashFramework.IsLeashed(leashed)
            SkyrimNet_Leashed_Native.NotifyLeash(None, leashed, CachedKind(leashed), CachedDistance(leashed), CachedBodyPart(leashed), false)
            Debug.Trace("[SkyrimNet_Leashed] NarrateUnleash late event kept dangling: " + ActorLabel(leashed) + " (" + reason + ")")
            return
        endif
        if !worn && !recorded
            Debug.Trace("[SkyrimNet_Leashed] NarrateUnleash late event ignored: " + ActorLabel(leashed) + " has no record and no leash armor (" + reason + ")")
            return
        endif
        ; Narration mirrors what the player sees. The leashed actor owns every holder-less
        ; mesh: if it is still worn and renders, the leash stays on as dangling; if not, take it off.
        if CachedIsStandalone(leashed)
            ; Nothing was worn: the rope is gone with the Framework leash.
            content = "The " + kind + " leash comes loose from " + Possessive(leashed) + " " + bodyPart + ", and " + ActorLabel(leashed) + " is no longer leashed."
        else
            if worn && SkyrimNet_Leashed_Native.HasLeashBones(leashed)
                String dangleKind = KindForBodyPart(KindForDangling(kind), bodyPart)
                if ApplyDangling(leashed, CachedStyle(leashed), ResolveDistance(leashed, ""), kind, bodyPart)
                    content = "The " + dangleKind + " leash comes loose and now dangles from " + Possessive(leashed) + " " + bodyPart + "."
                    Narrate(content, None, leashed, "playerSensitive", leashed, None)
                    return
                endif
            endif
            content = "The " + kind + " leash will not stay on " + Possessive(leashed) + " " + bodyPart + ", and " + ActorLabel(leashed) + " is no longer leashed."
        endif
        originator = None
    else
        content = ActorLabel(holder) + " unclips the " + kind + " leash from " + Possessive(leashed) + " " + bodyPart + "."
    endif
    Narrate(content, originator, targetActor, "playerSensitive", leashed, holder)
    UnequipPairArmor(holder, leashed, kind, bodyPart)
    ForgetPair(leashed)
EndFunction

Bool Function ConsumePullCooldown(Actor leashed, Bool ragdoll)
    if leashed == None
        return false
    endif
    Int i = EnsureLeashedSlot(leashed)
    if i < 0
        return true
    endif
    Float now = Utility.GetCurrentRealTime()
    if ragdoll
        if now - LastPullTimes[i] < PullCooldown
            return false
        endif
        LastPullTimes[i] = now
        return true
    endif
    if now - LastTautTimes[i] < PullCooldown
        return false
    endif
    LastTautTimes[i] = now
    return true
EndFunction

Actor Function PullHolder(Actor leashed)
    Actor holder = LeashFramework.GetLeashHolder(leashed)
    if holder == None
        holder = CachedHolder(leashed)
    endif
    return holder
EndFunction

; toInjuryEngine: a ragdoll line is returned instead of sent, so Injury Engine can narrate it as the cause of
; the fall injury (Injury Engine decides DirectNarration or event). Returns "" when it was handled here.
; holder: the already-resolved PullHolder, so the line and the caller agree on it.
String Function NarratePull(Actor leashed, Bool ragdoll, Bool toInjuryEngine = false, Actor holder = None)
    if leashed == None
        return ""
    endif
    if !ConsumePullCooldown(leashed, ragdoll)
        if ragdoll
            Debug.Trace("[SkyrimNet_Leashed] ragdoll pull skipped: cooldown " + ActorLabel(leashed))
        else
            Debug.Trace("[SkyrimNet_Leashed] taut pull skipped: cooldown " + ActorLabel(leashed))
        endif
        return ""
    endif
    if holder == None
        holder = PullHolder(leashed)
    endif
    String kind = DetectKind(holder, leashed)
    String leashedName = ActorLabel(leashed)
    Actor originator = holder
    Actor targetActor = leashed
    String content = ""
    if ragdoll
        if holder
            content = "The " + kind + " leash yanks " + leashedName + " off their feet toward " + ActorLabel(holder) + "."
        else
            content = "The " + kind + " leash yanks " + leashedName + " off their feet."
        endif
    else
        if holder
            content = "The " + kind + " leash snaps taut and pulls " + leashedName + " toward " + ActorLabel(holder) + "."
        else
            content = "The " + kind + " leash snaps taut and pulls " + leashedName + "."
        endif
    endif
    String pullKind = "taut"
    if ragdoll
        pullKind = "stumble"
    endif
    if ragdoll
        Debug.Trace("[SkyrimNet_Leashed] ragdoll pull " + leashedName)
    else
        Debug.Trace("[SkyrimNet_Leashed] taut pull " + leashedName)
    endif
    if toInjuryEngine && ragdoll
        return content
    endif
    Narrate(content, originator, targetActor, pullKind, leashed, holder)
    return ""
EndFunction

; The SKSE side cannot reach LeashFramework's leash table, so every lifecycle event pushes
; the authoritative holder across. This runs before the narration filters, which skip the
; "loaded" and "replaced" reasons that still need to update the recorded pair.
Event OnLeashFrameworkLeash(String eventName, String strArg, Float numArg, Form sender)
    Actor leashed = sender as Actor
    ; Papyrus events lag: a leash that has already ended must not write a record.
    if leashed == None || !LeashFramework.IsLeashed(leashed)
        return
    endif
    Actor holder = LeashFramework.GetLeashHolder(leashed)
    Bool tied = holder == None
    SkyrimNet_Leashed_Native.NotifyLeash(holder, leashed, DetectKind(holder, leashed), ResolveDistance(leashed, ""), DetectBodyPart(holder, leashed), tied)
    NarrateLeash(leashed, strArg)
EndEvent

Event OnLeashFrameworkUnleash(String eventName, String strArg, Float numArg, Form sender)
    Actor leashed = sender as Actor
    ; A replacement sends OnUnleash before OnLeash; keep the old holder until the new one
    ; arrives so the pair never falls back to a guess in between.
    ; Suppressed disconnects (ApplyDangling) already wrote the new native record.
    if leashed && strArg != "replaced" && !IsSuppressed(leashed)
        EndStruggle(leashed, false)
        SkyrimNet_Leashed_Native.NotifyUnleash(leashed)
    endif
    NarrateUnleash(leashed, strArg)
EndEvent

Event OnLeashFrameworkPulled(String eventName, String strArg, Float numArg, Form sender)
    ; LF 1.1.7+: strArg names the pulled side. "holder" only happens under SetLeashFollower, which we never set.
    if strArg == "holder"
        return
    endif
    Actor leashed = sender as Actor
    if leashed == None || leashed.IsDead()
        return
    endif
    Actor holder = LeashFramework.GetLeashHolder(leashed)
    Float maxLen = LeashFramework.GetMaxLeashLength(leashed)
    ; Any pull ends struggle, including an actor-held follow-start before maxLength: the
    ; struggle idle can hold the actor still while the holder walks away.
    if FindStruggleIndex(leashed) >= 0
        EndStruggle(leashed, false)
        StruggleStoppedEvent(leashed)
    endif
    ; Only world-tie and at-or-beyond catch-up are yanks worth narrating.
    Bool yank = holder == None || (maxLen > 0.0 && numArg >= maxLen)
    if yank
        NarratePull(leashed, false)
    endif
EndEvent

Event OnLeashFrameworkRagdollPulled(String eventName, String strArg, Float numArg, Form sender)
    Actor leashed = sender as Actor
    if leashed == None || leashed.IsDead()
        return
    endif
    if FindStruggleIndex(leashed) >= 0
        EndStruggle(leashed, false)
        StruggleStoppedEvent(leashed)
    endif
    ; With Injury Engine, the yank line is the cause of its fall injury: one narration, or one event, with both.
    ; A pull skipped by the cooldown returns "" and injures nothing, so injuries never outpace their lines.
    Actor holder = PullHolder(leashed)
    String text = NarratePull(leashed, true, SkyrimNet_Leashed_Native.InjuryEngineFallDamage(), holder)
    WatchDowned(leashed)
    if text != "" && !SkyrimNet_Leashed_Native.InjuryEngineInjure(leashed, "falling", 2, holder, text, true)
        Narrate(text, holder, leashed, "stumble", leashed, holder)
    endif
    if CachedBodyPart(leashed) == "wrists"
        RegisterForAnimationEvent(leashed, "GetUpEnd")
    endif
EndEvent

Event OnAnimationEvent(ObjectReference akSource, String asEventName)
    if asEventName != "GetUpEnd"
        return
    endif
    Actor leashed = akSource as Actor
    UnregisterForAnimationEvent(akSource, "GetUpEnd")
    if leashed && CachedBodyPart(leashed) == "wrists"
        ApplyWristBind(leashed)
    endif
EndEvent
