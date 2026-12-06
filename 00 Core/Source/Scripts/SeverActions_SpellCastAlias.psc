Scriptname SeverActions_SpellCastAlias extends ReferenceAlias
{Per-slot cast controller: filled with the caster, holds the slot's TargetAlias and
SlotPackage, and polls the cast (start, release, stuck charge, heal-to-full repeat,
magicka debit). An alias owns its form handle, so its update timer is its own.}

; ESP-filled properties

ReferenceAlias Property TargetAlias Auto
{This slot's target alias, filled with the spell's target.}

Package Property SlotPackage Auto
{This slot's UseMagic package; the dispatcher rebinds it from the live ESP every cast.}

; Per-cast state

Spell spellToCast
Int spellCost
Bool useMagicka
Bool dualCasting
Bool healToFull
Bool targetIsMarker         ; an aim marker we placed: Disable+Delete on cleanup
Int castPhase               ; 0=waiting for anim start, 1=cast in flight, 2=done
Int pollsWaitingForStart    ; watchdog: abort if cast never starts
Int pollsInFlight           ; watchdog: force-release if charging too long
Bool forceFired             ; unused: no force-fire fallback is wired

; Heal-to-full run state. StartCastTracking starts a run; CleanupCast frees the slot between two
; casts, so SeverActions_SpellCast.RecastHeal hands the run to the next cast (ContinueHealRun).
Int healRecasts             ; recasts made so far in this run
Int healStalls              ; casts in a row that left the target no better off
Float healLastHP            ; the target's health at the last reading
Float healLastTime          ; real time of that reading, seconds; 0 = no reading yet

Int Property MaxHealRecasts = 12 AutoReadOnly            ; a run is at most 13 casts
Int Property MaxHealStalls = 2 AutoReadOnly              ; one miss can be a heal still in flight

Float Property PollInterval = 0.5 AutoReadOnly
Int Property MaxPollsWaitingForStart = 10 AutoReadOnly   ; 5 s for the package to start the cast
Int Property PollsBeforeForceFire = 2 AutoReadOnly       ; unused (see forceFired)
Int Property MaxPollsInFlight = 30 AutoReadOnly          ; 15 s for charge and release

; Entry point: arms the polling watchdog for a cast SeverActions_SpellCast._DispatchOneCast
; has set up (package bound, spell injected, both aliases filled, EvaluatePackage forced).
; Returns false, after cleanup, when the caster, spell or target is missing.
Bool Function StartCastTracking(Spell akSpell, ObjectReference akTarget, Bool bDualCasting, Bool bUseMagicka, Bool bHealToFull, Bool bMarkerIsTarget)
    Actor caster = GetActorRef()
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCastAlias] StartCastTracking caster=" + caster + " spell=" + akSpell + " target=" + akTarget)
    If !caster || !akSpell || !akTarget
        SeverActionsNative.Native_OutfitSlot_Log("[SpellCastAlias] precondition failed")
        CleanupCast()
        return false
    EndIf

    spellToCast = akSpell
    dualCasting = bDualCasting
    useMagicka = bUseMagicka
    healToFull = bHealToFull
    targetIsMarker = bMarkerIsTarget
    spellCost = 0
    If useMagicka
        spellCost = SeverActionsNativeExt.Native_GetEffectiveMagickaCost(caster, akSpell, dualCasting)
    EndIf

    healRecasts = 0
    healStalls = 0
    healLastHP = 0.0
    healLastTime = 0.0
    Actor healTarget = akTarget as Actor
    If healToFull && healTarget
        healLastHP = healTarget.GetActorValue("Health")
        healLastTime = Utility.GetCurrentRealTime()
    EndIf

    ; Hold SkyrimNet off the actor's AI for the cast: an active SkyrimNet follow package
    ; outranks the injected cast package and the cast never starts. Cleared in CleanupCast.
    SeverActionsNative.Native_SkyrimNet_SetActorBusy(caster, "SeverActions spell cast")

    ; Log the cast setup; OnUpdate logs it again every poll, for a timeline.
    SeverActionsNativeExt.Native_DiagnoseCastSetup(caster, spellToCast)

    castPhase = 0
    pollsWaitingForStart = 0
    pollsInFlight = 0
    forceFired = false
    RegisterForSingleUpdate(PollInterval)
    return true
