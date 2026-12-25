Scriptname SeverActions_CompanionMind extends Quest
{The companions' relationship assessments (companions module), about the player and about
 each other: cooldowns, LLM dispatch through the kernel relay, reply parse, clamped deltas,
 blurbs and dedup watermarks; quest awareness is native (QuestAwarenessStore). FollowerManager
 keeps an M-I-STUB safe exit per moved function (F7). Maintenance runs from the companions
 provider's stage 1 (DR20). Kernel natives only (no FollowerManager type); settings are
 Authority rows; own 30 s chain SeverActions_Tick_CompanionMind (watchdog: SeverActions_Mod_Companions).}

Float Property SECONDS_PER_GAME_HOUR = 3631.0 AutoReadOnly
Float Property AssessmentMinRealGapSeconds = 90.0 AutoReadOnly
{Real-time floor between two assessment dispatches of either kind (scaled up past 10 followers).}
String Property KEY_LAST_ASSESS_GT = "SeverFollower_LastAssessGT" AutoReadOnly
String Property KEY_NEXT_ASSESS_GT = "SeverFollower_NextAssessGT" AutoReadOnly
; An older build's clocks, read once by AssessTimesNative.
String Property KEY_BOND_RESET_GT = "SeverActions_BondResetGT" AutoReadOnly
; The slots of SeverActionsNativeExt2.Assess_GetTime.
Int Property ASSESS_LAST = 0 AutoReadOnly
Int Property ASSESS_NEXT = 1 AutoReadOnly
Int Property ASSESS_RESET = 2 AutoReadOnly
Int Property ASSESS_INTER_LAST = 3 AutoReadOnly
Int Property ASSESS_INTER_NEXT = 4 AutoReadOnly
String Property KEY_LAST_INTER_ASSESS_GT = "SeverFollower_LastInterAssessGT" AutoReadOnly
String Property KEY_NEXT_INTER_ASSESS_GT = "SeverFollower_NextInterAssessGT" AutoReadOnly

; Pending actors are held as references, not FormIDs (ESL FormID sign issues with Game.GetForm).
Actor PendingAssessmentActor = None
; Per-dispatch reply channel: a request abandoned by its lane's expiry or pre-empted by the
; manual button answers on a retired channel name and is dropped, never applied to the
; follower pending by then. The inter-follower dispatch carries the same guard.
Int AssessSeq = 0
String AssessEventNameCur = ""
Int InterAssessSeq = 0
String InterAssessEventNameCur = ""
Actor PendingInterAssessActor = None
Actor[] PendingInterMembers
Actor[] _noMembers   ; never assigned: clearing to None casts None to the array type
; Last fire of either assessment kind (pacing floor). GetCurrentRealTime restarts per
; process, so a stamp from an earlier session reads as a negative delta = gap satisfied.
Float LastAssessClassFireRT = 0.0
Bool _mindTickInFlight = false
Float _mindTickStartedRT = 0.0

Function Maintenance()
    {Load recovery (companions provider stage 1, every load and new game): registers the
     Companions page's "How they see you" listener (sender = the follower) and arms the
     tick. Re-registering is idempotent.}
    _mindTickInFlight = false
    _mindTickStartedRT = 0.0
    _MigrateAssessTimes()
    ; Dispatch callbacks belong to one session. Retire channels restored from a save.
    If InterAssessEventNameCur != ""
        UnregisterForModEvent(InterAssessEventNameCur)
    EndIf
    If AssessEventNameCur != ""
        UnregisterForModEvent(AssessEventNameCur)
    EndIf
    InterAssessEventNameCur = ""
    AssessEventNameCur = ""
    PendingInterMembers = _noMembers
    PendingInterAssessActor = None
    PendingAssessmentActor = None
    ; In-flight state lives in the native lanes (cleared on revert, TTL-expired).
    RegisterForModEvent("SeverActions_AssessRelNow", "OnAssessRelNow")
    ChronoArm(30.0)
EndFunction

