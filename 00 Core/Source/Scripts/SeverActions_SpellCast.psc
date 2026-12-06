Scriptname SeverActions_SpellCast extends Quest
{Dispatcher for CastSpell action. Resolves spell + target, allocates a free
per-slot caster alias, and hands off to SeverActions_SpellCastAlias which
drives the animated cast through a usemagic AI package.}

ReferenceAlias Property SpellCastCaster00 Auto
ReferenceAlias Property SpellCastCaster01 Auto
ReferenceAlias Property SpellCastCaster02 Auto
ReferenceAlias Property SpellCastCaster03 Auto

Static Property XMarkerBase Auto
{FormID 0x3B from Skyrim.esm. Spawn template for aim markers.}

Int Property MaxAimDistance = 120 AutoReadOnly
{How far in front of the caster the aim marker is placed, in game units.}

SeverActions_SpellCast Function GetInstance() Global
    Quest kQuest = Game.GetFormFromFile(0x000D62, "SeverActions.esp") as Quest
    Return kQuest as SeverActions_SpellCast
EndFunction

; The CastSpell action's entry (castspell.yaml).
Function CastSpell_Execute(Actor akCaster, String spellName, String targetName, Bool bDualCasting, Bool bHealToFull, Bool bUseMagicka)
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] CastSpell_Execute ENTRY caster=" + akCaster + " spellName='" + spellName + "' target='" + targetName + "'")
    If !akCaster || akCaster.IsDead()
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] caster invalid or dead - abort")
        Return
    EndIf
    If akCaster.IsInCombat()
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] " + akCaster.GetDisplayName() + " in combat - abort")
        SkyrimNetApi.DirectNarration(akCaster.GetDisplayName() + " won't stop to cast a spell while fighting.", akCaster)
        Return
    EndIf
    ; The cast's override outranks an arrest's packages: a prisoner or a guard on task stays on them.
    If SeverActionsNativeExt2.Custody_IsHeld(akCaster) || SeverActionsNativeExt2.Native_ArrestSession_IsGuardOnTask(akCaster)
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] " + akCaster.GetDisplayName() + " is held or on an arrest - abort")
        Return
    EndIf

    ; Only a spell the caster knows, so the LLM cannot invent one.
    spellName = SpellNameFromList(spellName)
    Spell spellToCast = SeverActionsNative.FindSpellOnActor(akCaster, spellName) as Spell
    If !spellToCast
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] " + akCaster.GetDisplayName() + " doesn't know spell '" + spellName + "'")
        SkyrimNetApi.DirectNarration(akCaster.GetDisplayName() + " doesn't know the spell '" + spellName + "'.", akCaster)
        Return
    EndIf
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] resolved spell: " + spellToCast.GetName())

    ObjectReference targetRef = ResolveTarget(akCaster, spellToCast, targetName)
    If _RefuseCastOnDead(akCaster, spellToCast, targetRef as Actor)
        Return
    EndIf
    If _RefuseHarmfulCast(akCaster, spellToCast, targetRef as Actor)
        Return
    EndIf
    Bool markerPlaced = false
    If !targetRef
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] no target resolved - placing aim marker")
        targetRef = PlaceAimMarker(akCaster)
        markerPlaced = (targetRef != None)
    EndIf
    If !targetRef
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] no target AND no aim marker - abort")
        Return
    EndIf
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] target=" + targetRef + " markerPlaced=" + markerPlaced)

    ; No SkyrimNet event for a cast: it is visible in game and the action call already reached the LLM,
    ; so an event would only add a redundant line. Failures narrate so the player learns why
    ; (SpellCastAlias._GiveUpCast for a cast that never went out).
    _DispatchOneCast(akCaster, spellToCast, targetRef, bDualCasting, bUseMagicka, bHealToFull, markerPlaced)
EndFunction

String Function SpellNameFromList(String asName) Global
    {The spell's own name when the LLM copied a known-spells entry with its tag (0035: "Flames (harmful, aimed)").
     Only the tag is cut, so a name with parentheses of its own ("SexLab Matchmaker (Self)") stays whole.}
    Int cut = StringUtil.Find(asName, " (helpful")
    If cut < 0
        cut = StringUtil.Find(asName, " (harmful")
    EndIf
    If cut > 0
        Return StringUtil.Substring(asName, 0, cut)
    EndIf
    Return asName
EndFunction