EndFunction

; Polling state machine

Event OnUpdate()
    Actor caster = GetActorRef()
    If !caster
        CleanupCast()
        return
    EndIf

    Bool stillCasting = SeverActionsNativeExt.Native_IsCasterStillCasting(caster)

    SeverActionsNativeExt.Native_DiagnoseCastSetup(caster, spellToCast)

    If castPhase == 0
        ; Waiting for the cast animation to start
        If stillCasting
            castPhase = 1
            pollsInFlight = 0
            RegisterForSingleUpdate(PollInterval)
        Else
            pollsWaitingForStart += 1
            If pollsWaitingForStart >= MaxPollsWaitingForStart
                Debug.Trace("[SeverActions_SpellCast] Package never fired - abort")
                _GiveUpCast(caster, false)
            Else
                RegisterForSingleUpdate(PollInterval)
            EndIf
        EndIf
    ElseIf castPhase == 1
        ; Cast in flight — wait for release
        If !stillCasting
            castPhase = 2
            OnCastComplete(caster)
        Else
            pollsInFlight += 1
            If pollsInFlight >= MaxPollsInFlight
                Debug.Trace("[SeverActions_SpellCast] Stuck charge detected - force release")
                _GiveUpCast(caster, true)
            Else
                RegisterForSingleUpdate(PollInterval)
            EndIf
        EndIf
    EndIf
EndEvent

; A cast the watchdog gave up on

; Ends a cast that never went out (abStuckCharge: it charged and never loosed; else the package never started it)
; and has the caster say so once: the action call told the LLM they cast it. castPhase 2 first, because the forced
; release can end the package and OnPackageEnd would complete, and debit, the cast.
Function _GiveUpCast(Actor akCaster, Bool abStuckCharge)
    castPhase = 2
    String spellName = ""
    Bool tell = true
    If spellToCast
        spellName = spellToCast.GetName()
        ; A concentration spell flows for as long as it is held: one cut off here was cast.
        If abStuckCharge
            MagicEffect fx = spellToCast.GetNthEffectMagicEffect(spellToCast.GetCostliestEffectIndex())
            tell = !fx || fx.GetCastingType() != 2
        EndIf
    EndIf
    If abStuckCharge
        SeverActionsNativeExt.Native_ForceReleaseCast(akCaster)
    EndIf
    ; CleanupCast lifts the SkyrimNet busy mark, which would keep the caster from answering the narration.
    CleanupCast()
    If tell
        _NarrateCastFailed(akCaster, spellName, abStuckCharge)
    EndIf
EndFunction

; Silent under CastSpell_Execute's own silent gates (dead, held or on an arrest) and for a caster who is unloaded or
; fighting: the fight is what broke the cast, and it is in plain sight.
Function _NarrateCastFailed(Actor akCaster, String asSpellName, Bool abStuckCharge)
    If !akCaster || akCaster.IsDead() || !akCaster.Is3DLoaded() || akCaster.IsInCombat()
        Return
    EndIf
    If SeverActionsNativeExt2.Custody_IsHeld(akCaster) || SeverActionsNativeExt2.Native_ArrestSession_IsGuardOnTask(akCaster)
        Return
    EndIf
    If asSpellName == ""
        asSpellName = "a spell"
    EndIf
    String casterName = akCaster.GetDisplayName()
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCastAlias] cast given up (stuck=" + abStuckCharge + "): " + casterName + \
        " / " + asSpellName)
    If abStuckCharge
        SeverActions_SpellCast.NarrateCast(casterName + " gathers " + asSpellName + \
            " but cannot loose it, and lets the magic go: nothing is cast.", akCaster)
    Else
        SeverActions_SpellCast.NarrateCast(casterName + " tries to cast " + asSpellName + \
            ", but the spell will not come: nothing is cast.", akCaster)
    EndIf
