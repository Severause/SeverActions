Scriptname SAPatch_ConvenientHorses extends Quest
{The Convenient Horses patch. Convenient Horses gives a horse (its dialogue, riding with the player, mounted combat)
 only to followers held in its CHFollower quest, whose 15 generic slots it fills from the vanilla DialogueFollower
 quest, where SeverActions seats one companion at most. This seats every companion SeverActions leads in a free slot,
 and takes them out again when SeverActions parks or dismisses them. Convenient Horses is reached by FormID through
 generic Quest / ReferenceAlias calls, so the patch needs no Convenient Horses script to compile or to run.}

; CHFollower (0x026EF2): aliases 0-14 are the generic slots; its alias script adds CHFollowerFaction (0x06FD0C).
; Every 0.3 s Convenient Horses turns a held follower's teammate flag back on and mounts them when the player rides,
; and its Clear sets the flag to "still in CurrentFollowerFaction". SeverActions parks a companion by clearing that
; flag (custody, a trip, a brawl) and sends SeverActions_FollowerParked, so a parked companion is taken out of their
; slot and their flag is cleared again.

Int Property kSlots = 15 AutoReadOnly
Float Property kPollSeconds = 5.0 AutoReadOnly

Actor[] _ours          ; who this patch seated, by slot index
Bool _chWasRunning
Bool _fullLogged       ; the "every slot is taken" line was logged since a slot last freed up
Bool _waitLogged       ; the "follower quest is not running" line was logged since it last ran

Event OnInit()
    _ours = new Actor[15]
    _RegisterEvents()
    RegisterForSingleUpdate(2.0)
    Debug.Trace("[SeverActions] Convenient Horses patch: started")
EndEvent

Function _RegisterEvents()
    RegisterForModEvent("SeverActions_RosterChanged", "OnSARosterChanged")
    RegisterForModEvent("SeverActions_FollowerParked", "OnSAFollowerParked")
EndFunction

Event OnUpdate()
    RegisterForSingleUpdate(kPollSeconds)
    ; Idempotent: covers a load that kept the update but dropped the ModEvent registrations.
    _RegisterEvents()
    _Sweep()
EndEvent