Function NarrateCast(String asText, Actor akCaster) Global
    {DirectNarration from a caster about their own cast. A named originator passes none of SkyrimNet's speaker filters,
     so a caster in a scene (vanilla, SexLab or OStim) says nothing.}
    If !akCaster || SeverActionsNative.Native_IsActorInScene(akCaster) || SeverActionsNative.Native_Outfit_IsInAnimationScene(akCaster)
        Return
    EndIf
    SkyrimNetApi.DirectNarration(asText, akCaster)
EndFunction

Bool Function _RefuseCastOnDead(Actor akCaster, Spell akSpell, Actor akTarget)
    {True, after telling the caster why, when the named target is dead and the spell can do nothing to a corpse
     (Spell_NothingForTheDead). ResolveTarget still finds the dead: reanimation needs them.}
    If !akTarget || akTarget == akCaster || !akTarget.IsDead()
        Return false
    EndIf
    If !SeverActionsNativeExt2.Spell_NothingForTheDead(akSpell)
        Return false
    EndIf
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] " + akCaster.GetDisplayName() + ": " + akSpell.GetName() + \
        " refused, it does nothing to the dead (target " + akTarget + ")")
    NarrateCast(akCaster.GetDisplayName() + " holds back: " + akTarget.GetDisplayName() + " is dead, and " + \
        akSpell.GetName() + " finds nothing to take hold of in a corpse.", akCaster)
    Return true
EndFunction

Bool Function _RefuseHarmfulCast(Actor akCaster, Spell akSpell, Actor akTarget)
    {True, after telling the caster why, when a harmful spell (any effect the engine marks Hostile) is aimed at the player
     or a companion, would fly straight ahead (no named target) with the player in front, or is self-delivered: the
     game's self-delivered harmful spells are area blasts that strike everyone around the caster.}
    If !akSpell.IsHostile()
        Return false
    EndIf
    Actor player = Game.GetPlayer()
    String why = ""
    If SeverActionsNativeExt.Native_IsSelfDeliveredSpell(akSpell)
        why = " would strike everyone around them"
    ElseIf !akTarget
        ; The aim marker sits straight ahead of the caster, who in conversation usually faces the player.
        Float heading = akCaster.GetHeadingAngle(player)
        If akCaster.GetDistance(player) <= 2048.0 && heading >= -30.0 && heading <= 30.0
            why = " would fly at " + player.GetDisplayName()
        EndIf
    ElseIf akTarget != akCaster
        If akTarget == player || SeverActionsNativeExt2.FriendlyFire_IsProtected(akTarget)
            why = " would hurt " + akTarget.GetDisplayName() + ", not help them"
        EndIf
    EndIf
    If why == ""
        Return false
    EndIf
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] " + akCaster.GetDisplayName() + ": harmful " + akSpell.GetName() + \
        " refused (target " + akTarget + ")")
    SkyrimNetApi.DirectNarration(akCaster.GetDisplayName() + " holds back: " + akSpell.GetName() + " is a harmful spell and" + \
        why + ".", akCaster)
    Return true
EndFunction

Bool Function _RollMisfire(Actor akCaster, Spell akSpell)
    {True when an unstable spell misfired (the cast is off). The spell-failure settings scale it; off = never.}
    Float mult = 1.0
    SeverActions_SpellTeach teach = Game.GetFormFromFile(0x000D62, "SeverActions.esp") as SeverActions_SpellTeach
    If teach
        If teach.EnableFailureSystem
            mult = teach.FailureDifficultyMult
        Else
            mult = 0.0
        EndIf
    EndIf
    Int misfire = SeverActionsNativeExt2.Spell_MisfireChance(akCaster, akSpell, mult)
    If misfire < 0
        SkyrimNetApi.RegisterEvent("spell_mastered", akCaster.GetDisplayName() + " has grown into " + akSpell.GetName() + \
            ": it no longer slips from their grasp.", akCaster, None)
        Return false
    EndIf
    If misfire <= 0
        Return false
    EndIf
    If Utility.RandomInt(0, 99) < misfire
        _Misfire(akCaster, akSpell)
        Return true
    EndIf
    If SeverActionsNativeExt2.Spell_NotePractice(akCaster, akSpell)
        SkyrimNetApi.RegisterEvent("spell_mastered", akCaster.GetDisplayName() + " has practised " + akSpell.GetName() + \
            " until it no longer slips from their grasp.", akCaster, None)
    EndIf
    Return false
EndFunction

