Scriptname SeverActions_WalkLib Hidden
{The walk support library (M-L): WalkToReference over a travel package (0x02B051, Travel to the
 walker's own LinkedRef under keyword 0x02B050, radius 150), with the native ArrivalMonitor polling
 for arrival. The items, economy and combat modules call it statically; SeverActions_Loot keeps a forwarder
 under the old name. The 150-unit arrival distance is Loot's INTERACTION_DISTANCE runtime value (DR18).}

Bool Function WalkToReference(Actor akActor, ObjectReference akTarget, float maxWaitTime = 15.0) Global
    {Walk akActor to akTarget, waiting up to maxWaitTime seconds; true when within 150 units at
     the end. A traveler on the road never detours: true only when akTarget is already in reach.
     The package and keyword are resolved by FormID.}
    return WalkToReferenceAt(akActor, akTarget, maxWaitTime, 100)
EndFunction

Bool Function WalkToReferenceAt(Actor akActor, ObjectReference akTarget, float maxWaitTime, int aiPriority) Global
    {WalkToReference with the walk's package override at aiPriority.}
    Return Approach(akActor, akTarget, maxWaitTime, aiPriority, False)
EndFunction

Bool Function Approach(Actor akActor, ObjectReference akTarget, Float maxWaitTime, Int aiPriority, Bool holdUntilReleased) Global
    Return _ApproachWithin(akActor, akTarget, maxWaitTime, aiPriority, holdUntilReleased, 150.0)
EndFunction

Bool Function WalkForSale(Actor seller, Actor buyer) Global
    ; Give a vendor a short chance to approach. The sale rechecks 3D range
    ; and line of sight separately, including across a staffed counter.
    Return _ApproachWithin(seller, buyer, 5.0, 100, False, 200.0)
EndFunction

Bool Function _ApproachWithin(Actor akActor, ObjectReference akTarget, Float maxWaitTime, Int aiPriority, Bool holdUntilReleased, Float reach) Global
    {A successful held walk must be paired with ReleaseApproach after the conversation.}
    ; Each walker's target is their own LinkedRef, so two walkers never retarget each other as they
    ; would through one shared quest alias. 0x02B051 is the retired travel walk (TravelCore still
    ; strips it when a journey starts), nothing else links 0x02B050, and its radius is the arrival distance.
    Package walkPkg = Game.GetFormFromFile(0x02B051, "SeverActions.esp") as Package
    Keyword walkKW = Game.GetFormFromFile(0x02B050, "SeverActions.esp") as Keyword
    if !akActor || !akTarget
        Debug.Trace("[SeverActions_WalkLib] WalkToReference: no walker or no target")
        return false
    endif
    ; Someone walking beside a traveler can still be handed something; nothing pulls them off the road.
    if SeverActionsNativeExt2.Travel_GetPhaseByActor(akActor) == 1
        If holdUntilReleased
            Return False
        EndIf
        Float roadDist = _FlatDistance(akActor, akTarget)
        if roadDist > reach
            Debug.Trace("[SeverActions_WalkLib] WalkToReference: " + akActor.GetDisplayName() + " is on a journey and " + (roadDist as Int) + " units away; no detour")
        endif
        return roadDist <= reach
    endif

    Bool usingPackage = walkPkg && walkKW
    If holdUntilReleased && (!usingPackage || akActor.GetLinkedRef(walkKW) || SeverActionsNativeExt.Arrival_IsTracked(akActor))
        Return False
    EndIf
    if usingPackage
        SeverActionsNative.LinkedRef_Set(akActor, akTarget, walkKW)
        ActorUtil.AddPackageOverride(akActor, walkPkg, aiPriority)
        akActor.EvaluatePackage()
    else
        akActor.PathToReference(akTarget, 1.0)
    endif

    ; The native ArrivalMonitor does the distance math for all walkers in one ~1 s tick, and
    ; Arrival_IsTracked is a map lookup. It holds one entry per actor, so an actor another
    ; system already tracks (arrest approach/escort) is not taken over: poll the distance instead.
    Bool useArrivalMonitor = !SeverActionsNativeExt.Arrival_IsTracked(akActor)
    if useArrivalMonitor
        SeverActionsNativeExt.Arrival_Register(akActor, akTarget, reach, "sever_loot_walk")
        float elapsed = 0.0
        while SeverActionsNativeExt.Arrival_IsTracked(akActor) && elapsed < maxWaitTime
            Utility.Wait(0.25)
            elapsed += 0.25
        endwhile
        ; Timed out: drop the entry.
        if SeverActionsNativeExt.Arrival_IsTracked(akActor)
            SeverActionsNativeExt.Arrival_Cancel(akActor)
        endif
    else
        float elapsed = 0.0
        while _FlatDistance(akActor, akTarget) > reach && elapsed < maxWaitTime
            Utility.Wait(0.25)
            elapsed += 0.25
        endwhile
    endif

    If holdUntilReleased
        If akActor.GetLinkedRef(walkKW) == akTarget && _FlatDistance(akActor, akTarget) <= reach
            Return True
        EndIf
        ReleaseApproach(akActor, akTarget)
        Return False
    EndIf
    if usingPackage
        ActorUtil.RemovePackageOverride(akActor, walkPkg)
        SeverActionsNative.LinkedRef_Clear(akActor, walkKW)
        akActor.EvaluatePackage()
    endif

    ; The position decides: the monitor drops its entry both on arrival and when it
    ; auto-cancels for a dead actor. Flat, as the monitor measures: the package parks the walker at
    ; its package radius, so a target up a step or on a table would fail a 3D test.
    Float dist = _FlatDistance(akActor, akTarget)
    if dist > reach
        Debug.Trace("[SeverActions_WalkLib] WalkToReference: " + akActor.GetDisplayName() + " ended " + (dist as Int) + " units away (arrival is " + (reach as Int) + ")")
    endif
    return dist <= reach
EndFunction

Function ReleaseApproach(Actor walker, ObjectReference destination) Global
    ; Do not strip a later task's walk if the linked target changed while waiting.
    Package walkPkg = Game.GetFormFromFile(0x02B051, "SeverActions.esp") as Package
    Keyword walkKW = Game.GetFormFromFile(0x02B050, "SeverActions.esp") as Keyword
    If walker && walkPkg && walkKW && walker.GetLinkedRef(walkKW) == destination
        ActorUtil.RemovePackageOverride(walker, walkPkg)
        SeverActionsNative.LinkedRef_Clear(walker, walkKW)
        walker.EvaluatePackage()
    EndIf
EndFunction

Float Function _FlatDistance(ObjectReference a, ObjectReference b) Global
    Float dx = a.GetPositionX() - b.GetPositionX()
    Float dy = a.GetPositionY() - b.GetPositionY()
    return Math.sqrt(dx * dx + dy * dy)
EndFunction