Function _MigrateAssessTimes()
    {One-shot: the StorageUtil timestamps into the follower rows (rule 15). A copy never moves a clock back, and
     with StorageUtil gone every read is 0 and nothing is copied.}
    String name = "AssessTimesNative"
    If !SeverActionsNativeExt2.Migration_TryClaim(name, 1)
        Return
    EndIf
    Actor[] followers = SeverActionsNativeExt.Native_GetActiveFollowerRoster()
    Int i = 0
    While i < followers.Length
        Actor a = followers[i]
        If a
            _CopyAssessTime(a, ASSESS_LAST, KEY_LAST_ASSESS_GT)
            _CopyAssessTime(a, ASSESS_NEXT, KEY_NEXT_ASSESS_GT)
            _CopyAssessTime(a, ASSESS_RESET, KEY_BOND_RESET_GT)
            _CopyAssessTime(a, ASSESS_INTER_LAST, KEY_LAST_INTER_ASSESS_GT)
            _CopyAssessTime(a, ASSESS_INTER_NEXT, KEY_NEXT_INTER_ASSESS_GT)
        EndIf
        i += 1
    EndWhile
    SeverActionsNativeExt2.Migration_MarkDone(name, 1)
EndFunction

Function _CopyAssessTime(Actor akActor, Int aiSlot, String asKey)
    Float t = StorageUtil.GetFloatValue(akActor, asKey, 0.0)
    If t > SeverActionsNativeExt2.Assess_GetTime(akActor, aiSlot)
        SeverActionsNativeExt2.Assess_SetTime(akActor, aiSlot, t)
    EndIf
EndFunction