EndFunction

; Cast completion

Function OnCastComplete(Actor caster)
    If useMagicka && spellCost > 0
        caster.DamageActorValue("Magicka", spellCost)
    EndIf

    ; Heal-to-full: recast while the target is hurt, the heal helps them and the caster can pay.
    Bool continueHealing = false
    Actor targetActor = None
    ObjectReference savedTargetRef = None
    If TargetAlias
        savedTargetRef = TargetAlias.GetRef()
        targetActor = TargetAlias.GetActorRef()
    EndIf

    If healToFull && targetActor && SeverActionsNativeExt.Native_IsHealingSpell(spellToCast)
        If targetActor.IsDead()
            _HealRunStopped(caster, targetActor, "dead")
        Else
            Float currentHP = targetActor.GetActorValue("Health")
            ; GetActorValueMax (SKSE) counts Fortify Health; the base value would stop the
            ; loop early on exactly the buffed targets.
            Float maxHP = targetActor.GetActorValueMax("Health")
            ; Within 1 HP of full counts as full.
            If currentHP < maxHP - 1.0
                Float now = Utility.GetCurrentRealTime()
                If healLastTime > 0.0
                    ; Health that fell says nothing about the heal (something is hurting them):
                    ; the count stands, and the recast cap bounds the run.
                    Float gain = currentHP - healLastHP
                    If gain > _NaturalRegen(targetActor, maxHP, now - healLastTime) + 1.0
                        healStalls = 0
                    ElseIf gain >= -1.0
                        healStalls += 1
                    EndIf
                EndIf
                healLastHP = currentHP
                healLastTime = now
                If healStalls >= MaxHealStalls
                    _HealRunStopped(caster, targetActor, "noeffect")
                ElseIf healRecasts >= MaxHealRecasts
                    _HealRunStopped(caster, targetActor, "cap")
                ElseIf !useMagicka || spellCost <= caster.GetActorValue("Magicka")
                    continueHealing = true
                EndIf
            EndIf
        EndIf
    EndIf

    ; CleanupCast clears the per-cast state and frees the slot, which another cast can take during
    ; the wait below: copy what the recast needs first.
    Spell savedSpell = spellToCast
    Bool savedDualCast = dualCasting
    Bool savedUseMagicka = useMagicka
    Actor savedCaster = caster
    Int nextRecasts = healRecasts + 1
    Int savedStalls = healStalls
    Float savedLastHP = healLastHP
    Float savedLastTime = healLastTime

    CleanupCast()

    If continueHealing && savedCaster && savedSpell && savedTargetRef
        ; Let the engine release the previous cast's animation state first.
        Utility.Wait(0.4)
        SeverActions_SpellCast.GetInstance().RecastHeal(savedCaster, savedSpell, savedTargetRef, savedDualCast, savedUseMagicka, \
            nextRecasts, savedStalls, savedLastHP, savedLastTime)
    EndIf
EndFunction

; The run's counters, from the cast before this one. Refused when the slot no longer holds akCaster.
Function ContinueHealRun(Actor akCaster, Int aiRecasts, Int aiStalls, Float afLastHP, Float afLastTime)
    If !akCaster || GetActorRef() != akCaster
        Return
    EndIf
    healRecasts = aiRecasts
    healStalls = aiStalls
    healLastHP = afLastHP
    healLastTime = afLastTime
EndFunction

; The health akTarget regains by itself in afSeconds, at the out-of-combat rate (HealRate is a
; percentage of the maximum per second). A heal has to beat it to count: an undead target a
; healing spell cannot touch still regenerates. Capped at 10 s, more than one cast takes: the
; clock is real time, which also runs while the game is paused and nothing regenerates.
Float Function _NaturalRegen(Actor akTarget, Float afMaxHP, Float afSeconds)
    If afSeconds <= 0.0
        Return 0.0
    EndIf
    If afSeconds > 10.0
        afSeconds = 10.0
    EndIf
    Float rate = akTarget.GetActorValue("HealRate") * akTarget.GetActorValue("HealRateMult") / 10000.0
    If rate <= 0.0
        Return 0.0
    EndIf
    Return afMaxHP * rate * afSeconds