Function _Misfire(Actor akCaster, Spell akSpell)
    {An unstable spell slips: it fizzles, lashes back and costs the caster their magicka. It never takes them
     below a tenth of their health.}
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] " + akCaster.GetDisplayName() + " misfired " + akSpell.GetName())
    Debug.SendAnimationEvent(akCaster, "staggerStart")
    akCaster.DamageActorValue("Magicka", akCaster.GetActorValue("Magicka") * 0.5)
    Float maxHealth = akCaster.GetActorValueMax("Health")
    Float spare = akCaster.GetActorValue("Health") - maxHealth * 0.1
    If spare > 0.0
        Float hurt = maxHealth * 0.05
        If hurt > spare
            hurt = spare
        EndIf
        akCaster.DamageActorValue("Health", hurt)
    EndIf
    SkyrimNetApi.DirectNarration(akCaster.GetDisplayName() + "'s grip on " + akSpell.GetName() + \
        " slips; the spell fizzles and lashes back at them.", akCaster)
    SkyrimNetApi.RegisterEvent("spell_misfired", akCaster.GetDisplayName() + " tried to cast " + akSpell.GetName() + \
        ", a spell still beyond their skill, and it misfired.", akCaster, None)
EndFunction

; === Slot dispatch ===

; Starts one cast on a free slot: TRUE once the alias is armed, FALSE when all slots are busy or a
; precondition fails. ORDER MATTERS (bosn's clonePackageSpell pattern): bind the package and inject the
; spell, fill the target alias, and only then fill the caster alias. The caster fill re-evaluates packages
; at once; if the package still holds its placeholder spell or the target alias is empty, UseMagic starts
; with the wrong data and the cast silently aborts.
Bool Function _DispatchOneCast(Actor akCaster, Spell akSpell, ObjectReference akTarget, Bool bDualCasting, Bool bUseMagicka, Bool bHealToFull, Bool bMarkerIsTarget)
    ; One cast per caster at a time: two of theirs would share one clone (CloneSpellForCast), and the first
    ; cleanup would take it from the second. The heal-to-full recast clears its slot before dispatching.
    If _CasterHasSlot(akCaster)
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] " + akCaster.GetDisplayName() + " is already casting - refused")
        _AbortCastCleanup(akCaster, akTarget, bMarkerIsTarget, None)
        Return false
    EndIf
    ReferenceAlias slot = FindFreeSlot()
    If !slot
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] FindFreeSlot returned None - all 4 slots busy")
        SkyrimNetApi.DirectNarration(akCaster.GetDisplayName() + " is too busy to cast right now.", akCaster)
        _AbortCastCleanup(akCaster, akTarget, bMarkerIsTarget, None)
        Return false
    EndIf
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] _DispatchOneCast: assigned slot " + slot + " to " + akCaster.GetDisplayName())

    ; (1) Magicka pre-check, before any alias state is touched.
    If bUseMagicka
        Int spellCost = SeverActionsNativeExt.Native_GetEffectiveMagickaCost(akCaster, akSpell, bDualCasting)
        If spellCost > akCaster.GetActorValue("Magicka")
            SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] " + akCaster.GetDisplayName() + " low magicka (" + akCaster.GetActorValue("Magicka") + " < " + spellCost + ") - abort")
            SkyrimNetApi.DirectNarration(akCaster.GetDisplayName() + " doesn't have enough magicka to cast that.", akCaster)
            _AbortCastCleanup(akCaster, akTarget, bMarkerIsTarget, None)
            Return false
        EndIf
    EndIf

    ; (1b) A spell learned from far beyond the caster's skill (SpellLearnStore) can misfire, until their skill
    ; reaches it or practice settles it. The heal-to-full recast passes the clone, which is never unstable.
    If _RollMisfire(akCaster, akSpell)
        _AbortCastCleanup(akCaster, akTarget, bMarkerIsTarget, None)
        Return false
    EndIf

    ; (2) Rebind the alias's SlotPackage to the live package (see GetPackageForSlot).
    SeverActions_SpellCastAlias slotAlias = slot as SeverActions_SpellCastAlias
    Package livePackage = GetPackageForSlot(slot)
    If !livePackage
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] could not resolve live SlotPackage for slot " + slot)
        _AbortCastCleanup(akCaster, akTarget, bMarkerIsTarget, None)
        Return false
    EndIf
    slotAlias.SlotPackage = livePackage
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] rebound SlotPackage -> " + livePackage)

    ; (3) Inject a runtime clone, not the original: a distributed spell's (e.g. Requiem's) casting perk or
    ; hand-locked equip slot can stop UseMagic from ever reaching MagicCaster::CastSpell (it runs silently,
    ; the casters stay in state 0). The clone drops the perk and uses the EitherHand slot.
    Spell castSpell = SeverActionsNativeExt.Native_CloneSpellForCast(akCaster, akSpell, bDualCasting)
    Bool usedClone = (castSpell != None)
    If !castSpell
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] CloneSpellForCast returned None - falling back to original")
        castSpell = akSpell
    Else
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] cloned spell: " + castSpell)
    EndIf

    ; Tell SpellCastAlias.CleanupCast whether this is a clone: its RemoveSpell on the original would delete
    ; the NPC's real spell. Set or unset once per cast so no stale flag leaks in.
    If usedClone
        StorageUtil.SetIntValue(akCaster, "SeverSpellCast_WasCloned", 1)
    Else
        StorageUtil.UnsetIntValue(akCaster, "SeverSpellCast_WasCloned")
    EndIf

    If !SeverActionsNativeExt.Native_InjectSpellIntoPackage(livePackage, castSpell)
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] Native_InjectSpellIntoPackage returned false - abort")
        Spell cloneToRemove = None
        If usedClone
            cloneToRemove = castSpell
        EndIf
        _AbortCastCleanup(akCaster, akTarget, bMarkerIsTarget, cloneToRemove)
        Return false
    EndIf
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] spell injected: " + castSpell)

    ; Drop dialogue packages so the cast package can take precedence.
    SkyrimNetApi.UnregisterPackage(akCaster, "TalkToPlayer")

    ; (4) Target alias first: the package's Target (UID 4) resolves through the slot's target alias
    ; (ids 120-123) when the caster fill below triggers evaluation.
    If slotAlias.TargetAlias
        slotAlias.TargetAlias.ForceRefTo(akTarget)
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] target alias filled with " + akTarget)
    Else
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] WARNING TargetAlias not bound on slot")
    EndIf

    ; (5) Now the caster alias.
    slot.ForceRefTo(akCaster)
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCast] caster alias filled - engine should pick up package")
    ; The schedule quests (priority 101) outrank this caster alias: a caster the schedule holds comes off it, and the
    ; reconcile keeps her off while she holds the slot.
    SeverActions_ModuleBase.CallBool("followers", "leaveSchedule", akCaster)

    ; The same package as an override for the cast: the follow pool's quest ties this one at priority 95, so a
    ; companion kept her follow package, and any override (a Wait's at 100) outranks every alias package.
    ; 200 as the seat-mate's (FurnitureLib); SpellCastAlias.CleanupCast removes it. Not on a follower another
    ; framework owns (its package stack is its own), nor when another cast took this slot meanwhile.
    If slot.GetActorRef() == akCaster && !SeverActionsNativeExt2.Native_IsTrackOnlyFollower(akCaster)
        ActorUtil.AddPackageOverride(akCaster, livePackage, 200, 1)
    EndIf
    akCaster.EvaluatePackage()

    ; (6) Hand off to the alias for polling, with the spell the package holds.
    Return slotAlias.StartCastTracking(castSpell, akTarget, bDualCasting, bUseMagicka, bHealToFull, bMarkerIsTarget)
EndFunction

; Early-return cleanup for _DispatchOneCast: until StartCastTracking arms the alias nothing else owns what
; we created, so delete our aim marker (a persistent XMarker would leak per failed cast) and remove the clone.
Function _AbortCastCleanup(Actor akCaster, ObjectReference akTarget, Bool bMarkerIsTarget, Spell akClone)
    If bMarkerIsTarget && akTarget
        akTarget.Disable()
        akTarget.Delete()
    EndIf
    If akClone && akCaster
        akCaster.RemoveSpell(akClone)
        StorageUtil.UnsetIntValue(akCaster, "SeverSpellCast_WasCloned")
    EndIf
EndFunction

; The slot's cast package, read from the ESP by FormID on every cast: the alias's SlotPackage property is
; baked into the save and goes stale if the packages are regenerated. Update this map if their FormIDs move.
Package Function GetPackageForSlot(ReferenceAlias slot)
    If slot == SpellCastCaster00
        return Game.GetFormFromFile(0x00156039, "SeverActions.esp") as Package
    ElseIf slot == SpellCastCaster01
        return Game.GetFormFromFile(0x0015603A, "SeverActions.esp") as Package
    ElseIf slot == SpellCastCaster02
        return Game.GetFormFromFile(0x0015603B, "SeverActions.esp") as Package
    ElseIf slot == SpellCastCaster03
        return Game.GetFormFromFile(0x0015603C, "SeverActions.esp") as Package
    EndIf
    return None
EndFunction

; SpellCastAlias calls this for the next heal-to-full pass, with the run's counters. Takes any free slot (the
; finishing alias has already cleared itself), so the counters go to whichever slot the cast landed on.
Function RecastHeal(Actor akCaster, Spell akSpell, ObjectReference akTarget, Bool bDualCasting, Bool bUseMagicka, Int aiRecasts, Int aiStalls, Float afLastHP, Float afLastTime)
    If !akCaster || !akSpell || !akTarget
        Return
    EndIf
    If !_DispatchOneCast(akCaster, akSpell, akTarget, bDualCasting, bUseMagicka, true, false)
        Return
    EndIf
    SeverActions_SpellCastAlias slotAlias = _SlotOf(akCaster) as SeverActions_SpellCastAlias
    If slotAlias
        slotAlias.ContinueHealRun(akCaster, aiRecasts, aiStalls, afLastHP, afLastTime)
    EndIf