Function ChronoArm(Float afSeconds)
    {Arms this script's one-shot chronometer tick (event and callback names unique per script).}
    RegisterForModEvent("SeverActions_Tick_CompanionMind", "OnChronoTick_CompanionMind")
    SeverActionsNativeExt2.Chrono_Request("SeverActions_Tick_CompanionMind", afSeconds)
EndFunction

Event OnChronoTick_CompanionMind(String eventName, String strArg, Float numArg, Form sender)
    {The 30 s assessment pass. Re-armed first (the re-arm is the acknowledgement the
     watchdog counts); a pass still running blocks it unless stuck past 120 s or stamped by
     an earlier process.}
    ChronoArm(30.0)
    If _mindTickInFlight
        Float inFlightFor = Utility.GetCurrentRealTime() - _mindTickStartedRT
        If inFlightFor >= 0.0 && inFlightFor < 120.0
            Return
        EndIf
        Debug.Trace("[SeverActions_CompanionMind] tick guard STUCK (" + inFlightFor + " s) - clearing")
    EndIf
    _mindTickInFlight = true
    _mindTickStartedRT = Utility.GetCurrentRealTime()
    Actor[] tickFollowers = SeverActionsNativeExt.Native_GetActiveFollowerRoster()
    If tickFollowers && tickFollowers.Length > 0
        ; The two automatic kinds never overlap (no LLM flooding): each waits out the other's
        ; lane, so a player claim taken this pass skips the inter-follower check.
        If SeverActionsNativeExt2.Settings_GetBool("trackRelationships") && !SeverActionsNativeExt2.LLMLane_IsHeld("companions.interAssess")
            CheckRelationshipAssessments(tickFollowers)
        EndIf
        If SeverActionsNativeExt2.Settings_GetBool("interFollowerAssessment") && !SeverActionsNativeExt2.LLMLane_IsHeld("companions.assess") && !SeverActionsNativeExt2.LLMLane_IsHeld("companions.interAssess")
            CheckInterFollowerAssessments(tickFollowers)
        EndIf
    EndIf
    _mindTickInFlight = false
EndEvent

Bool Function AssessmentBusy()
    {True while an assessment of either kind is in flight; SeverActions_CompanionLife holds
     its off-screen life dispatch back meanwhile.}
    Return SeverActionsNativeExt2.LLMLane_IsHeld("companions.assess") || SeverActionsNativeExt2.LLMLane_IsHeld("companions.interAssess")
EndFunction

Function DebugMsg(String msg)
    If SeverActionsNativeExt2.Settings_GetBool("debugMode")
        Debug.Trace("[SeverActions_CompanionMind] " + msg)
    EndIf
EndFunction

Bool Function _IsFollower(Actor akActor)
    Return akActor && SeverActionsNativeExt.Native_GetIsFollower(akActor)
EndFunction

Float Function GetGameTimeInSeconds()
    {Current game time in seconds.}
    Return Utility.GetCurrentGameTime() * 24.0 * SECONDS_PER_GAME_HOUR
EndFunction

Bool Function SpeakingWouldInterruptScene(Actor akSpeaker, Actor akTarget)
    {True when either actor is in a running scene. A named speaker skips SkyrimNet's own
     speaker filters, so every gamemaster_dialogue emitter must ask this.}
    If akSpeaker && SeverActionsNative.Native_IsActorInScene(akSpeaker)
        Return true
    EndIf
    If akTarget && SeverActionsNative.Native_IsActorInScene(akTarget)
        Return true
    EndIf
    Return false
EndFunction

; === Assessments ===

Function CheckRelationshipAssessments(Actor[] followers)
    {Fires at most one automatic player assessment per tick: the most overdue loaded
     follower past their randomized next-eligible time.}
    ; The lane is the in-flight gate and the watchdog (its 120 s claim expires by itself).
    ; A late reply still on the current channel lands on its own follower; once the next
    ; fire retires that channel, OnLLMRelAssessReady drops it.
    If SeverActionsNativeExt2.LLMLane_IsHeld("companions.assess")
        Return
    EndIf

    ; Pacing floor between LLM calls, scaled with party size above 10.
    Float gapA = AssessmentMinRealGapSeconds
    If followers.Length > 10
        gapA = gapA * (1.0 + (followers.Length - 10) / 10.0)
    EndIf
    Float dtA = Utility.GetCurrentRealTime() - LastAssessClassFireRT
    If LastAssessClassFireRT > 0.0 && dtA >= 0.0 && dtA < gapA
        Return
    EndIf

    Actor player = Game.GetPlayer()
    Cell playerCell = player.GetParentCell()
    If !playerCell
        Return
    EndIf

    Float now = GetGameTimeInSeconds()

    Actor bestCandidate = None
    Float bestOverdue = 0.0

    Int i = 0
    While i < followers.Length
        Actor follower = followers[i]
        ; Loaded, not same-cell: exterior cells are 4096u, so a same-cell test starves a
        ; companion waiting a few metres away.
        If follower && !follower.IsDead() && follower.Is3DLoaded()
            Float nextEligible = SeverActionsNativeExt2.Assess_GetTime(follower, ASSESS_NEXT)
            ; No next-eligible yet: last assess + the min cooldown.
            If nextEligible == 0.0
                Float lastAssess = SeverActionsNativeExt2.Assess_GetTime(follower, ASSESS_LAST)
                nextEligible = lastAssess + (SeverActionsNativeExt2.Settings_GetFloat("assessmentCooldownMin") * SECONDS_PER_GAME_HOUR)
            EndIf

            If now >= nextEligible
                Float overdue = now - nextEligible
                If !bestCandidate || overdue > bestOverdue
                    bestCandidate = follower
                    bestOverdue = overdue
                EndIf
            EndIf
        EndIf
        i += 1
    EndWhile

    If bestCandidate
        FireRelationshipAssessment(bestCandidate)
    EndIf
EndFunction

Event OnAssessRelNow(String eventName, String strArg, Float numArg, Form sender)
    {Manual "How They See You" refresh from the Companions page (sender = the follower).
     Skips the picker's game-time cooldown and pre-empts an autonomous assessment in
     flight (claim released, channel retired, so its reply is dropped). The Background AI
     toggle still applies.}
    Actor akActor = sender as Actor
    If !akActor
        Return
    EndIf
    DebugMsg("Manual relationship assessment requested for " + akActor.GetDisplayName())
    If SeverActionsNativeExt2.LLMLane_IsHeld("companions.assess")
        DebugMsg("Manual request pre-empts the assessment in flight")
        SeverActionsNativeExt2.LLMLane_Release("companions.assess")
        PendingAssessmentActor = None
        If AssessEventNameCur != ""
            String retired = AssessEventNameCur
            AssessEventNameCur = ""
            UnregisterForModEvent(retired)
        EndIf
    EndIf
    FireRelationshipAssessment(akActor)
EndEvent

Function FireRelationshipAssessment(Actor akActor)
    {Sends sever_relationship_assess for one follower; cooldown and pacing checks are the
     callers'. The native builds the context (FormID, plus socialGraph and relevantMemories
     when PublicAPI is up, trimmed and capped) so the raw memory JSON - tens of KB - never
     becomes a Papyrus string: a save that captures one will not load.}
    If !SeverActionsNativeExt2.LLMLane_TryClaim("companions.assess", 120.0)
        DebugMsg("Relationship assessment already in flight - request for " + akActor.GetDisplayName() + " dropped")
        Return
    EndIf
    ; Retire the previous channel (an expired claim's, or a refused dispatch's) BEFORE the
    ; pending actor changes: every call below can yield, and a late reply on the old channel
    ; must not land on this follower.
    If AssessEventNameCur != ""
        String retired = AssessEventNameCur
        AssessEventNameCur = ""
        UnregisterForModEvent(retired)
    EndIf
    PendingAssessmentActor = akActor
    LastAssessClassFireRT = Utility.GetCurrentRealTime()
    Float nowTime = GetGameTimeInSeconds()
    SeverActionsNativeExt2.Assess_SetTime(akActor, ASSESS_LAST, nowTime)
    ; Provisional 0.5 game-hr retry only: OnRelationshipAssessment commits the full
    ; randomized cooldown on success, so a dropped or refused call does not shelve this
    ; follower for hours.
    SeverActionsNativeExt2.Assess_SetTime(akActor, ASSESS_NEXT, nowTime + (0.5 * SECONDS_PER_GAME_HOUR))

    ; Prompt module not installed (FOMOD): skip, or SkyrimNet logs "prompt not found" every cycle.
    If !SeverActionsNative.Native_IsPromptAvailable("sever_relationship_assess")
        DebugMsg("Relationship assessment skipped: sever_relationship_assess.prompt not installed")
        ; Release the claim, or the lane stays held for its TTL (blocking off-screen life).
        SeverActionsNativeExt2.LLMLane_Release("companions.assess")
        PendingAssessmentActor = None
        Return
    EndIf

    ; Through the native bridge relay: the reply comes back full-length by ModEvent
    ; (SkyrimNet's Papyrus callback truncates at ~1024 chars) and the Background AI toggle
    ; covers the call. This dispatch opens its own channel (see AssessSeq).
    AssessSeq += 1
    AssessEventNameCur = "SeverActions_LLM_RelAssess_" + AssessSeq
    RegisterForModEvent(AssessEventNameCur, "OnLLMRelAssessReady")
    Bool sent = SeverActionsNativeExt2.Native_LLM_DispatchRelationshipAssess(akActor, AssessEventNameCur)

    If !sent
        UnregisterForModEvent(AssessEventNameCur)
        AssessEventNameCur = ""
        PendingAssessmentActor = None
        SeverActionsNativeExt2.LLMLane_Release("companions.assess")
        DebugMsg("Relationship assessment LLM dispatch refused for " + akActor.GetDisplayName() \
            + " (bridge down, master toggle off, or prompt missing)")
    Else
        DebugMsg("Relationship assessment queued for " + akActor.GetDisplayName() + " (enriched=" + SeverActionsNative.IsPublicAPIReady() + ")")
    EndIf
EndFunction

Event OnLLMRelAssessReady(string eventName, string strArg, float numArg, Form sender)
    {Relay reply (strArg = response, numArg = success). A reply on any channel but the
     current one is dropped (see AssessSeq).}
    UnregisterForModEvent(eventName)
    If eventName != AssessEventNameCur
        Return
    EndIf
    AssessEventNameCur = ""
    OnRelationshipAssessment(strArg, numArg as Int)
    ; A manual assessment can pre-empt this one. Do not release the new channel.
    If AssessEventNameCur == ""
        SeverActionsNativeExt2.LLMLane_Release("companions.assess")
    EndIf
EndEvent

Function OnRelationshipAssessment(String response, Int success)
    {Applies a player-assessment reply (JSON: rapport, trust, loyalty, mood deltas, blurb,
     eid/mid/did watermarks) to the pending follower.}
    ; Read before the first native call: a fire during that call's yield changes the pending actor.
    Actor akActor = PendingAssessmentActor
    PendingAssessmentActor = None

    If success != 1 || !SeverActionsNativeExt2.Assessment_ValidBond(response)
        Debug.Trace("[SeverActions_CompanionMind] Bond assessment failed or incomplete. Retry pending.")
        Return
    EndIf

    If !akActor || akActor.IsDead() || !_IsFollower(akActor)
        DebugMsg("Relationship assessment: actor not found or no longer a follower")
        Return
    EndIf

    ; Sent before the player's Start over: its numbers and summary are about the bond that was reset. A tie
    ; (game time stands still in the menu) counts as before.
    Float bondReset = SeverActionsNativeExt2.Assess_GetTime(akActor, ASSESS_RESET)
    If bondReset > 0.0 && bondReset >= SeverActionsNativeExt2.Assess_GetTime(akActor, ASSESS_LAST)
        DebugMsg("Relationship assessment for " + akActor.GetDisplayName() + " dropped: sent before a Start over")
        Return
    EndIf

    ; Success: commit the full randomized cooldown (the fire set only a provisional retry).
    Float assessCooldownSec = Utility.RandomFloat(SeverActionsNativeExt2.Settings_GetFloat("assessmentCooldownMin"), SeverActionsNativeExt2.Settings_GetFloat("assessmentCooldownMax")) * SECONDS_PER_GAME_HOUR
    SeverActionsNativeExt2.Assess_SetTime(akActor, ASSESS_NEXT, GetGameTimeInSeconds() + assessCooldownSec)

    ; The prompt caps deltas at +/-15 (rapport/trust/loyalty) and +/-20 (mood); the natives
    ; only clamp the range to +/-100, so the caps are enforced here.
    Int rapportChange = ClampAssessDelta(SeverActionsNativeExt2.Json_GetInt(response, "/rapport"), 15)
    Int trustChange = ClampAssessDelta(SeverActionsNativeExt2.Json_GetInt(response, "/trust"), 15)
    Int loyaltyChange = ClampAssessDelta(SeverActionsNativeExt2.Json_GetInt(response, "/loyalty"), 15)
    Int moodChange = ClampAssessDelta(SeverActionsNativeExt2.Json_GetInt(response, "/mood"), 20)
    Int lastEventId = SeverActionsNativeExt2.Json_GetInt(response, "/eid")
    Int lastMemoryId = SeverActionsNativeExt2.Json_GetInt(response, "/mid")
    Int lastDiaryId = SeverActionsNativeExt2.Json_GetInt(response, "/did")
    String blurb = SeverActionsNativeExt2.Json_GetString(response, "/blurb")
    String cause = SeverActionsNativeExt2.Json_GetString(response, "/cause")

    ; One native call: the deltas inside the ranges, the summary (the native blurb is the only copy; prompts read it
    ; through sever_player_blurb), and a history entry with the cause for the Companions page's Undo.
    Bool sharpFall = SeverActionsNativeExt2.Bond_ApplyAssessment(akActor, rapportChange, trustChange, loyaltyChange, moodChange, blurb, cause)
    SeverActionsNativeExt2.Bond_NoteSources(akActor, response)
    ; Dedup watermarks live in FollowerData.
    If lastEventId > 0
        SeverActionsNativeExt.Native_SetLastAssessEventId(akActor, lastEventId)
    EndIf
    If lastMemoryId > 0
        SeverActionsNativeExt.Native_SetLastAssessMemoryId(akActor, lastMemoryId)
    EndIf
    If lastDiaryId > 0
        SeverActionsNativeExt.Native_SetLastAssessDiaryId(akActor, lastDiaryId)
    EndIf

    DebugMsg("Player bond assessment accepted for " + akActor.GetFormID())
    If blurb != ""
        SeverActionsNative.Magelight_RefreshPage("companions")
    EndIf

    If rapportChange == 0 && trustChange == 0 && loyaltyChange == 0 && moodChange == 0
        DebugMsg(akActor.GetDisplayName() + " assessment: no change (eid " + lastEventId + ", mid " + lastMemoryId + ", did " + lastDiaryId + ")" + ", blurb=" + (blurb != ""))
        Return
    EndIf

    ; Resets the native ticker's neglect clock.
    SeverActionsNativeExt.Native_SetInteractionTime(akActor, GetGameTimeInSeconds())

    ; Debug log only, never a SkyrimNet event: mechanics text ("rapport +3") would leak into
    ; get_recent_events and the diaries. The blurb is the narrative-facing output.
    String summary = akActor.GetDisplayName() + " relationship assessed:"
    If rapportChange != 0
        summary += " rapport " + rapportChange
    EndIf
    If trustChange != 0
        summary += " trust " + trustChange
    EndIf
    If loyaltyChange != 0
        summary += " loyalty " + loyaltyChange
    EndIf
    If moodChange != 0
        summary += " mood " + moodChange
    EndIf

    DebugMsg(summary)

    ; A sharp fall (5+ actually applied, inside the prompt's "meaningful" band) is said at once, while the player
    ; can still answer it, instead of waiting on the Companions page.
    If sharpFall
        Debug.Notification(SeverActionsNativeExt2.Native_L10nFmt("companionmind.bondFell", akActor.GetDisplayName()))
    EndIf
EndFunction

Function CheckInterFollowerAssessments(Actor[] followers)
    {Fires at most one inter-follower assessment per tick, for the most overdue follower.
     No proximity requirement (opinions come from shared events and memories); needs 2+.}
    If SeverActionsNativeExt2.LLMLane_IsHeld("companions.interAssess")
        Return
    EndIf

    If followers.Length < 2
        Return
    EndIf

    ; Pacing floor shared with the player assessments (one stamp paces both).
    Float gapI = AssessmentMinRealGapSeconds
    If followers.Length > 10
        gapI = gapI * (1.0 + (followers.Length - 10) / 10.0)
    EndIf
    Float dtI = Utility.GetCurrentRealTime() - LastAssessClassFireRT
    If LastAssessClassFireRT > 0.0 && dtI >= 0.0 && dtI < gapI
        Return
    EndIf

    Float now = GetGameTimeInSeconds()

    Actor bestCandidate = None
    Float bestOverdue = 0.0

    Int i = 0
    While i < followers.Length
        Actor follower = followers[i]
        If follower && !follower.IsDead()
            Float nextEligible = SeverActionsNativeExt2.Assess_GetTime(follower, ASSESS_INTER_NEXT)
            If nextEligible == 0.0
                Float lastAssess = SeverActionsNativeExt2.Assess_GetTime(follower, ASSESS_INTER_LAST)
                nextEligible = lastAssess + (SeverActionsNativeExt2.Settings_GetFloat("interFollowerCooldownMin") * SECONDS_PER_GAME_HOUR)
            EndIf

            If now >= nextEligible
                Float overdue = now - nextEligible
                If !bestCandidate || overdue > bestOverdue
                    bestCandidate = follower
                    bestOverdue = overdue
                EndIf
            EndIf
        EndIf
        i += 1
    EndWhile

    If bestCandidate
        FireInterFollowerAssessment(bestCandidate, followers)
    EndIf
EndFunction

Function FireInterFollowerAssessment(Actor akActor, Actor[] followers)
    {Sends sever_relationship_interfollower for one assessor: context JSON with their FormID
     and dedup watermarks, and each other party member's FormID with the current pair values.}
    ; TTL 0 = the lane default (300 s).
    If !SeverActionsNativeExt2.LLMLane_TryClaim("companions.interAssess", 0.0)
        Return
    EndIf
    ; Retire the previous channel before the pending actor changes, as in FireRelationshipAssessment.
    If InterAssessEventNameCur != ""
        String retired = InterAssessEventNameCur
        InterAssessEventNameCur = ""
        UnregisterForModEvent(retired)
    EndIf
    PendingInterAssessActor = akActor
    InterAssessSeq += 1
    ; Use the original roster slots even if the live order changes before the reply.
    PendingInterMembers = PapyrusUtil.ActorArray(followers.Length)
    LastAssessClassFireRT = Utility.GetCurrentRealTime()
    Float nowTime = GetGameTimeInSeconds()
    ; Provisional 0.5 game-hr retry, as in FireRelationshipAssessment.
    SeverActionsNativeExt2.Assess_SetTime(akActor, ASSESS_INTER_NEXT, nowTime + (0.5 * SECONDS_PER_GAME_HOUR))

    ; No display names in this hand-built JSON: EscapeJsonString keeps a non-UTF-8 byte, and one
    ; makes SkyrimNet drop the whole context. The prompt names everyone through decnpc.
    String contextJson = "{\"npcFormId\":" + akActor.GetFormID()
    ; The prompt's dedup watermarks, from FollowerData.
    contextJson += ",\"lastInterEventId\":" + SeverActionsNativeExt.Native_GetLastInterAssessEventId(akActor)
    contextJson += ",\"lastInterMemoryId\":" + SeverActionsNativeExt.Native_GetLastInterAssessMemoryId(akActor)
    contextJson += ",\"lastInterDiaryId\":" + SeverActionsNativeExt.Native_GetLastInterAssessDiaryId(akActor)

    contextJson += ",\"assessorToken\":\"A" + InterAssessSeq + "\""
    String membersJson = ",\"partyMembers\":["
    Bool first = true
    Int i = 0
    While i < followers.Length
        Actor member = followers[i]
        If member && member != akActor && !member.IsDead()
            PendingInterMembers[i] = member
            Int memberFormId = member.GetFormID()
            Float affinity = SeverActionsNative.Native_GetPairAffinity(akActor, member)
            Float respect = SeverActionsNative.Native_GetPairRespect(akActor, member)

            If !first
                membersJson += ","
            EndIf
            membersJson += "{\"token\":\"P" + i + "\",\"formId\":" + memberFormId
            membersJson += ",\"affinity\":" + (affinity as Int)
            membersJson += ",\"respect\":" + (respect as Int) + "}"
            first = false
        EndIf
        i += 1
    EndWhile
    membersJson += "]"

    contextJson += membersJson + "}"

    ; Prompt module not installed: skip and release the claim (as in FireRelationshipAssessment).
    If first || !SeverActionsNative.Native_IsPromptAvailable("sever_relationship_interfollower")
        DebugMsg("Inter-follower assessment skipped: sever_relationship_interfollower.prompt not installed")
        SeverActionsNativeExt2.LLMLane_Release("companions.interAssess")
        PendingInterAssessActor = None
        PendingInterMembers = _noMembers
        Return
    EndIf

    ; Truncated replies fail validation and leave the provisional retry in place.
    InterAssessEventNameCur = "SeverActions_LLM_InterAssess_" + InterAssessSeq
    RegisterForModEvent(InterAssessEventNameCur, "OnLLMInterAssessReady")
    Bool sent = SeverActionsNativeExt.Native_LLM_Dispatch("sever_relationship_interfollower", contextJson, \
        InterAssessEventNameCur)

    If !sent
        UnregisterForModEvent(InterAssessEventNameCur)
        InterAssessEventNameCur = ""
        PendingInterAssessActor = None
        PendingInterMembers = _noMembers
        SeverActionsNativeExt2.LLMLane_Release("companions.interAssess")
        DebugMsg("Inter-follower assessment dispatch refused for " + akActor.GetDisplayName() \
            + " (bridge down, master toggle off, or prompt missing)")
    Else
        DebugMsg("Inter-follower assessment queued for " + akActor.GetDisplayName())
    EndIf
EndFunction

Event OnLLMInterAssessReady(string eventName, string strArg, float numArg, Form sender)
    {Relay reply; a reply on any channel but the current one is dropped (see AssessSeq).}
    UnregisterForModEvent(eventName)
    If eventName != InterAssessEventNameCur
        Return
    EndIf
    InterAssessEventNameCur = ""
    Actor assessor = PendingInterAssessActor
    Actor[] members = PendingInterMembers
    Int sequence = InterAssessSeq
    PendingInterAssessActor = None
    PendingInterMembers = _noMembers
    If (numArg as Int) == 1 && assessor && members
        Int applied = SeverActionsNativeExt2.Assessment_CommitOpinions(assessor, sequence, members, strArg)
        If applied >= 0
            Float now = GetGameTimeInSeconds()
            Float cooldown = Utility.RandomFloat(SeverActionsNativeExt2.Settings_GetFloat("interFollowerCooldownMin"), SeverActionsNativeExt2.Settings_GetFloat("interFollowerCooldownMax")) * SECONDS_PER_GAME_HOUR
            SeverActionsNativeExt2.Assess_SetTime(assessor, ASSESS_INTER_LAST, now)
            SeverActionsNativeExt2.Assess_SetTime(assessor, ASSESS_INTER_NEXT, now + cooldown)
            If applied > 0
                SeverActionsNativeExt2.Native_HydrateFollowerSystem_RebuildOpinions()
            EndIf
        Else
            Debug.Trace("[SeverActions_CompanionMind] A" + sequence + " rejected. Retry pending.")
        EndIf
    Else
        Debug.Trace("[SeverActions_CompanionMind] A" + sequence + " failed or retired. Retry pending.")
    EndIf
    SeverActionsNativeExt2.LLMLane_Release("companions.interAssess")
EndEvent

Int Function ClampAssessDelta(Int value, Int limit)
    {An LLM assessment delta held to the +/-limit the prompt states.}
    If value > limit
        Return limit
    ElseIf value < -limit
        Return -limit
    EndIf
    Return value
EndFunction

Event OnInit()
    ; No setup here (DR20): Maintenance runs from the companions provider.
    Debug.Trace("[SeverActions] SeverActions_CompanionMind: bound")
EndEvent