EndFunction

; Logs why a heal-to-full run ended short of full health (asWhy: dead, noeffect, cap) and leaves
; the nearby NPCs a short-lived line saying so: the action call told the LLM they were healed.
Function _HealRunStopped(Actor akCaster, Actor akTarget, String asWhy)
    String casterName = akCaster.GetDisplayName()
    String targetName = akTarget.GetDisplayName()
    SeverActionsNative.Native_OutfitSlot_Log("[SpellCastAlias] heal-to-full stopped (" + asWhy + ") after " + healRecasts + \
        " recasts: " + casterName + " -> " + targetName)
    String line = ""
    If asWhy == "dead"
        line = casterName + " tried to heal " + targetName + ", but " + targetName + " is dead and the spell did nothing."
    ElseIf asWhy == "noeffect"
        If akCaster == akTarget
            line = casterName + "'s healing spell was doing nothing for their own wounds, and they stopped casting it."
        Else
            line = casterName + "'s healing spell was doing nothing for " + targetName + ", and " + casterName + \
                " stopped casting it."
        EndIf
    ElseIf akCaster == akTarget
        line = casterName + " stopped healing their own wounds for now. They are still hurt."
    Else
        line = casterName + " stopped healing " + targetName + " for now. " + targetName + " is still hurt."
    EndIf
    SkyrimNetApi.RegisterShortLivedEvent("healfail_" + akCaster.GetFormID() + "_" + akTarget.GetFormID(), "heal_stopped", \
        line, "", 120000, akCaster, akTarget)
EndFunction

; Cleanup

Function CleanupCast()
    Actor caster = GetActorRef()

    ; Pairs with SetActorBusy in StartCastTracking; a no-op when it was never set.
    If caster
        SeverActionsNative.Native_SkyrimNet_ClearActorBusy(caster)
    EndIf
    ; The dispatcher's override of SlotPackage, taken off everyone: the package is this slot's alone, and a caster
    ; another cast pushed out of the slot is no longer in it.
    If SlotPackage
        ActorUtil.RemoveAllPackageOverride(SlotPackage)
    EndIf

    If caster && SeverActionsNativeExt.Native_IsCasterStillCasting(caster)
        SeverActionsNativeExt.Native_ForceReleaseCast(caster)
    EndIf

    ; Remove the runtime clone Native_CloneSpellForCast added to the actor (else every
    ; cast leaves another copy in their spell list), but ONLY when the dispatcher cast
    ; from a clone: on its fallback spellToCast is the NPC's real spell. The dispatcher
    ; sets SeverSpellCast_WasCloned per cast; unset it here.
    If caster && spellToCast
        If StorageUtil.GetIntValue(caster, "SeverSpellCast_WasCloned", 0) == 1
            caster.RemoveSpell(spellToCast)
        EndIf
        StorageUtil.UnsetIntValue(caster, "SeverSpellCast_WasCloned")
    EndIf

    If targetIsMarker && TargetAlias
        ObjectReference markerRef = TargetAlias.GetRef()
        If markerRef
            markerRef.Disable()
            markerRef.Delete()
        EndIf
    EndIf

    If TargetAlias
        TargetAlias.Clear()
    EndIf

    ; So a CleanupCast before the next StartCastTracking seeds these (its precondition
    ; path) cannot act on the previous cast's spell or marker.
    spellToCast = None
    targetIsMarker = false

    UnregisterForUpdate()

    If caster
        ; Clearing the alias drops its package; the re-eval returns them to their own AI.
        Clear()
        caster.EvaluatePackage()
    Else
        Clear()
    EndIf
EndFunction

Event OnPackageEnd(Package akOldPackage)
    ; The package ended on its own: complete now instead of at the next poll.
    If akOldPackage == SlotPackage && castPhase == 1
        Actor caster = GetActorRef()
        If caster
            castPhase = 2
            OnCastComplete(caster)
        EndIf
    EndIf
EndEvent