EndFunction

; Kept for an OnCastComplete frame an older script left in a save, which resumes into this call:
; the run it continues counts from zero.
Function RecastSameSlot(Actor akCaster, Spell akSpell, ObjectReference akTarget, Bool bDualCasting, Bool bUseMagicka, Bool bHealToFull)
    If !akCaster || !akSpell || !akTarget
        Return
    EndIf
    _DispatchOneCast(akCaster, akSpell, akTarget, bDualCasting, bUseMagicka, bHealToFull, false)
EndFunction

ReferenceAlias Function _SlotOf(Actor akCaster)
    If !akCaster
        Return None
    EndIf
    If SpellCastCaster00 && SpellCastCaster00.GetActorRef() == akCaster
        Return SpellCastCaster00
    ElseIf SpellCastCaster01 && SpellCastCaster01.GetActorRef() == akCaster
        Return SpellCastCaster01
    ElseIf SpellCastCaster02 && SpellCastCaster02.GetActorRef() == akCaster
        Return SpellCastCaster02
    ElseIf SpellCastCaster03 && SpellCastCaster03.GetActorRef() == akCaster
        Return SpellCastCaster03
    EndIf
    Return None
EndFunction

Bool Function _CasterHasSlot(Actor akCaster)
    Return _SlotOf(akCaster) != None