Event OnSARosterChanged(String eventName, String strArg, Float numArg, Form sender)
    {SeverActions' roster: strArg added / removed / purged, sender = the actor.}
    Actor a = sender as Actor
    If !a
        Return
    EndIf
    If strArg == "added"
        _Seat(a)
    Else
        _Release(a, False)
    EndIf
EndEvent

Event OnSAFollowerParked(String eventName, String strArg, Float numArg, Form sender)
    {SeverActions parked a companion it leads (numArg 1: strArg custody, trip or brawl) or gave them back (numArg 0).}
    Actor a = sender as Actor
    If !a
        Return
    EndIf
    If numArg > 0.0
        _Release(a, True)
    Else
        _Seat(a)
    EndIf
EndEvent

Quest Function _ChQuest()
    If Game.GetModByName("Convenient Horses.esp") == 255
        Return None
    EndIf
    Quest q = Game.GetFormFromFile(0x026EF2, "Convenient Horses.esp") as Quest
    If q && q.IsRunning()
        Return q
    EndIf
    Return None
EndFunction

Bool Function _Parked(Actor a)
    Return SeverActionsNativeExt2.Custody_IsHeld(a) || SeverActionsNativeExt2.Native_GetTravelState(a) != "" \
        || SeverActionsNativeExt.Brawl_IsActive(a)
EndFunction

Bool Function _Keeps(Actor a)
    {Still a companion SeverActions leads and has not parked: on its roster, not led by another framework, not in
     Tracking mode, still in CurrentFollowerFaction (Convenient Horses' own test).}
    If !a || a.IsDead() || !SeverActionsNativeExt.Native_GetIsFollower(a)
        Return False
    EndIf
    If SeverActions_ModuleBase.IsFollowHandsOff(a) || _Parked(a)
        Return False
    EndIf
    Faction cff = Game.GetFormFromFile(0x0005C84E, "Skyrim.esm") as Faction
    Return a.GetFactionRank(cff) >= 0
EndFunction

Bool Function _MaySeat(Actor a)
    {_Keeps, plus the teammate flag: a companion SeverActions left behind (a journey that ended away from the player)
     keeps the follower faction without it. Not a test for a seated companion: Convenient Horses clears the flag while
     they ride.}
    If !a.IsPlayerTeammate() || !_Keeps(a)
        Return False
    EndIf
    Return _CanRide(a)
EndFunction

Bool Function _CanRide(Actor a)
    {People, by Convenient Horses' own test (ActorTypeNPC), and the Daedra shaped like them: a follower mod's Dremora
     race can lack that keyword. Atronachs, scamps and the like are Daedra too, but carry ActorTypeCreature.}
    If a.HasKeyword(Game.GetFormFromFile(0x00013794, "Skyrim.esm") as Keyword)
        Return True
    EndIf
    Return a.HasKeyword(Game.GetFormFromFile(0x00013797, "Skyrim.esm") as Keyword) \
        && !a.HasKeyword(Game.GetFormFromFile(0x00013795, "Skyrim.esm") as Keyword) \
        && !a.HasKeyword(Game.GetFormFromFile(0x00035D59, "Skyrim.esm") as Keyword)
EndFunction

Int Function _FreeSlots(Quest chQuest)
    Int free = 0
    Int i = 0
    While i < kSlots
        ReferenceAlias slot = chQuest.GetAlias(i) as ReferenceAlias
        If slot && !slot.GetReference()
            free += 1
        EndIf
        i += 1
    EndWhile
    Return free
EndFunction

Function _Sweep()
    Quest chQuest = _ChQuest()
    If !chQuest
        ; Stopping the quest (its MCM, or Convenient Horses removed) empties every slot.
        If _chWasRunning
            _ours = new Actor[15]
            _chWasRunning = False
        EndIf
        If !_waitLogged && Game.GetModByName("Convenient Horses.esp") != 255
            _waitLogged = True
            Debug.Trace("[SeverActions] Convenient Horses patch: waiting for Convenient Horses' follower quest, which it starts once its intro is done")
        EndIf
        Return
    EndIf
    _chWasRunning = True
    _waitLogged = False
    If !_ours
        _ours = new Actor[15]
    EndIf

    ; Forget a slot Convenient Horses emptied or refilled, and take out a companion who no longer qualifies: a soft
    ; reset, Tracking mode, or a park or dismissal whose event was missed.
    Int i = 0
    While i < kSlots
        Actor a = _ours[i]
        If a
            ReferenceAlias slot = chQuest.GetAlias(i) as ReferenceAlias
            If !slot || slot.GetReference() != a
                _ours[i] = None
            ElseIf !_Keeps(a)
                _Release(a, False)
            EndIf
        EndIf
        i += 1
    EndWhile

    If SeverActionsNativeExt2.Settings_GetInt("frameworkMode") == 1
        Return
    EndIf
    Int free = _FreeSlots(chQuest)
    If free == 0
        Return
    EndIf
    Faction chFaction = Game.GetFormFromFile(0x06FD0C, "Convenient Horses.esp") as Faction
    Actor[] roster = SeverActionsNative.Native_GetAllTrackedFollowers()
    Int r = 0
    While roster && r < roster.Length && free > 0
        Actor a = roster[r]
        ; The cheap test first: anyone already in a Convenient Horses slot carries its faction.
        If a && a.GetFactionRank(chFaction) < 0 && _SeatIn(chQuest, a)
            free -= 1
        EndIf
        r += 1
    EndWhile
EndFunction

Function _Seat(Actor a)
    Quest chQuest = _ChQuest()
    If chQuest
        _SeatIn(chQuest, a)
    EndIf
EndFunction

Bool Function _SeatIn(Quest chQuest, Actor a)
    {True when a was seated.}
    Faction chFaction = Game.GetFormFromFile(0x06FD0C, "Convenient Horses.esp") as Faction
    If !chFaction || a.GetFactionRank(chFaction) >= 0 || !_MaySeat(a)
        Return False
    EndIf
    If !_ours
        _ours = new Actor[15]
    EndIf
    ; Convenient Horses' own 5 s scan fills the first free slot too, and its ForceRefTo would evict whoever is there,
    ; so the slot is read just before it is filled.
    Int i = 0
    While i < kSlots
        ReferenceAlias slot = chQuest.GetAlias(i) as ReferenceAlias
        If slot && !slot.GetReference()
            slot.ForceRefTo(a)
            _ours[i] = a
            _fullLogged = False
            Debug.Trace("[SeverActions] Convenient Horses patch: seated " + a.GetDisplayName() + " in follower slot " + (i + 1))
            Return True
        EndIf
        i += 1
    EndWhile
    If !_fullLogged
        _fullLogged = True
        Debug.Trace("[SeverActions] Convenient Horses patch: every follower slot is taken (Convenient Horses holds 15)")
    EndIf
    Return False
EndFunction

Function _Release(Actor a, Bool abParked)
    {Takes a out of their Convenient Horses slot, whoever seated them. abParked: a park event, which also covers the
     companion Convenient Horses seated itself from the vanilla follower slot (its own scan seats them again within
     5 s while they stay in that slot). Convenient Horses' Clear sets the teammate flag from CurrentFollowerFaction,
     so a companion SeverActions parked or no longer has on its roster loses it again.}
    If !a
        Return
    EndIf
    Int i = -1
    If _ours
        i = _ours.Find(a)
        If i >= 0
            _ours[i] = None
        EndIf
    EndIf
    If i < 0 && !abParked
        Return
    EndIf
    Faction chFaction = Game.GetFormFromFile(0x06FD0C, "Convenient Horses.esp") as Faction
    Quest q = Game.GetFormFromFile(0x026EF2, "Convenient Horses.esp") as Quest
    If !q || !chFaction || a.GetFactionRank(chFaction) < 0
        Return
    EndIf
    ReferenceAlias slot
    If i >= 0
        slot = q.GetAlias(i) as ReferenceAlias
    EndIf
    If !slot || slot.GetReference() != a
        slot = None
        Int s = 0
        While s < kSlots && !slot
            ReferenceAlias candidate = q.GetAlias(s) as ReferenceAlias
            If candidate && candidate.GetReference() == a
                slot = candidate
                i = s
            EndIf
            s += 1
        EndWhile
    EndIf
    If !slot
        Return
    EndIf
    slot.Clear()
    If abParked || !SeverActionsNativeExt.Native_GetIsFollower(a) || _Parked(a)
        a.SetPlayerTeammate(false)
        a.EvaluatePackage()
    EndIf
    Debug.Trace("[SeverActions] Convenient Horses patch: released " + a.GetDisplayName() + " from follower slot " + (i + 1))
EndFunction
