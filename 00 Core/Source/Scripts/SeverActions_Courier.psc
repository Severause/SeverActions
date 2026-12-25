Scriptname SeverActions_Courier extends Quest
{The couriers bundle's letter courier (plan 5.1 S02): letters queue on this quest form's
 StorageUtil keys (the form Travel used, so a save's queue carries over) and one courier at a
 time, spawned by the native CourierManager, hands over the whole queue. Travel keeps an
 M-I-STUB safe exit for each function moved here (F7). No OnInit setup (DR20): the couriers
 provider's stage 1 calls Maintenance. Answers the shared SeverActions_TravelComplete on the
 "courier" tag only, matching the journey handle to the trip it started (M-E); its tick arms only while there is work, so Init K4 does not watch it.
 Calls SeverActions_TravelCore statically, legal because travelcore is in this bundle's
 requires closure (DR2).}

; Records by FormID (SeverActions.esp; EditorIDs need po3)
Int Property FID_TRAVEL_TARGET_KW = 0x076F5F AutoReadOnly   ; SeverTravelKeyword (Travel.TravelTargetKeyword's fill)
Int Property FID_SANDBOX_PKG      = 0x0BDDFF AutoReadOnly   ; SeverActions_LeisureSandbox (the loiter fallback)

; Constants: SeverActions_Travel's runtime values (DR18)
Int Property SPEED_JOG = 1 AutoReadOnly
Int Property TRAVEL_PACKAGE_PRIORITY = 85 AutoReadOnly
{Priority of the pool-exhaustion fallback override (Travel.TravelPackagePriority's VMAD fill).}
Int Property TRAVEL_OPTIONS_DEFAULT = 4 AutoReadOnly
{4 = kTravelOpt_AbortOnDegraded.}
Float Property TICK_INTERVAL = 3.0 AutoReadOnly
{The queue-poll cadence in seconds (Travel.UpdateInterval).}
String Property JOURNEY_TAG = "courier" AutoReadOnly
{The callbackTag of a courier's journey; this script's OnTravelComplete answers it.}
Float Property CourierMinIntervalDays = 7.0 AutoReadOnly
{Minimum game days between courier dispatches (urgent letters excepted).}

; Built on first use by CourierBlockedWorldspace, then kept in the save.
Form[] CourierWsBlacklist
Bool CourierWsBlacklistBuilt = false

; Only the FIFO head can settle. It stays in the queue until the DLL confirms it.
; Each trip has its own id (_tag) and journey handle because CourierManager reuses the same actor.
Bool _courierDispatching = false
Bool _courierQueueLocked = false
Bool _handingOver = false
Int _loadEpoch = 0
Int _lastTicket = 0
Int _serial = 0
Int _handle = 0
String _tag = ""
Int _missed = 0
Bool _retry = false
Float _retryAfter = 0.0

; Single-courier rule: at most one courier at a time and one per
; CourierMinIntervalDays. Every letter queues; the courier hands over the first
; with ceremony and the rest of the queue with it. Urgent (ransom) letters bypass
; the cooldown, never the one-at-a-time rule.

Event OnInit()
    ; No setup here (DR20): a script re-added to a save that once held it gets no OnInit (F35).
    Debug.Trace("[SeverActions] SeverActions_Courier: bound")
EndEvent

Function Maintenance()
    {Load recovery from the couriers provider's stage 1 (idempotent, DR20): re-registers the
     listeners and re-arms the poll while letters wait or a courier is out (ticks do not survive a load).}
    _loadEpoch += 1
    _courierDispatching = true
    _courierQueueLocked = false
    _handingOver = false
    _retryAfter = 0.0 ; real-time deadlines do not cross loads
    _missed = 0
    _RegisterEvents()
    _LockQueue()
    _LevelQueue()
    Actor old = StorageUtil.GetFormValue(self, "SeverTravel_ActiveCourier") as Actor
    If old && _tag == ""
        ; Pre-ticket saves removed the lead letter from the FIFO at spawn.
        String body = StorageUtil.GetStringValue(old, "SA_CourierBody")
        If body != ""
            Actor writer = StorageUtil.GetFormValue(old, "SA_CourierSender") as Actor
            Int fid = 0
            If writer
                fid = writer.GetFormID()
            EndIf
            _Prepend("SeverTravel_CourierQ_SenderFid", fid as String)
            _Prepend("SeverTravel_CourierQ_Subject", StorageUtil.GetStringValue(old, "SA_CourierSubject"))
            _Prepend("SeverTravel_CourierQ_Body", body)
            _Prepend("SeverTravel_CourierQ_Reason", StorageUtil.GetStringValue(old, "SA_CourierReason"))
            _Prepend("SeverTravel_CourierQ_SenderName", StorageUtil.GetStringValue(old, "SA_CourierSenderName"))
            _Prepend("SeverTravel_CourierQ_Ticket", _NewTicket())
            StorageUtil.UnsetStringValue(old, "SA_CourierBody")
        EndIf
        _tag = JOURNEY_TAG
    EndIf
    _UnlockQueue()
    _courierDispatching = false
    If StorageUtil.StringListCount(self, "SeverTravel_CourierQ_Body") > 0 || _tag != ""
        ChronoArm(TICK_INTERVAL)
    EndIf
EndFunction

Function _RegisterEvents()
    {Idempotent: a retainer's letter, the orchestrator's completion (canonical callback), the tick.}
    RegisterForModEvent("SeverActions_VentureLetter", "OnVentureLetter")
    RegisterForModEvent("SeverActions_TravelComplete", "OnTravelComplete")
    RegisterForModEvent("SeverActions_Tick_Courier", "OnChronoTick_Courier")
EndFunction

Keyword Function _TravelKW()
    Return Game.GetFormFromFile(FID_TRAVEL_TARGET_KW, "SeverActions.esp") as Keyword
EndFunction

Function DebugMsg(String msg)
    Debug.Trace("[SeverActions_Courier] " + msg)
EndFunction

; The tick

Function ChronoArm(Float afSeconds)
    {Arm this script's one-shot tick (event and callback names unique per script); a re-arm
     replaces the pending tick.}
    RegisterForModEvent("SeverActions_Tick_Courier", "OnChronoTick_Courier")
    SeverActionsNativeExt2.Chrono_Request("SeverActions_Tick_Courier", afSeconds)
EndFunction

Event OnChronoTick_Courier(String eventName, String strArg, Float numArg, Form sender)
    ; Poll while anything waits; otherwise end the loop with a Cancel (a fired tick is
    ; acknowledged only by a re-Request or a Cancel).
    If ProcessCourierQueue()
        ChronoArm(TICK_INTERVAL)
    Else
        SeverActionsNativeExt2.Chrono_Cancel("SeverActions_Tick_Courier")
    EndIf
EndEvent

; The orchestrator's completion (canonical callback, M-E)

Event OnTravelComplete(string eventName, string strArg, float numArg, Form sender)
    Int pipePos = StringUtil.Find(strArg, "|")
    If pipePos < 0 || _tag == "" || _handingOver
        Return
    EndIf
    String tag = StringUtil.Substring(strArg, 0, pipePos)
    String status = StringUtil.Substring(strArg, pipePos + 1, 0)
    Actor c = sender as Actor
    If tag != JOURNEY_TAG || status == "waiting" || !c
        Return
    EndIf
    ; A late event of an earlier trip carries its handle. Saves from before the handle was kept have 0.
    If c != StorageUtil.GetFormValue(self, "SeverTravel_ActiveCourier") || (_handle > 0 && numArg as Int != _handle) || _handingOver
        Return
    EndIf
    _handingOver = true
    If status == "arrived"
        DeliverCourierLetter(c)
    Else
        _RetryDelivery(c, status)
    EndIf
EndEvent

Function _RetryDelivery(Actor c, String why)
    ; No pop, no seven-day penalty. Cancel only the journey we own.
    _handingOver = true
    Int oldHandle = _handle
    _tag = ""
    _handle = 0
    If oldHandle > 0 && SeverActionsNativeExt.Travel_IsActive(oldHandle)
        SeverActionsNativeExt.Travel_Cancel(oldHandle)
    EndIf
    If c && !c.IsDeleted()
        _ClearCourierHolds(c)
        SeverActionsNativeExt.Courier_Release(c)
    EndIf
    StorageUtil.UnsetFormValue(self, "SeverTravel_ActiveCourier")
    _retry = StorageUtil.StringListCount(self, "SeverTravel_CourierQ_Body") > 0
    If _retry
        _retryAfter = Utility.GetCurrentRealTime() + 30.0
    Else
        _retryAfter = 0.0
    EndIf
    _handingOver = false
    DebugMsg("Delivery interrupted (" + why + "), remaining mail retained")
    ChronoArm(TICK_INTERVAL)
EndFunction

; The courier

Function _ClearCourierHolds(Actor akCourier)
    {What a delivery leaves on the courier: the loiter sandbox, a pool-full jog override and
     SkyrimNet's talk package.}
    Package loiter = Game.GetFormFromFile(0x165673, "SeverActions.esp") as Package
    If loiter
        SeverActions_ModuleBase.RemoveSandboxOverride(akCourier, loiter)
    EndIf
    Package sandbox = Game.GetFormFromFile(FID_SANDBOX_PKG, "SeverActions.esp") as Package
    If sandbox
        SeverActions_ModuleBase.RemoveSandboxOverride(akCourier, sandbox)
    EndIf
    SeverActions_TravelCore.StripTravelOverrides(akCourier)
    SkyrimNetApi.UnregisterPackage(akCourier, "TalkToPlayer")
EndFunction

Event OnVentureLetter(string eventName, string strArg, float numArg, Form sender)
    {A retainer (sender) has a letter from this week's settlement: take it from the native
     store and queue it for a courier.}
    Actor retainer = sender as Actor
    Debug.Trace("[SeverActions_Courier] OnVentureLetter fired, sender=" + retainer)
    If retainer == None
        Return
    EndIf
    String subj   = SeverActionsNativeExt2.Venture_LetterSubject(retainer)
    String body   = SeverActionsNativeExt2.Venture_LetterBody(retainer)
    String reason = SeverActionsNativeExt2.Venture_LetterReason(retainer)
    If body != "" && DispatchCourier(retainer, subj, body, reason) > 0
        SeverActionsNativeExt2.Venture_ClearLetter(retainer)
    EndIf
EndEvent

Int Function DispatchCourier(Actor akSender, String asSubject, String asBody, String asReason)
    {Queue a letter for courier delivery; TryDispatchQueuedCourier decides when a courier
     goes. Returns 1 when queued, 0 on bad args.}
    _RegisterEvents()
    Actor player = Game.GetPlayer()
    If player == None || asBody == ""
        Return 0
    EndIf
    QueueCourierLetter(akSender, asSubject, asBody, asReason)
    ChronoArm(TICK_INTERVAL)  ; keep the queue poll alive
    TryDispatchQueuedCourier()
    Return 1
EndFunction

Bool Function ActiveCourierLive()
    If _handingOver
        Return true
    EndIf
    If _tag == ""
        Return false
    EndIf
    Actor c = StorageUtil.GetFormValue(self, "SeverTravel_ActiveCourier") as Actor
    If !c || c.IsDead() || c.IsDeleted() || c.IsDisabled() || (!c.Is3DLoaded() && \
        Utility.GetCurrentGameTime() - StorageUtil.GetFloatValue(self, "SeverTravel_ActiveCourierGT", 0.0) > 0.25)
        If !_handingOver
            _RetryDelivery(c, "courier unavailable")
        EndIf
        Return _handingOver
    EndIf
    Return true
EndFunction

Bool Function QueueHasUrgent()
    Int i = 0
    Int n = StorageUtil.StringListCount(self, "SeverTravel_CourierQ_Reason")
    While i < n
        If StorageUtil.StringListGet(self, "SeverTravel_CourierQ_Reason", i) == "ransom"
            Return true
        EndIf
        i += 1
    EndWhile
    Return false
EndFunction

Bool Function TryDispatchQueuedCourier()
    {The gate for every courier spawn. Only one dispatch or handoff at a time.}
    If _courierDispatching || _handingOver
        Return false
    EndIf
    _courierDispatching = true
    Bool sent = _DispatchFirstLetter()
    _courierDispatching = false
    Return sent
EndFunction

Bool Function _DispatchFirstLetter()
    {TryDispatchQueuedCourier's body; only it calls this.}
    If ActiveCourierLive() || Utility.GetCurrentRealTime() < _retryAfter
        Return false
    EndIf
    If StorageUtil.StringListCount(self, "SeverTravel_CourierQ_Body") == 0
        Return false
    EndIf
    Actor player = Game.GetPlayer()
    If player == None || player.IsInInterior() || CourierBlockedWorldspace(player)
        Return false
    EndIf
    Float nowGT = Utility.GetCurrentGameTime()
    If !_retry && nowGT - StorageUtil.GetFloatValue(self, "SeverTravel_LastCourierGT", -100.0) < CourierMinIntervalDays && !QueueHasUrgent()
        Return false
    EndIf
    If !_DropMootHeads()
        _retry = false
        Return false
    EndIf

    ; Spawn well out so the courier travels in rather than appearing beside the player.
    Float spawnDist = 3000.0
    Actor courier = SeverActionsNativeExt.Courier_Spawn(player, spawnDist)
    If courier == None
        DebugMsg("TryDispatchQueuedCourier: spawn failed - letters stay queued")
        Return false
    EndIf
    ; The courier is one reused actor (CourierManager), so the last delivery's holds are
    ; still on him: the loiter sandbox (100) would outrank a pool-full jog override (85)
    ; and hold him after the journey.
    _ClearCourierHolds(courier)
    StorageUtil.SetFormValue(self, "SeverTravel_ActiveCourier", courier)
    StorageUtil.SetFloatValue(self, "SeverTravel_ActiveCourierGT", nowGT)
    _serial += 1
    _tag = JOURNEY_TAG + ":" + _serial
    _missed = 0
    _handle = SeverActionsNativeExt.Travel_Begin(courier, player, _TravelKW(), 400.0, JOURNEY_TAG, TRAVEL_OPTIONS_DEFAULT, 300, SPEED_JOG)
    If _handle <= 0
        _RetryDelivery(courier, "journey rejected")
        Return false
    EndIf
    Package travelPkg = SeverActionsNativeExt.Travel_GetSpeedPackage(SPEED_JOG)
    If travelPkg && !SeverActionsNativeExt2.Travel_HasAlias(_handle) && !_handingOver && _tag != ""
        ActorUtil.AddPackageOverride(courier, travelPkg, TRAVEL_PACKAGE_PRIORITY, 1)
        courier.EvaluatePackage()
    EndIf
    DebugMsg("Courier dispatched " + _tag + ", handle " + _handle)
    Return true
EndFunction

Bool Function _IsMoot(Actor akSender, String asReason)
    {A letter not worth handing over: a raise letter Letter_DropIfMoot drops, or whose sender is gone.}
    If asReason != "raise"
        Return false
    EndIf
    Return akSender == None || SeverActionsNativeExt2.Letter_DropIfMoot(akSender, asReason)
EndFunction

String Function _NewTicket()
    _lastTicket += 1
    If _lastTicket <= 0
        _lastTicket = 1
    EndIf
    Return _lastTicket as String
EndFunction

Function _Prepend(String keyName, String value)
    If StorageUtil.StringListCount(self, keyName) == 0
        StorageUtil.StringListAdd(self, keyName, value)
    Else
        StorageUtil.StringListInsert(self, keyName, 0, value)
    EndIf
EndFunction

Function _LevelQueue()
    ; Upgrade the old five-list FIFO in place. Preserve already assigned tickets.
    Int waiting = StorageUtil.StringListCount(self, "SeverTravel_CourierQ_Body")
    _LevelQueueList("SeverTravel_CourierQ_SenderFid", waiting, "0")
    _LevelQueueList("SeverTravel_CourierQ_Subject", waiting, "")
    _LevelQueueList("SeverTravel_CourierQ_Reason", waiting, "meet")
    _LevelQueueList("SeverTravel_CourierQ_SenderName", waiting, "")
    Int have = StorageUtil.StringListCount(self, "SeverTravel_CourierQ_Ticket")
    While have < waiting
        StorageUtil.StringListAdd(self, "SeverTravel_CourierQ_Ticket", _NewTicket())
        have += 1
    EndWhile
    _LevelQueueList("SeverTravel_CourierQ_Ticket", waiting, "")
EndFunction

Bool Function _PopHead(String ticket)
    _LockQueue()
    If ticket == "" || StorageUtil.StringListGet(self, "SeverTravel_CourierQ_Ticket", 0) != ticket
        _UnlockQueue()
        Return false
    EndIf
    StorageUtil.StringListRemoveAt(self, "SeverTravel_CourierQ_SenderFid", 0)
    StorageUtil.StringListRemoveAt(self, "SeverTravel_CourierQ_Subject", 0)
    StorageUtil.StringListRemoveAt(self, "SeverTravel_CourierQ_Body", 0)
    StorageUtil.StringListRemoveAt(self, "SeverTravel_CourierQ_Reason", 0)
    StorageUtil.StringListRemoveAt(self, "SeverTravel_CourierQ_SenderName", 0)
    StorageUtil.StringListRemoveAt(self, "SeverTravel_CourierQ_Ticket", 0)
    _UnlockQueue()
    Return true
EndFunction

Bool Function _DropMootHeads()
    While StorageUtil.StringListCount(self, "SeverTravel_CourierQ_Body") > 0
        _LockQueue()
        String ticket = StorageUtil.StringListGet(self, "SeverTravel_CourierQ_Ticket", 0)
        String reason = StorageUtil.StringListGet(self, "SeverTravel_CourierQ_Reason", 0)
        Int fid = StorageUtil.StringListGet(self, "SeverTravel_CourierQ_SenderFid", 0) as Int
        _UnlockQueue()
        If !_IsMoot(Game.GetFormEx(fid) as Actor, reason)
            Return true
        EndIf
        If !_PopHead(ticket)
            Return false
        EndIf
    EndWhile
    Return false
EndFunction

Bool Function _StashNextLetter(Actor akCourier)
    ; M-I-STUB 4.9.5 (courier delivery): the queue now settles from its head; an old handoff loop stops here
    Return false
EndFunction

Int Function _DropMootLetters()
    ; M-I-STUB 4.9.5 (courier delivery): replaced by _DropMootHeads; 0 makes an old dispatch give up
    Return 0
EndFunction

Bool Function CourierBlockedWorldspace(Actor akPlayer)
    {True in an exterior worldspace a courier could never reach: underground zones, other
     planes and roadless hidden areas (listed below; IsInInterior covers real interiors).
     By FormID, never EditorID (needs po3); an absent DLC's entries are None.}
    WorldSpace ws = akPlayer.GetWorldSpace()
    If !ws
        Return false
    EndIf
    If !CourierWsBlacklistBuilt
        Form[] bl = new Form[11]
        bl[0]  = Game.GetFormFromFile(0x01EE62, "Skyrim.esm")      ; Blackreach
        bl[1]  = Game.GetFormFromFile(0x02EE41, "Skyrim.esm")      ; Sovngarde
        bl[2]  = Game.GetFormFromFile(0x0278DD, "Skyrim.esm")      ; SkuldafnWorld
        bl[3]  = Game.GetFormFromFile(0x001408, "Dawnguard.esm")   ; DLC01SoulCairn
        bl[4]  = Game.GetFormFromFile(0x000BB5, "Dawnguard.esm")   ; DLC01FalmerValley (Forgotten Vale)
        bl[5]  = Game.GetFormFromFile(0x004BEA, "Dawnguard.esm")   ; DLC1DarkfallPassageWorld
        bl[6]  = Game.GetFormFromFile(0x002F64, "Dawnguard.esm")   ; DLC1ForebearsHoldout
        bl[7]  = Game.GetFormFromFile(0x0048C7, "Dawnguard.esm")   ; DLC1AncestorsGladeWorld
        bl[8]  = Game.GetFormFromFile(0x00528D, "Dawnguard.esm")   ; DLC01Boneyard
        bl[9]  = Game.GetFormFromFile(0x007202, "Dawnguard.esm")   ; DLC1VampireCastleCourtyard
        bl[10] = Game.GetFormFromFile(0x01C0B2, "Dragonborn.esm")  ; DLC2ApocryphaWorld
        CourierWsBlacklist = bl
        CourierWsBlacklistBuilt = true
    EndIf
    Return CourierWsBlacklist.Find(ws as Form) >= 0
EndFunction

Function QueueCourierLetter(Actor akSender, String asSubject, String asBody, String asReason)
    {Append to the FIFO of letters waiting for the player to step outside: parallel StorageUtil
     string lists on self. The sender rides as a FormID string (a None in a FormList would
     desync the lists) and its name is snapshotted now, since the sender can be gone by
     delivery and the letter view needs its from-line. Subject and body are stored packed
     (Letter_PackText): a saved StorageUtil string is cut at its first line break on load, and
     the rest of a letter would come back as the next letter in the queue.
     Letter_HandOff unpacks them.}
    ; The calls on the sender and the DLL come before the lock, which is held only across
    ; the list calls.
    Int senderFid = 0
    String qSenderNm = ""
    If akSender
        senderFid = akSender.GetFormID()
        qSenderNm = akSender.GetDisplayName()
    EndIf
    String qSubject = SeverActionsNativeExt2.Letter_PackText(asSubject, true)
    String qBody = SeverActionsNativeExt2.Letter_PackText(asBody)
    If qBody == ""
        ; Unbound on an older DLL: keep the letter as it came.
        qSubject = asSubject
        qBody = asBody
    EndIf
    _LockQueue()
    _LevelQueue()
    StorageUtil.StringListAdd(self, "SeverTravel_CourierQ_Ticket", _NewTicket())
    StorageUtil.StringListAdd(self, "SeverTravel_CourierQ_SenderFid", senderFid as String)
    StorageUtil.StringListAdd(self, "SeverTravel_CourierQ_Subject", qSubject)
    StorageUtil.StringListAdd(self, "SeverTravel_CourierQ_Body", qBody)
    StorageUtil.StringListAdd(self, "SeverTravel_CourierQ_Reason", asReason)
    StorageUtil.StringListAdd(self, "SeverTravel_CourierQ_SenderName", qSenderNm)
    _UnlockQueue()
EndFunction

Function _LockQueue()
    {Waits for the call that is changing the queue lists, then takes its place. A call on
     StorageUtil lets another thread into this script; the wait and the claim have no call
     between them.}
    While _courierQueueLocked
        Utility.Wait(0.1)
    EndWhile
    _courierQueueLocked = true
EndFunction

Function _UnlockQueue()
    _courierQueueLocked = false
EndFunction

Function _LevelQueueList(String asKey, Int aiCount, String asFill)
    {Brings one queue list to aiCount entries: asFill appended, or the newest dropped. The caller
     holds the queue lock.}
    Int have = StorageUtil.StringListCount(self, asKey)
    While have < aiCount
        StorageUtil.StringListAdd(self, asKey, asFill)
        have += 1
    EndWhile
    While have > aiCount
        have -= 1
        StorageUtil.StringListRemoveAt(self, asKey, have)
    EndWhile
EndFunction

Bool Function ProcessCourierQueue()
    ; Give the queued completion event two polls to arrive. A rejected or lost
    ; journey must never block the queue forever, even on a save made mid-handoff.
    If !_courierDispatching && !_handingOver && _tag != ""
        String seen = _tag
        Bool orphan = false
        If _handle > 0
            orphan = !SeverActionsNativeExt.Travel_IsActive(_handle)
        Else
            ; Old saves did not record a handle. Follow the actual trip instead.
            Actor legacy = StorageUtil.GetFormValue(self, "SeverTravel_ActiveCourier") as Actor
            orphan = !legacy || !SeverActionsNativeExt2.Travel_IsTravelingByActor(legacy)
        EndIf
        If orphan
            _missed += 1
            Actor old = StorageUtil.GetFormValue(self, "SeverTravel_ActiveCourier") as Actor
            If _missed >= 2 && !_handingOver && seen == _tag
                _RetryDelivery(old, "missing completion")
            EndIf
        Else
            _missed = 0
        EndIf
    EndIf
    TryDispatchQueuedCourier()
    Return _handingOver || _tag != "" || StorageUtil.StringListCount(self, "SeverTravel_CourierQ_Body") > 0
EndFunction

Bool Function _InReach(Actor c, Actor player)
    Return c && player && !c.IsDead() && !c.IsDisabled() && c.Is3DLoaded() && c.GetDistance(player) <= 500.0
EndFunction

Function DeliverCourierLetter(Actor akCourier)
    String trip = _tag
    Int epoch = _loadEpoch
    Actor player = Game.GetPlayer()
    If trip == "" || !_handingOver
        Return
    EndIf
    If !_InReach(akCourier, player)
        _RetryDelivery(akCourier, "out of reach")
        Return
    EndIf
    SeverActions_TravelCore.StripTravelOverrides(akCourier)
    SkyrimNetApi.RegisterPackage(akCourier, "TalkToPlayer", 100, 0, false)
    akCourier.EvaluatePackage()
    ; A raise request may have been resolved on the way. Leave quietly if all are obsolete.
    If !_DropMootHeads()
        _RetryDelivery(akCourier, "no pending letters")
        Return
    EndIf
    ; Play the existing gesture before the atomic grant. No success story yet.
    SeverActions_ModuleBase.CallBool("items", "courierGiveIdle", akCourier, player, "")
    If epoch != _loadEpoch || trip != _tag || !_handingOver
        Return
    EndIf
    Int delivered = 0
    String firstSender = ""
    Bool retry = false
    ; Bound a bundle to the current queue. Mail arriving during the handoff waits.
    Int left = StorageUtil.StringListCount(self, "SeverTravel_CourierQ_Body")
    While left > 0 && !retry
        _LockQueue()
        String ticket = StorageUtil.StringListGet(self, "SeverTravel_CourierQ_Ticket", 0)
        Int fid = StorageUtil.StringListGet(self, "SeverTravel_CourierQ_SenderFid", 0) as Int
        String subj = StorageUtil.StringListGet(self, "SeverTravel_CourierQ_Subject", 0)
        String body = StorageUtil.StringListGet(self, "SeverTravel_CourierQ_Body", 0)
        String reason = StorageUtil.StringListGet(self, "SeverTravel_CourierQ_Reason", 0)
        String senderName = StorageUtil.StringListGet(self, "SeverTravel_CourierQ_SenderName", 0)
        _UnlockQueue()
        Actor writer = Game.GetFormEx(fid) as Actor
        Bool moot = _IsMoot(writer, reason)
        Int result = 0
        If !moot && _InReach(akCourier, player)
            If epoch != _loadEpoch || trip != _tag || !_handingOver
                Return
            EndIf
            result = SeverActionsNativeExt2.Letter_HandOff(ticket as Int, writer, akCourier, subj, body, reason, senderName)
        EndIf
        If epoch != _loadEpoch || trip != _tag || !_handingOver
            Return
        EndIf
        If moot || result == 1 || result == 2 || result == 3
            If result == 1
                delivered += 1
                If delivered == 1
                    firstSender = _SenderLabel(writer, senderName, reason)
                EndIf
            EndIf
            retry = !_PopHead(ticket)
        Else
            retry = true
        EndIf
        left -= 1
    EndWhile
    If epoch != _loadEpoch || trip != _tag || !_handingOver
        Return
    EndIf
    If delivered > 0
        Float dispatched = StorageUtil.GetFloatValue(self, "SeverTravel_ActiveCourierGT", Utility.GetCurrentGameTime())
        StorageUtil.SetFloatValue(self, "SeverTravel_LastCourierGT", dispatched)
        String letterWord = "a sealed letter"
        If delivered > 1
            letterWord = "a small bundle of letters, the topmost"
            Debug.Notification(SeverActionsNativeExt2.Native_L10nFmt("travel.courierHandsYouLetters", ("" + delivered)))
        Else
            Debug.Notification(SeverActionsNativeExt2.Native_L10n("travel.courierHandsYouLetter"))
        EndIf
        String narration = "*A courier catches up to " + player.GetDisplayName() + " and hands over " + letterWord
        If firstSender != ""
            narration += " from " + firstSender
        EndIf
        SkyrimNetApi.DirectNarration(narration + ".*", akCourier, player)
    EndIf
    If epoch != _loadEpoch || trip != _tag || !_handingOver
        Return
    EndIf
    If retry
        _RetryDelivery(akCourier, "handoff unconfirmed")
        Return
    EndIf
    _retry = false
    ; Loiter around the player: CourierLoiter sandboxes around the _TravelKW() linked ref,
    ; so pointing it at the player keeps the courier near them. Link and add the sandbox
    ; BEFORE dropping the talk package so there is no default-AI gap.
    If player != None
        SeverActionsNative.LinkedRef_Set(akCourier, player, _TravelKW())
    EndIf
    Package courierLoiterPkg = Game.GetFormFromFile(0x165673, "SeverActions.esp") as Package
    Package fallbackSandbox = Game.GetFormFromFile(FID_SANDBOX_PKG, "SeverActions.esp") as Package
    If courierLoiterPkg != None
        SeverActions_ModuleBase.AddSandboxOverride(akCourier, courierLoiterPkg, 100, 1)
    ElseIf fallbackSandbox != None
        SeverActions_ModuleBase.AddSandboxOverride(akCourier, fallbackSandbox, TRAVEL_PACKAGE_PRIORITY, 1)
    EndIf
    If player != None
        SkyrimNetApi.UnregisterPackage(akCourier, "TalkToPlayer")
    EndIf
    akCourier.EvaluatePackage()

    ; CourierManager's linger: despawn once 2 game hours have passed and the player has left
    ; the cell, or at 8 hours regardless.
    SeverActionsNativeExt.Courier_Release(akCourier)

    StorageUtil.UnsetFormValue(self, "SeverTravel_ActiveCourier")
    _tag = ""
    _handle = 0
    _handingOver = false
EndFunction

String Function _SenderLabel(Actor writer, String snapshot, String reason)
    If writer
        snapshot = writer.GetDisplayName()
    EndIf
    If reason == "ransom"
        If writer
            String holdName = SeverActionsNativeExt.Hold_GetHoldName(writer)
            If holdName != ""
                Return "the court of " + holdName + ", concerning " + snapshot
            EndIf
        EndIf
        If snapshot != ""
            Return snapshot + "'s people"
        EndIf
    EndIf
    Return snapshot
EndFunction