EndFunction

ReferenceAlias Function FindFreeSlot()
    If SpellCastCaster00 && !SpellCastCaster00.GetActorRef()
        return SpellCastCaster00
    EndIf
    If SpellCastCaster01 && !SpellCastCaster01.GetActorRef()
        return SpellCastCaster01
    EndIf
    If SpellCastCaster02 && !SpellCastCaster02.GetActorRef()
        return SpellCastCaster02
    EndIf
    If SpellCastCaster03 && !SpellCastCaster03.GetActorRef()
        return SpellCastCaster03
    EndIf
    return None
EndFunction

; === Target resolution ===

ObjectReference Function ResolveTarget(Actor akCaster, Spell spellToCast, String targetName)
    ; Self-delivered spells ignore targetName.
    If SeverActionsNativeExt.Native_IsSelfDeliveredSpell(spellToCast)
        return akCaster as ObjectReference
    EndIf

    String trimmed = SeverActionsNative.TrimString(targetName)

    ; "self" or the caster's own name => the caster (not the aim-marker path below).
    If SeverActionsNative.StringEquals(trimmed, "self") || SeverActionsNative.StringEquals(trimmed, akCaster.GetDisplayName())
        return akCaster as ObjectReference
    EndIf

    ; Empty / "none" / "0" => no named target; caller places aim marker.
    If trimmed == "" || trimmed == "0" || SeverActionsNative.StringEquals(trimmed, "none")
        return None
    EndIf

    ; FindActorByName covers nearby actors, NND names and fuzzy matches.
    Actor asActor = SeverActionsNative.FindActorByName(trimmed)
    If asActor
        return asActor as ObjectReference
    EndIf

    ; No match: the caller places an aim marker, so the spell fires at whatever is in front of the caster.
    return None
EndFunction

ObjectReference Function PlaceAimMarker(Actor akCaster)
    If !XMarkerBase
        XMarkerBase = Game.GetFormFromFile(0x00003B, "Skyrim.esm") as Static
    EndIf
    If !XMarkerBase
        return None
    EndIf
    ObjectReference marker = akCaster.PlaceAtMe(XMarkerBase, 1, true, false)
    If !marker
        return None
    EndIf
    ; Math.Sin/Cos take DEGREES, as GetAngleZ returns: no radians conversion.
    Float angle = akCaster.GetAngleZ()
    Float dx = MaxAimDistance * Math.Sin(angle)
    Float dy = MaxAimDistance * Math.Cos(angle)
    marker.MoveTo(akCaster, dx, dy, akCaster.GetHeight() - 35.0)
    return marker
EndFunction
