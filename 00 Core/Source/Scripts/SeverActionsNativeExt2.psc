Scriptname SeverActionsNativeExt2 Hidden
{Third class of SeverActions natives: the Enterprises (Venture_*) natives and
 every newer batch. SeverActionsNativeExt hit the ~511-natives-per-script VM cap,
 which breaks native lookup for the whole class. The C++ registration's script
 name must match this class.}

; ── Enterprises (see ENTERPRISES.md), mixed with other toggles ──────────────
Bool Function Native_GetLLMCallsEnabled() Global Native
{Background-AI master toggle (llmCallsEnabled): false silences every SeverActions
 background LLM call. SkyrimNet's own dialogue is unaffected.}

Function Native_SetLLMCallsEnabled(Bool abEnabled) Global Native
{Set the Background-AI master toggle live only: nothing is recorded to the
 settings file or the Authority.}

Bool Function Native_GetFollowersCanTravel() Global Native
{Followers-can-travel toggle: true lets anyone SA rosters, walks or parks (a
 follower, a tag-along, a waiting casual) use the LLM TravelToPlace action
 (default false; anyone else always may). Read by the sever_travel_allowed
 decorator.}

Function Native_SetFollowersCanTravel(Bool abEnabled) Global Native
{Set the followers-can-travel toggle live only: nothing is recorded to the
 settings file or the Authority.}

Actor Function Native_GetKillerOf(Actor akActor) Global Native
{Who the engine records as this actor's killer (RE::Actor::GetKiller), or None.
 Lets the captive-death consequence tell an execution from neglect.}

Function Venture_SetTaxEnabled(Bool abEnabled) Global Native
{Master toggle for hold taxes on weekly enterprise income.}

Function Venture_SetTaxMult(Int aiPercent) Global Native
{Scale on the marginal hold-tax brackets, 0-200 percent (100 = baseline).}

Int Function Venture_AdjustHoldTaxForJarl(Actor akJarl, Int aiDeltaPct) Global Native
{Jarl petition: shift the jarl's hold tax by aiDeltaPct points (total adjust
 clamped -15..+25). Returns the new rate at a 250g take, or -1 when the actor has
 no crime faction.}

Int Function Venture_GetHoldTaxForJarl(Actor akJarl) Global Native
{The jarl's hold tax rate at a 250g take (-1 = no crime faction).}

Function Venture_DebugAdd(Actor akAssignee, Int job, Int arrangement, Int wageWeekly) Global Native
{Hire a test retainer. job: 0 Miner 1 Merchant 2 Alchemist 3 Farmer 4 Fence 5 Mercenary 6 Courtesan 7 Guard 8 Lumberjack 9 Custom 10 Blacksmith 11 Hunter 12 Brewer 13 Tanner. \
arrangement: 0 Employed 1 Partnership 2 Vassalage (coerced) 3 Sworn. wageWeekly applies to Employed/Sworn.}

Function Venture_DebugRemove(Actor akAssignee) Global Native
{Remove a retainer (debug cleanup / re-hire).}

Function Venture_ForceSettle() Global Native
{Force every active venture due and run a settlement pass now (logs each step).}

Function Venture_Collect(Actor akAssignee) Global Native
{Pay one retainer's pending escrow (gold + goods) to the player, remotely (board/MCM). Refuses a defiant Tribute retainer; dialogue uses Venture_CollectInPerson.}

Function Venture_CollectInPerson(Actor akAssignee) Global Native
{Face-to-face collect (dialogue): the only route to a DEFIANT Tribute retainer's withheld escrow; answering the dare makes them back down until the next settle.}

Function Venture_CollectAll() Global Native
{Collect pending escrow from every retainer.}

Function Venture_PayAllArrears() Global Native
{Pay back-wages across the roster, cheapest-first, clearing as many retainers as the player's purse can fully cover.}

Actor[] Function Venture_ListCourtesans() Global Native
{Active courtesan retainers (not deserted/hostile/jailed); empty when none.
 Soft cross-plugin surface for the NSFW plugin's client-visit scheduler.}

Function Venture_BookClientCoin(Actor akCourtesan, Int aiAmount) Global Native
{Settle a client's fee: the player's cut (the arrangement's playerCutPct) goes to
 escrow and is collected with the weekly income; the rest goes to the courtesan
 as real coin.}

Function Venture_Bail(Actor akAssignee) Global Native
{Pay a JAILED fence retainer's bounty from the player's gold to free them from the cell early. No-op unless the retainer is actually jailed.}

; Pay an ACTIVE fence's own illicit bounty from the player's purse, before the
; guards act. A jailed fence routes to Venture_Bail.
Function Venture_SettleBounty(Actor akAssignee) Global Native

Function Venture_ForceArrest(Actor akAssignee) Global Native
{Debug: deterministically arrest+jail a retainer now (seeds a test bounty if none).}

Function Venture_Reassure(Actor akAssignee) Global Native
{Temper hearing SUCCESS (heard out face to face). Consensual terms: morale up, any standing notice withdrawn. Coerced terms: cowed for one settle, no morale repair. Clears an armed Send-Word meeting; cooldown-gated when no meeting was armed.}

Function Venture_BrushOff(Actor akAssignee) Global Native
{Temper hearing FAILURE (grievance dismissed to their face): a bigger morale drop than a no-show; a resentful/aggrieved consensual retainer gives notice at once, a Tribute retainer turns defiant. Clears the armed meeting.}

Function Venture_GrantRaiseInPerson(Actor akAssignee) Global Native
{Temper hearing: the player agrees in conversation to raise pay (or ease coerced terms). Grants the pending ask, re-grants refused terms, or synthesizes standard raise terms, then runs the full grant settlement. Consumes an armed meeting. No-op for Enslaved.}

Function Venture_SetTemperEnabled(Bool abEnabled) Global Native
{Master toggle for the Temper consequence ladder. Off = morale still tracks, but no complaint letters, pilfering, notices, defiance, betrayal or escapes; standing notices lapse at the next settle.}

Function Venture_SetLevyEnabled(Bool abEnabled) Global Native
{Imperial Levy master switch (the Final Audit detail). Off = no case opens, and a
 detail in the field is disbanded on the next native tick: all fifteen disabled in
 place, the patrol quest stopped, the case reset to Dormant (Papyrus strips their
 overrides on SeverActions_FinalAuditDisbanded). On re-arms the purse-threshold
 deploy.}

Bool Function Venture_GetLevyEnabled() Global Native
{Current state of the Imperial Levy master switch.}

Bool Function Native_LeashHasHandLeash() Global Native
{Leash Framework 1.1.1+: the Leash_hand_chain armor (0x000D69) and the
 ApplyHolderOwnedLeashToBone API exist, so the rope can run from the holder's
 hand. False on 1.1.0 (neck only). The armor record is the gate: esm and DLL ship
 together.}
Bool Function Familiarity_SetBlurb(Actor akActor, String asText) Global Native
{Store the reputation assessment's impression of the player for akActor (read by
 sever_reputation_blurb). False, and nothing written, while the player keeps their own
 on the Companions page's Reasons tab.}
Bool Function Familiarity_ImportBlurb(Actor akActor, String asText) Global Native
{The one-time import of a StorageUtil SeverFamiliarity_Blurb: fills only an NPC with no
 impression in the DLL. True when it wrote one.}
Function Native_Familiarity_SetTier(Actor akActor, String asTier) Global Native
{Store the reputation assessment's familiarity verdict: "stranger" / "passing" /
 "met_once" / "acquainted" / "familiar". It replaces an earlier verdict; the
 player_familiarity decorator reports it when it is above the contact ladder's tier
 (hard bonds set a floor too). An unknown token is ignored.}

Bool Function Native_IsLeashFrameworkInstalled() Global Native
{Leash Framework (Nexus 187303) present: LeashFramework.dll loaded AND
 Leash.esm in the load order. False = the package-only leash.}

Bool Function Native_IsSkyMessageInstalled() Global Native
{SkyMessage present (SkyrimScripting.MessageBox.dll loaded). Every call into
 SeverActions_SkyMessageLib is gated on it; false = no popup, the caller takes
 its no-selection path.}

Bool Function Native_IsIEDInstalled() Global Native
{Immersive Equipment Displays present (ImmersiveEquipmentDisplays.dll loaded). Every
 call into SeverActions_IEDLib is gated on it.}

Bool Function Venture_Hire(Actor akAssignee, String asJob, String asArrangement) Global Native
{Hire an NPC as a retainer. Job/arrangement are free text (normalized natively). Returns false on unparseable job or if already a retainer.}

Function Venture_PayArrears(Actor akAssignee) Global Native
{Pay a retainer's owed back-wages from the player's gold; clearing it restores good standing.}

Bool Function Venture_ClaimsJailThisWeek(Actor akAssignee) Global Native
{True while this actor's venture already put them in custody this settle week. The off-screen life sim checks it before its own arrest/bounty consequence, so one week cannot land two bounties. False for non-retainers.}

Function Venture_GrantLoan(Actor akAssignee) Global Native
{Grant the loan this retainer asked for - gold leaves the player's purse, a DebtStore entry backs it, and repayment is garnished from THEIR weekly take. No-op if no ask is pending or the player can't afford it.}

Int Function Venture_MigrateCampCuts() Global Native
{Migration: camp Tribute ventures still at the old default cuts move to the new
 ones (Partnership 40 -> 20, Vassalage 60 -> 40); renegotiated cuts are untouched.
 Idempotent. Returns how many moved. Run by SeverActions_Enterprises._MigrateCampCuts
 under the MIGR claim CampCutRetune.}

Function Venture_RefuseLoan(Actor akAssignee) Global Native
{Refuse the loan this retainer asked for. Costs loyalty and starts an ask cooldown. No-op if no ask is pending.}

Function Venture_ForgiveLoan(Actor akAssignee) Global Native
{Write off what this retainer still owes on a loan - clears the balance and the backing DebtStore entry, and buys real loyalty. No-op if they owe nothing.}

Bool Function Venture_Dismiss(Actor akAssignee) Global Native
{End a retainer's service (amicable - no exit theft). Returns false if not a retainer.}

Int Function Venture_Count() Global Native
{Number of venture records, whatever their status.}

Bool Function Venture_IsRetainer(Actor akActor) Global Native
{True if this actor has a venture record, whatever its status (a deserter or a hostile ex-retainer included). See Venture_IsActiveRetainer.}

Actor Function Venture_GetAssigneeAt(Int index) Global Native
{The retainer at an index (0..Venture_Count()-1); the order holds only while the roster is unchanged. None if out of range or not loadable.}

String Function Venture_LetterSubject(Actor akRetainer) Global Native
{Pending courier-letter subject for this retainer ("" if none). Queued by the worklife story gen; pull on the SeverActions_VentureLetter ModEvent.}

String Function Venture_LetterBody(Actor akRetainer) Global Native
{Pending courier-letter body for this retainer ("" if none).}

String Function Venture_LetterReason(Actor akRetainer) Global Native
{Pending courier-letter reason tag for this retainer.}

Function Venture_ClearLetter(Actor akRetainer) Global Native
{Drop the pending courier letter for this retainer (call after dispatching).}

Function Venture_DebugRequestLetter(Actor akRetainer) Global Native
{DEBUG: force an LLM-generated letter from this retainer; a courier goes out when the model returns (the real settle->letter->courier path).}

Bool Function Venture_DebugForceAmbush() Global Native
{DEBUG: force a retainer-grudge ambush now, skipping the delay/cooldown/location gates (an armed grudge, else one armed on a deserter, else any venture entry; captives and an entry whose ambush letter is still being written are skipped). Fires SeverActions_VentureAmbush once the letter is ready. False with no venture entries; True can still fire nothing.}

Function Venture_RegisterAmbushThug(Actor akThug) Global Native
{Mark a spawned actor as part of the live ambush standoff, so the is_ambush_thug decorator offers them Stand Down / Attack. Cleared on resolve.}

Function Venture_ClearAmbushThugs() Global Native
{Clear the live-ambush thug roster when the standoff resolves (stood down, attacked or failed).}

String Function Venture_AmbushTaunt(Actor akDeserter) Global Native
{The lead thug's spoken opener: who sent them and why (templated from the deserter's grievance).}

Function Venture_StageThugDirective(Actor akThug, Actor akDeserter) Global Native
{Give a spawned thug a high-importance memory to hold and parley until the player answers, then resolve by stand-down or attack, so they don't swing on the first word.}

Function Venture_Dump() Global Native
{Log a summary of every venture (escrow, purse, arrears, heat, loyalty, status).}

Function Venture_SetEnabled(Bool abEnabled) Global Native
{Enable/disable the autonomous weekly settlement heartbeat.}

; ─── Camp takeover ──────────────────────────────────────────────────────────
; The speaker's camp swears to the player. abViaLeader True: the speaker must be
; the leader. False: one member's consent vote in a leaderless camp; only the vote
; that completes the roll swears (Camp_ConsentTally). True only when the camp
; swore, so an LLM cannot swear a camp while its chief stands there.
Bool Function Camp_Swear(Actor akSpeaker, Bool abViaLeader) Global Native

; The leader of the camp the player is standing in (None if none).
Actor Function Camp_LeaderAtPlayer() Global Native

; Any living member of the camp the player is standing in.
Actor Function Camp_AnyMemberAtPlayer() Global Native

; Let a camp go: closes its books, thaws the respawn freeze and drops it back to wild.
Bool Function Camp_Release(Actor akMember) Global Native

; The chief renounces the oath (hostile Camp_Release): books close, the camp
; reverts to wild and the whole crew turns on the player. Refuses non-leaders.
Bool Function Camp_Renounce(Actor akLeader) Global Native

; 0 wild / 1 leaderless / 2 sworn / -1 not in a camp.
Int Function Camp_State(Actor akMember) Global Native

; Is this actor the leader of their camp?
Bool Function Camp_IsLeader(Actor akActor) Global Native

; ── War-band muster ──────────────────────────────────────────────────────
; Camp ids cross as Int, bit-exact (ESL-range ids come out negative).
Int Function Camp_CampIdOf(Actor akActor) Global Native
Actor[] Function Camp_GetMembers(Int aiCampId) Global Native
; Full roster size, including members whose refs do not resolve right now
; (detached cell); Camp_GetMembers returns only the resolvable ones.
Int Function Camp_RosterCount(Int aiCampId) Global Native
Bool Function Camp_SetMustered(Int aiCampId, Bool abOn) Global Native
Bool Function Camp_IsMustered(Int aiCampId) Global Native
Bool Function Camp_IsSworn(Int aiCampId) Global Native

; True removal of a runtime-added faction membership. RemoveFromFaction only
; writes rank -1, a second entry beside any later membership, which rank-blind
; readers (SkyrimNet's is_in_faction, GetInFaction package conditions) still
; count as membership. Pass only a faction never authored on an NPC base (see
; FactionUtils::RemoveClean). True = something was removed.
Bool Function Faction_RemoveClean(Actor akActor, Faction akFaction) Global Native
; True while akActor is the guard of a live arrest or dispatch; false once their part
; ends (jailing, a release, a cancel), though a jailed prisoner's session still names
; them.
Bool Function Native_ArrestSession_IsGuardOnTask(Actor akActor) Global Native
; The prisoner's arrest session's crime faction (the jurisdiction the arrest resolved); None
; without a session.
Faction Function Native_ArrestSession_GetCrimeFaction(Actor akPrisoner) Global Native

; ── Hold sites: the hold a place belongs to (its location chain's LCTN FNAM) ──
; The registered hold's crime faction akRef stands in; None when the place maps to no
; registered hold.
Faction Function Hold_GetCrimeFactionForRef(ObjectReference akRef) Global Native
; Where akRef stands: 0 = in no hold, 1 = in a registered hold, 2 = in a hold SA cannot map
; (Solstheim, an unregistered modded hold).
Int Function Hold_SiteStatusForRef(ObjectReference akRef) Global Native
; The registered jail name ("Riften Jail") / hold name ("The Rift") of a crime faction; "" if
; it is not a registered hold's.
String Function Hold_GetJailNameForCrime(Faction akCrimeFaction) Global Native
String Function Hold_GetHoldNameForCrime(Faction akCrimeFaction) Global Native
; True for a player teammate, a rostered follower or a retainer on guard duty: the
; companions the friendly-fire guard keeps from fighting the player or each other.
Bool Function FriendlyFire_IsProtected(Actor akActor) Global Native
; True, once, when the friendly-fire guard caught akActor turning on the player within the
; last afSeconds of real time: the mark is used up.
Bool Function FriendlyFire_TakeForgiven(Actor akActor, Float afSeconds) Global Native
; Whom a companion told to attack akAlly means to fight: akAlly's combat target, else the nearest actor
; fighting akAlly; None when akAlly is in no fight. Never the player or a protected actor.
Actor Function Combat_FindAllyAttacker(Actor akAttacker, Actor akAlly) Global Native
; A relationship assessment's reply: adds the deltas inside the bond ranges, sets a non-empty summary, and puts
; what moved (with asCause) in the Companions page's history. True when rapport, trust or loyalty fell by 5+.
Bool Function Bond_ApplyAssessment(Actor akActor, Int aiRapport, Int aiTrust, Int aiLoyalty, Int aiMood, String asBlurb, String asCause) Global Native
; After Bond_ApplyAssessment: the lines the reply's "sources" cite (only those the assessment was shown), onto
; the history entry it wrote and as what the read on the player is based on. True when any was kept.
Bool Function Bond_NoteSources(Actor akActor, String asReply) Global Native
; Notes on the Companions page's history that akActor turned on akTarget and left the player's service.
Function Bond_NoteTurn(Actor akActor, Actor akTarget) Global Native
; Records who akActor's SA forced fight is against (ForceAttack), so the friendly-fire guard
; exempts that pair only. Cleared with the forced-combat flag.
Function Native_SetForcedCombatPartner(Actor akActor, Actor akPartner) Global Native
; True while Walk With Me leads akActor (seated in its quest alias now or within 30 s): SA's
; follow upkeep stands down for them. False without Walk With Me.
Bool Function WalkWithMe_Leads(Actor akActor) Global Native
ObjectReference Function Camp_HomeMarker(Int aiCampId) Global Native
Float Function Camp_TravelHoursTo(Actor akMember) Global Native

; Master toggle for camp takeover (the Truce has its own). Off removes the
; takeover actions from eligibility.
Function Camp_SetTakeoverEnabled(Bool abEnabled) Global Native

; Toggle (default on): freeze a camp's encounter zone on takeover so it stops
; repopulating.
Function Camp_SetFreezeRespawn(Bool abEnabled) Global Native

; Master toggle for retainer LOAN requests (raises have their own).
Function Venture_SetLoansEnabled(Bool abEnabled) Global Native

Function Venture_SetStoryCap(Int aiCap) Global Native
{Max work-life vignettes (LLM calls) per settle batch. -1 = Auto (~40% of the active roster, min 1, cap 12); 0 = off (income still settles); 1-12 = fixed. Skipped retainers rotate in later, least-recently-storied first.}

; Global venture-output scaler, 25-300 percent (100 = tuned baseline). Scales
; every venture's weekly production at settle and the board's projection.
Function Venture_SetProductionMult(Int aiPercent) Global Native

; Meet a pending raise ask halfway, in person (the NegotiateTerms action).
; No-op when nothing is pending. Also settles an armed hearing.
Function Venture_NegotiateRaise(Actor akActor) Global Native

Function Venture_SetRaisesEnabled(Bool abEnabled) Global Native
{Master toggle for retainer raise requests. Off = no raise asks, so no refusal skim; the resentment skim follows the Temper toggle.}

Function Venture_SetAmbushesEnabled(Bool abEnabled) Global Native
{Master toggle for retainer grudges: off = a wronged desertion arms no grudge and sends no thugs.}

Function Venture_SetRenownCapEnabled(Bool abEnabled) Global Native
{Master toggle for the Renown roster cap: off = renown and tier still track, but hiring is never capped.}

; ── Stewards ────────────────────────────────────────────────────────────
; One steward per hold (keyed by the hold's crime faction). After each weekly
; settle, the hold's retainer escrow sweeps into the steward's vault (the
; steward keeps a 15% cut of each sweep).

String Function Steward_Appoint(Actor akActor, Int aiWeeklyWage, String asHoldName = "") Global Native
{Appoint a retainer steward of asHoldName ("" = their own hold) and sweep the hold's escrow in now. Returns the hold name, or "" if refused (not a retainer, no hold, seat taken). aiWeeklyWage is stored but no longer drives pay.}

Int Function Steward_Dismiss(Actor akActor) Global Native
{Dismiss this steward: the vault remainder is paid to the player and returned; hold retainers keep their own escrow again. 0 if not a steward.}

Int Function Steward_DismissHold(String asHoldName) Global Native
{Dismiss the named hold's steward (board/UI path). Returns the vault remainder paid to the player; 0 if no steward.}

Int Function Steward_Collect(Actor akActor) Global Native
{Pay the player this steward's whole vault and write the cash-book line. Returns the amount; 0 if not a steward or the vault is empty.}

Int Function Steward_CollectHold(String asHoldName) Global Native
{Collect a hold's steward vault by hold name (board/UI path). Returns the amount paid to the player.}

String Function Steward_HoldNameOf(Actor akActor) Global Native
{The hold this actor stewards ("" if none). Cheap gate for dialogue/UI.}

; ── Steward visits (ai_docs/STEWARD_VISITS.md) ──────────────────────────
; A steward walks out to one of their retainers, lingers a couple of game days
; and goes home. Native picks who and when; SeverActions_Enterprises owns the
; packages.

Function Steward_VisitLegDone(Actor akSteward, Bool abArrived) Global Native
{Report a steward's visit journey. Marshals to the game thread, so arrival comes
 back as the SeverActions_StewardVisitArrived ModEvent (Papyrus then posts the
 anchor + sandbox); false drops the visit. No-op unless that steward is mid-journey.}


; ── The Final Audit's approach (a real journey, not a teleport) ─────────

Function Venture_Audit_TravelLegDone(Bool abArrived) Global Native
{Report the Legate's walk to the player. True hands off to the follow package
 for the last stretch; false stages the detail behind the player, so the
 encounter happens either way. Marshals to the game thread; no-op with no walk
 in flight.}

Bool Function Venture_Audit_IsTraveling() Global Native
{Is the Legate walking to the player under the travel orchestrator? Check it
 before applying the march packages: the follow package (priority 110) outranks
 the traveller alias (106), so the march would stop the walk dead.}

; ── Truce scope ─────────────────────────────────────────────────────────

Function Native_Truce_SetDungeons(Bool abOn) Global Native
{Include outlaws holding a dungeon (barrow, crypt, Dwemer ruin) in the truce.
 False = a dungeon stays a fight. Camps are tagged Dungeon too, but the lair
 keyword is checked first, so a camp never counts. Turning it off releases
 anyone pacified in a dungeon on the next sweep.}

; ── Engine tweaks ───────────────────────────────────────────────────────

Function Sandbox_SetCylinder(Bool abEnabled, Float afHeight) Global Native
{Multi-floor sandboxing: widens the sandbox search cylinder GMSTs (fSandboxCylinderTop/Bottom) so sandboxing NPCs use other floors, at runtime with no ESP override. afHeight = the reach above and below, clamped 150-4096 units. Widen-only, never narrowing another mod's wider value; disabled restores the load order's values.}

; ── Venture: kidnap search, ambush roster ───────────────────────────────
Bool Function Venture_FireKidnapSearch(Actor victim) Global Native
; Fire a search-party standoff for a held captive (event sender = victim; the grudge-ambush machinery, its toggle and global cooldown). True if queued. SeverActions_Ambush sets the once-per-captivity search flag when the searchers spawn; the cooldown keeps a second request out meanwhile.
Bool Function Venture_IsAmbushThug(Actor akActor) Global Native
{True while the actor is a live Venture ambush thug (mutex-guarded set).}

Int Function Venture_AmbushThugCount() Global Native
{How many thugs the live ambush roster holds (transient: 0 right after a load).
 A load-time standoff teardown ends the persuasion window only at 0, so it never
 ends one another owner opened this session (plan R23).}

Bool Function Venture_RearmAbandonedGrudge(Actor akDeserter) Global Native
{A grudge standoff abandoned across a load: arms the deserter's spent grudge again, due after
 the usual delay, unless they are back in service or held captive. True if it re-armed.}

; ── Camp challenge ─────────────────────────────────────────────────────────
; In a WILD camp's interior, the first outlaw who detects the player comes over to
; ask their business, via the SeverActions_CampChallenge ModEvent
; (sender = challenger). Papyrus owns the walk and the card and reports the
; outcome here.

Function Camp_ChallengeAllow() Global Native
{The player talked their way past: the truce holds, and re-entering will not
 re-challenge until they leave the location.}

Function Camp_ChallengeRefuse(String asWhy = "") Global Native
{The challenge failed (refused, lied, walked away, or answered with a blade).
 Breaks the camp's truce on both sides of the door: distance propagation cannot
 cross a cell boundary, but the challenger met the player.}

Function Camp_ChallengeSetEnabled(Bool abEnabled) Global Native
{Master toggle for the challenge encounter.}

Function Camp_ChallengeSetCard(Bool abEnabled) Global Native
{Show the UI card when the challenger arrives. Off by default: the outlaw just
 asks and the player answers in dialogue.}

Bool Function Camp_ChallengeCardEnabled() Global Native

Function Camp_ChallengeSetSeconds(Float afSeconds) Global Native
{Seconds the player has to answer before the challenger gives up (clamped 10-600).}

Float Function Camp_ChallengeGetSeconds() Global Native

Function Camp_ChallengeEngaged() Global Native
{The challenger reached the player: stands the dispatch watchdog down so it does
 not re-send the challenger mid-question.}

Bool Function Camp_ChallengeNoteAttack(Actor akAttacker) Global Native
{An outlaw attacked the player or a teammate during a live challenge. True when
 the attacker is the challenger or a member of the questioned camp: the challenge
 is refused natively (the whole camp breaks) and the caller tears the walk down.}

Bool Function Camp_ChallengeIsPending(Actor akActor) Global Native
{True only for the one outlaw challenging the player and still awaiting an answer
 (the camp_challenge_pending decorator's twin). Use it to drop stale arrival or
 choice events.}

String Function Camp_Name(Actor akMember) Global Native
{Display name of this actor's camp, or "" when they are in no registered camp.}

; ── Challenge card ──────────────────────────────────────────────────────────

Bool Function Magelight_OpenChallengePrompt(Actor akChallenger, String asCampName, Int aiTimeoutMs) Global Native
{Non-pausing card asking how the player answers the challenge. False when the UI
 is unavailable or another view holds focus; the caller then falls back to a
 notification.}

Function Magelight_CloseChallengePrompt() Global Native
Bool Function Magelight_IsChallengePromptOpen() Global Native
Bool Function Magelight_IsChallengePromptAvailable() Global Native

; ─── Chronometer (per-script tick service) ────────────────────────────────
; Replaces RegisterForSingleUpdate on quest 0D62, whose one pending timer is
; shared by every script on the form. Each script owns a unique ModEvent name
; ("SeverActions_Tick_<X>"; registrations are keyed by form and name) AND a
; unique callback name (OnChronoTick_<X>): delivery runs a callback on every
; script of the form that defines it. One slot per name (a re-request replaces
; the pending tick). Pending ticks do not survive save/load (load paths re-arm)
; and are cleared on revert.
Function Chrono_Request(String asEventName, Float afSeconds) Global Native
{Arm (or replace) a one-shot tick: asEventName fires as a senderless ModEvent
 in afSeconds real seconds. Register the handler first or in the same function
 (each script's ChronoArm helper does both).}
Function Chrono_Cancel(String asEventName) Global Native
{Drop a pending tick; no-op when none is pending under that name.}
Int Function Chrono_TickCountSinceLoad(String asEventName) Global Native
{Acknowledged ticks under asEventName since the last load: a fired tick counts
 once the script answers with its own Chrono_Request or Chrono_Cancel. 0 for a
 dropped delivery, an unbound script or a missing DLL. Init's watchdog (K4) reads it.}

; --- Kernel session (plan 3.4 K0, R15) -------------------------------------
Int Function Kernel_AbiVersion() Global Native
{The DLL's kernel ABI number, compared by SeverActions_Init with its own constant.
 0 = no DLL, or a DLL older than the handshake (public 3.9.14); any other mismatch
 = DLL and scripts from different builds. Bump both together.}
Bool Function Kernel_OnSessionStart() Global Native
{Queue the native post-load / new-game task list (settings replay, cosave
 re-seats, load recovery seeds) on the game thread, once per session: a no-op
 after SE's kNewGame; on VR (no kNewGame) Init.OnInit is the only door. True when
 queued now, false when already run or queued. After a kNewGame run it still
 queues the module corroboration, since kNewGame fires before the quest's
 scripts exist.}
Int Function Kernel_SkyrimNetApiVersion() Global Native
{SkyrimNet's PublicAPI version as the DLL resolved it (0 = not loaded). Below v8
 the quest-awareness summaries are off (below v5 the completion memories too),
 and Init shows a notice.}
Int Function Kernel_SkyrimNetPackageApi() Global Native
{SkyrimNet's package-registry API version (0 = SkyrimNet absent or too old). At 1+ the
 SkyrimNetApi natives RegisterPackageEx, UnregisterPackageEx, ListPackage and the owned
 HoldPackages / ReleaseHeldPackages / IsHoldingPackages exist and the package ModEvents
 are sent.}
Float Function Kernel_RealTime() Global Native
{Real seconds on a steady clock since the DLL loaded, for timing stamps. It costs
 no frame (Utility.GetCurrentRealTime does). Never compare it with a value from
 another session or with GetCurrentRealTime.}

Function Kernel_TimeBegin(String asOp, Form akWho) Global Native
{Starts timing an order (asOp, e.g. "recruit") for akWho and logs that it started. Costs no frame.}

Function Kernel_TimeMark(String asOp, Form akWho, String asStep) Global Native
{Records the milliseconds since the last mark (or Begin) under asStep. Costs no frame.}

Function Kernel_TimeEnd(String asOp, Form akWho) Global Native
{Logs the order's total milliseconds and every step's. Costs no frame.}

; --- Module registry (plan 6.2, M-R) ---------------------------------------
; Which modules this install carries, from the FOMOD's marker files
; (SKSE/Plugins/SeverActions/InstallMode.<mode>.json and Modules/<id>.json),
; read at kPostLoad. Legacy or no install-mode marker: every module is
; installed and nothing here changes a gate, the UI or the guard (DR7). Ids are
; the manifest ids, bundles included.
Bool Function Module_IsUsable(String asModuleId) Global Native
{True when the module is Installed in this install (Legacy: every known id;
 Modular: iff its marker is present; hearth: iff hearth.json or
 SeversHearth.esp). False for an unknown id.}
String Function Module_State(String asModuleId) Global Native
{"Installed", "NotSelected", "ScriptMissing", "PresentNotSelected" or
 "Unknown" (an unknown id, or before kPostLoad). ScriptMissing and
 PresentNotSelected come from the session-start corroboration (Modular only).}
String Function Module_Name(String asModuleId) Global Native
{The module's display name ("" for an unknown id).}
String Function Module_Option(String asModuleId) Global Native
{The Modular installer option label to tell the player to re-tick ("" for an
 unknown id).}
Bool Function Module_IsModular() Global Native
{True when the Modular install-mode marker (and only it) is present.}
String[] Function Module_ListInstalled() Global Native
{The ids of every Installed module, in manifest order.}
Function Module_ReportBound(String[] asModuleIds) Global Native
{Init K2 reports the provider ids it found bound this session. Stored only (the
 corroboration probes the quest scripts itself); cleared on revert.}

; --- Migration ledger (plan 3.0 M-H, DR14) ---------------------------------
; Claim, then copy or re-derive, then MarkDone. Claims are per session (cleared
; on revert); done records persist in the 'MIGR' cosave record. A StorageUtil
; sentinel never gates a copy over live data by itself (see AdoptSentinel).
Bool Function Migration_TryClaim(String asName, Int aiVersion) Global Native
{The gate: true once per name per session, false when the migration is
 already done at aiVersion (or later) or already claimed this session, or
 when the name is empty / aiVersion < 1.}
Bool Function Migration_IsDone(String asName, Int aiVersion) Global Native
{True when the migration is recorded done at aiVersion or later.}
Function Migration_MarkDone(String asName, Int aiVersion) Global Native
{Record done at aiVersion (never lowers a later version) and release the
 claim.}
Bool Function Migration_AdoptSentinel(String asName, Int aiVersion, Bool abSentinelDone) Global Native
{Fold a pre-ledger StorageUtil "MigDone" sentinel in as an extra done signal;
 returns the effective done. A set sentinel with no ledger record is adopted
 (recorded done); a ledger record with an unset sentinel is logged loudly and
 stays done. Call before Migration_TryClaim. Empty name or aiVersion < 1: false.}

; --- Script access (plan 6.3, B-38) ----------------------------------------
; Declared properties of a script bound to quest 0x000D62, through the
; ScriptObjectAccess gate (never raw FindBoundObject: a class that failed to
; link answers it with garbage variables). A property whose type tag differs
; from the declared type is refused. A refused script reads as absent: IsBound
; false, Get* the default, Set* false. Callers take script and property names
; from the settings table (SettingsTable.h), never a literal.
Bool Function Script_IsBound(String asScript) Global Native
{True when asScript is bound to quest 0x000D62, its class linked cleanly and
 the object is live; false for an absent or refused script.}
Bool Function Script_GetBool(String asScript, String asProp, Bool abDefault) Global Native
{The declared Bool property's value, or abDefault when the script is refused,
 the property is not declared, or its type tag is not Bool.}
Int Function Script_GetInt(String asScript, String asProp, Int aiDefault) Global Native
{The declared Int property's value, or aiDefault on a refusal (as GetBool).}
Float Function Script_GetFloat(String asScript, String asProp, Float afDefault) Global Native
{The declared Float property's value, or afDefault on a refusal (as GetBool).}
String Function Script_GetString(String asScript, String asProp, String asDefault) Global Native
{The declared String property's value, or asDefault on a refusal (as GetBool).}
Bool Function Script_SetBool(String asScript, String asProp, Bool abValue) Global Native
{Write the declared Bool property; true when written, false on a refusal
 (script absent or refused, property not declared, type tag not Bool).}
Bool Function Script_SetInt(String asScript, String asProp, Int aiValue) Global Native
{Write the declared Int property; true when written, false on a refusal.}
Bool Function Script_SetFloat(String asScript, String asProp, Float afValue) Global Native
{Write the declared Float property; true when written, false on a refusal.}
Bool Function Script_SetString(String asScript, String asProp, String asValue) Global Native
{Write the declared String property; true when written, false on a refusal.}

; --- Settings Authority (plan 3.5 M-S, DR18) -------------------------------
; One per-save value per settings-table row (Native/data/settings_table.json),
; fed by every successful settings write: the settings handler (live and its
; load replay of the global file), Native_SettingsApply / Native_SettingsRecord
; and Settings_Set. A row with no value yet answers the table default: the DLL
; migrates it at session start from its legacy host property (through
; ScriptObjectAccess) or the global file, and retries a row whose host the gate
; refused at Init K2 (Module_ReportBound). The getters never migrate (they are
; callable from tasklets, TaskletAllowlist.h). Keys are the table's web keys.
Bool Function Settings_GetBool(String asKey) Global Native
{The row's per-save value; the table default while the row has none (a refused
 host script, a StorageUtil-hosted row before Init K1 seeds it). False, with a
 log warning, for a key the table does not know.}
Int Function Settings_GetInt(String asKey) Global Native
{As Settings_GetBool, for an Int row (0 for an unknown key).}
Float Function Settings_GetFloat(String asKey) Global Native
{As Settings_GetBool, for a Float row (0.0 for an unknown key).}
String Function Settings_GetString(String asKey) Global Native
{As Settings_GetBool, for a String row ("" for an unknown key).}
Function Settings_NoteLegacyWrite(String asKey, String asValue) Global Native
{Tell the Authority the value an MCM handler wrote to a K/M row's host
 property, as the handler's text ("true"/"false", "100", "1.5"). No script calls
 it since the MCM renderer writes through Native_SettingsApply; a call outside the
 MCM fails check 22c. A script's own write is Settings_Set.}
Function Settings_Set(String asKey, String asValue) Global Native
{A script's own per-save write (a one-shot migration, a derived value): the
 Authority row only, no StorageUtil key or global-file record (a player's choice
 goes through Native_SettingsApply / Native_SettingsRecord). The DLL syncs the
 row's legacy host property itself, since some UI still draws from it; the script
 never writes it (check 22c). A prompt-mirror row's mirror follows the feed.}
; The MCM row server (plan 3.0 M-D): SeverActions_MCM draws from
; Native/data/mcm_layout.json (compiled in as McmLayout.h) through these six.
String[] Function Mcm_Pages() Global Native
{"id|labelKey|variantOf" per MCM page, in page order. A variant page (the
 Enterprises debug harness) is listed too; the renderer picks between them.}
String[] Function Mcm_PageRows(String asPageId) Global Native
{One pipe payload per row of the page, in draw order; empty for an unknown page.
 Fields are SeverActions_MCM's ROW_* constants; decode with
 SeverActions_ModuleBase.VerbField, which handles empty fields.}
String[] Function Mcm_MenuOptions(String asListId) Global Native
{The entries of a compile-time menu list (a menu row's menuList); empty for an
 unknown id. A runtime-list menu carries menuSource and the renderer fills it.}
String Function Mcm_Contract(String asKey) Global Native
{One settings key's read/write contract as the tail of a row payload (ten
 fields, ROW_TIER..ROW_CLAMPRULE, re-based to 0); "" when the key is not a drawn
 setting row. For the other half of a clamped min/max pair, which need not be
 on the page.}
String[] Function Mcm_Sources() Global Native
{"id|size|fixed|perSlot|perEntry" per dynamic source. size = entry count when
 fixed, the cap when capped, 0 when unbounded. The renderer reads the cap here so
 it agrees with check 13 (f)'s ceiling report.}
String[] Function Mcm_ModuleRows() Global Native
{"id|option|state" per player-facing module (no support bundles), for the
 Modular-only Modules page: the installer option verbatim and Module_State's word.}

String[] Function Settings_PendingSeeds() Global Native
{K1: the StorageUtil-hosted rows this save has no value for yet, as
 "key|storageKey|type|holder" (holder "quest" = quest 0x000D62, "none" = None).
 Init reads each StorageUtil value and calls Settings_SeedFromStorageUtil.}
Bool Function Settings_SeedFromStorageUtil(String asKey, String asValue) Global Native
{Seed one StorageUtil-hosted row from its per-save copy, only when the row has
 no value and the global settings file has no record for the key (the file's
 replay wins), under the ledger claim "SettingsSeed:<key>". True when taken.}
String[] Function Settings_MirrorRows() Global Native
{The prompt-mirror rows (M-X) of every installed owner, as "key|storageKey|type"
 (a row whose mirror slot is its own seed source waits until settled). Init
 writes each StorageUtil key from the Authority at K1 and on every
 SeverActions_SettingsMirror event.}

; --- Stock & Trade depots --------------------------------------------------
; Per-hold trade stock: 9 depot chests + 9 fence caches in the never-loaded
; SeverActionsDepotCell; merchants and fences restock and sell real items from
; them at the weekly settle. NEVER Activate() a chest: the container menu CTDs
; against that cell (see StockDepots.h). Player access is the Property pane.
; Index 0-8 is the frozen hold order (Whiterun, Eastmarch, Haafingar, Rift,
; Reach, Hjaalmarch, Pale, Winterhold, Falkreath). Stolen goods sell only
; through the fence cache. No Papyrus caller today.
Int Function Depot_Count() Global Native
{Number of holds with depots (9).}
String Function Depot_HoldName(Int aiIndex) Global Native
{Display name for a depot index ("" out of range).}
ObjectReference Function Depot_GetChest(Int aiIndex, Bool abFence) Global Native
{The hold's depot chest (or fence cache) for native inventory ops only; never
 Activate() it. None out of range.}
Int Function Depot_Value(Int aiIndex, Bool abFence) Global Native
{Sellable value of the hold's stock (legit depots exclude stolen-flagged stacks).}
Int Function Depot_IndexForCrimeFaction(Int aiRuntimeFactionId) Global Native
{Hold index for a runtime crime-faction FormID, -1 if none.}

; ─── Travel ───────────────────────────────────────────────────────────────
Bool Function Travel_SetSpeedByActor(Actor akNPC, Int speed) Global Native
{Change an in-flight journey's speed by actor (works for pool-only journeys),
 re-banding its Traveler_NN alias so the unloaded pace follows. True if a live
 journey was found.}

Bool Function Travel_HasAlias(Int handle) Global Native
{True if the journey holds a Traveler_NN pool alias, whose package drives the unloaded
 leg. False = pool exhausted at Begin. The travel core adds its walk override either way;
 the other journeys (courier, Enterprises, kidnap) add theirs only when false.}

; ─── Ambient Actions (promote half) ───────────────────────────────────────
; See ai_docs/AMBIENT_ACTIONS.md. Pumped by SeverActions_Ambient
; (CheckAmbientAction + OnAmbientActionReady).

Int Function Native_AmbientAction_FireToLLM(Float hearingRadius, Float pairRadius, Int maxCandidates) Global Native
{Queue a scan of nearby non-follower NPCs and the sever_ambient_action_director
 dispatch. Returns 1 once queued, -1 when the custom-prompt API is unavailable. The
 outcome, no candidates included, arrives as SeverActions_AmbientActionReady
 (numArg = IntentKind: 0 none, 1 solo, 2 social). 0/0/0 = native defaults.}

Int Function Native_AmbientAction_GetReadyKind() Global Native
{IntentKind of the pending intent (0 none, 1 solo, 2 social) or 0 if none ready.}

Actor Function Native_AmbientAction_GetInitiator() Global Native
{The NPC who will take the action (None if no intent ready).}

Actor Function Native_AmbientAction_GetAddressee() Global Native
{The NPC the initiator announces to (social intents only; None otherwise).}

String Function Native_AmbientAction_GetActionName() Global Native
{Whitelisted action name, e.g. "TravelToPlace" (empty if none ready).}

String Function Native_AmbientAction_GetDestination() Global Native
{TravelToPlace only: the chosen place name.}

Actor Function Native_AmbientAction_GetTarget() Global Native
{Brawl opponent / give-buy-craft counterparty. None for travel/sit.}

String Function Native_AmbientAction_GetItemName() Global Native
{GiveItem / BuyItem / CookMeal / BrewPotion / CraftItem: the item or recipe name.}

Int Function Native_AmbientAction_GetQuantity() Global Native
{Item count, clamped 1..10 natively.}

Int Function Native_AmbientAction_GetGold() Global Native
{GiveGold amount / BuyItem price, clamped 1..500 natively.}

Bool Function Native_AmbientAction_GetWaitForPlayer() Global Native
{waitForPlayer flag for the travel intent.}

String Function Native_AmbientAction_GetAnnounceEventJson() Global Native
{Pre-built gamemaster_dialogue event JSON for a social intent's announce line
 (empty for solo), for SkyrimNetApi.RegisterEvent. Built in C++ so non-ASCII
 names survive.}

Function Native_AmbientAction_ClearReady() Global Native
{Clear the ready slot; also resets the social gate once it has resolved. Idempotent.}

Int Function Native_AmbientAction_PollGate(Actor akInitiator) Global Native
{Poll the active social gate: 0 pending (keep polling), 1 go (commit the action),
 2 blocked (addressee refused; do not act, memory written), 3 done
 (deferred/aborted/no gate).}

Function Native_AmbientAction_AbortGate(Actor akInitiator) Global Native
{Force-abort the ambient social gate (player interrupt / poll ceiling).}

String Function Native_BuildGMDialogueEventJson(String asSpeaker, String asTarget, String asTopic, String asDirection) Global Native
{UTF-8-safe gamemaster_dialogue event JSON (Papyrus string concat corrupts
 non-ASCII names). asDirection ("" = none) is appended to the topic, because
 SkyrimNet shows the LLM only speaker and topic.}

; ─── Named Travel Markers (ai_docs/NAMED_MARKERS.md) ──────────────────────
Int Function Marker_DropHere(Actor akPlacer, String asName) Global Native
{Place a force-persistent XMarkerHeading at the placer's position and facing,
 scoped to the current location (parent cell fallback), in the cosaved 'MRKR'
 store. "" auto-names "Spot N". Returns the marker id, or 0 (cap of 128, base
 missing, no scope).}

String Function Marker_GetName(Int aiId) Global Native
{The marker's user-facing name ("" = unknown id).}

Bool Function Marker_Rename(Int aiId, String asName) Global Native
{Rename a marker (names clamp to 64 chars; empty refused).}

Bool Function Marker_Delete(Int aiId) Global Native
{Remove the registry row AND disable+delete the placed marker ref.}

Int Function Marker_Count() Global Native
{How many named markers exist.}

String Function Marker_ListJson() Global Native
{JSON array of id/name/ref/loc/cell rows for UI and debugging. Names JSON-escaped.}

Bool Function Travel_ReleaseStaleAliasFor(Actor akActor) Global Native
{If the actor sits in a Traveler_NN pool alias with no live journey (a release
 that gave up), release it now (with retries and quest-bounce escalation) so
 follow or wait can take hold. True when a stale seat was found.}

ObjectReference Function Marker_PickRotationTarget(Actor akNpc, ObjectReference akAnchor) Global Native
{Room rotation: a pseudo-random named marker in the anchor's home (location
 scope, cell fallback), skipping any within 128u of the anchor. None = no other
 markers.}

Bool Function Travel_IsTravelingByActor(Actor akActor) Global Native
{True while the actor has a live journey (any non-terminal state, arrival wait
 included). Gates systems that would fight the travel package, e.g. furniture.}

; ─── The arrival wait (SeverActions_TravelCore) ─────────────────────────
Bool Function Travel_ArmWait(Int handle, Float waitUntilGameTime, Bool waitForPlayer, String placeLabel) Global Native
{Arm a wait on a journey Travel_Begin just returned: on arrival it enters the
 WAITING phase (status "waiting" on SeverActions_TravelComplete) until the player
 comes ("waitdone" via Travel_NotifySpokenTo), waitUntilGameTime passes
 ("waittimeout"; a self-errand's stay ends "stayended") or it is cancelled. The
 five legacy travel aliases pin the waiter. False when the handle is not live.}
Int Function Travel_AdoptWaiting(Actor akActor, ObjectReference akDest, Keyword akKeyword, Float waitUntilGameTime, Bool waitForPlayer, String placeLabel, Int pinAliasId) Global Native
{Adopt an actor already waiting somewhere as a walk-less waiting journey (the
 migration of a legacy slot in its waiting phase). pinAliasId = the legacy alias
 (13..17) holding them, kept as their pin. Returns the handle, 0 when refused.}
Bool Function Travel_HasAliasByActor(Actor akActor) Global Native
{Actor-keyed Travel_HasAlias: the live journey holds a Traveler_NN pool alias.}
Bool Function Travel_SlotHasLiveOwner(Int slot) Global Native
{True when a live journey owns Traveler pool slot 0..23 now. The force-clear
 guard: the same actor's newer journey (a re-route) can hold the seat a cancel
 just freed, so the seated actor alone cannot say whether to empty it.}
Bool Function Travel_NotifySpokenTo(Actor akActor) Global Native
{The player reached a waiting traveler (spoke, or the greet line played): the
 wait ends "waitdone" on the next tick. False when no wait is live.}
Int Function Travel_GetPhaseByActor(Actor akActor) Global Native
{0 = no live journey, 1 = on the road, 2 = waiting at the destination.}
Actor[] Function Travel_GetWaitingActors() Global Native
{Every actor in a live arrival wait (the load-time sandbox re-apply).}
Actor[] Function Travel_GetOrderedJourneyActors() Global Native
{Every actor on a player-ordered journey (armed with a wait), on the road or
 waiting (the MCM's journey list).}
String Function Travel_GetPlaceLabelByActor(Actor akActor) Global Native
{The place label of the actor's live journey ("" when none).}
Bool Function Travel_SharesDestination(Actor akA, Actor akB) Global Native
{True when both are on a live journey, on the road or waiting, to the same place.}

; ─── TravelToPlace's group order (TravelGroup.h; the card in MagelightTravelPromptBridge.h) ───
Actor[] Function Travel_ResolveGroup(Actor akSpeaker, String asNames) Global Native
{The people asNames (the LLM's comma-separated list) means within 2500 units of akSpeaker, in list order and at
 most 16, who pass TravelToPlace's own eligibility rules; the speaker, the player and repeats are left out.}
Actor[] Function Travel_KeepEligible(Actor[] akActors) Global Native
{The living ones of akActors that TravelToPlace's eligibility rules still let go, in order.}
Bool Function Magelight_OpenTravelPromptGroup(Actor akLead, Actor[] akOthers, String asNamedPlace, Int aiTimeoutMs) Global Native
{Magelight_OpenTravelPrompt for a group: one card naming akLead and akOthers. A confirm fires
 SeverActions_TravelPromptResult for akLead alone; the caller keeps who goes with them.}

; ─── WaitForPlayerHere / ResumeFollowing's group order (CompanionGroup.h) ───
Actor[] Function Follow_ResolveGroup(Actor akSpeaker, String asNames, Bool abWait) Global Native
{The others asNames means within 2500 units of akSpeaker (list order, at most 16) who pass WaitForPlayerHere's
 (abWait) or ResumeFollowing's eligibility rules, the speaker, the player and repeats left out; a wait passes anyone
 SA already parks, the safe-interior relax flag being the caller's to read.}

; ─── Item lists: one trade or hand-over carrying several items, each optionally for someone else (ItemList.h) ───
String Function ItemList_Plan(Actor akOwner, Actor akDefaultRecipient, String asList, Int aiDefaultCount, Int aiTotalGold, Bool abHandOver, Bool abCapToStock) Global Native
{The plan for an item action's list (ItemList.h has the rules), as JSON for the Json_* natives: "lines"
 (n, name, toName, own, gold, share), "missing" (English), "ok", "summary". abHandOver: akOwner hands the
 items over (Buy/Sell/Give); abCapToStock: cut a short line to stock instead of making the plan not ok.}
Form[] Function ItemList_Items(String asPlan) Global Native
{The plan's items, one per line in order.}
Actor[] Function ItemList_Recipients(String asPlan) Global Native
{The plan's recipients, one per line in order.}
String Function ItemList_Shortfall(Actor akSeller, String asPlan) Global Native
{What akSeller no longer has of a trade plan's lines, in English; "" when every line is still in stock.}
Int Function ItemList_HandOver(Actor akOwner, Actor akTo, Form akItem, Int aiCount, Bool abShopStock) Global Native
{Moves up to aiCount of akItem from akOwner (and, with abShopStock, their merchant chest) to akTo in one
 step and returns how many moved; the player's plain copies go before any they enchanted or renamed.}
String Function ItemList_Drop(Actor akActor, String asList, Int aiDefaultCount) Global Native
{Drops at akActor's feet what asList names (items by name, and the words weapons, shield and armor; ItemDrop.h)
 and answers JSON: "dropped" (what landed, in English), "count", "missing" (what was not there or was kept).}
Bool Function Magelight_OpenTradePromptBasket(Actor akCounterparty, Int aiGold, String asCounterpartyName, String asPlan, Bool abPlayerBuys, Int aiTimeoutMs) Global Native
{Magelight_OpenTradePrompt for an ItemList plan: one line for the buyer alone is the plain card, anything else
 lists every line with its recipient and the one total. False when the card cannot open (the caller falls back).}

; ─── The travel core's journey record (cosaved in TRVL; outlives the journey's entry until its teardown) ───
; Keys: "handle", "wasFollower", "sbxOwned" (Int) and "sandbox" (Form). A field the record does not hold means an
; older build began the journey: read its StorageUtil key.
Bool Function Travel_JourneySetInt(Actor akActor, String asKey, Int aiValue) Global Native
{Record an Int field of the actor's journey record. False for a key that is not an Int field.}
Int Function Travel_JourneyGetInt(Actor akActor, String asKey, Int aiMissing) Global Native
{The Int field of the actor's journey record, aiMissing when the record does not hold it.}
Bool Function Travel_JourneySetForm(Actor akActor, String asKey, Form akValue) Global Native
{Record a Form field of the actor's journey record (None included). False for a key that is not a Form field.}
Form Function Travel_JourneyGetForm(Actor akActor, String asKey) Global Native
{The Form field of the actor's journey record, None when it holds None or nothing.}
Function Travel_JourneyUnset(Actor akActor, String asKey) Global Native
{Forget one field of the actor's journey record, or the whole record when asKey is "".}

Int Function Craft_CancelByActor(Actor akActor) Global Native
{Cancel every live crafting session for this actor (travel-start disengage);
 returns how many. TermCancelled still fires, so the Papyrus cleanup runs.}

Form Function Craft_ClosestDish(String asName) Global Native
{CookMeal's fallback after FindCookingRecipe: the one dish whose name shares the
 most words with asName, or None when no dish clearly wins.}

String Function Craft_SuggestDishes(String asName, Int aiCount) Global Native
{Up to aiCount (at most 10) real dish names nearest asName, joined with ", ".}

Potion Function Craft_ClosestPotion(String asName) Global Native
{BrewPotion's fallback after FindPotion: the one potion whose name shares the
 most words with asName, or None when no potion clearly wins.}

String Function Craft_SuggestPotions(String asName, Int aiCount) Global Native
{Up to aiCount (at most 10) real potion names nearest asName, joined with ", ".}

Form Function Craft_FindClothing(String asName) Global Native
{The plain clothing a tailor can make by this name (exact name first, then the
 nearest), or None.}

Bool Function Venture_SyncPremisesFromWork(Actor akActor, ObjectReference akMarker) Global Native
{The only premises writer: the owned-property cell holding the retainer's work
 marker becomes the premises; any other spot (or None = work cleared) detaches
 it. No-op for non-retainers.}

Bool Function Magelight_IsMenuOpen() Global Native
{True while the SeverActions config view is open. It is not engine menu mode
 (Utility.IsInMenuMode() stays false with pause-on-open off), so input handlers
 must gate on this.}

; == The Imperial Final Audit ==================================================

String Function Venture_Audit_State() Global Native
{Audit state token: "" (dormant), "casebuilding", "approaching", "demanding",
 "paid", "refused", or "dead". Mirrors the tax_audit_state decorator.}

Int Function Venture_Audit_Demand() Global Native
{The gold demanded: 40% of the purse the player carried when the case opened,
 clamped to Int.}

Bool Function Venture_Audit_IsCollector(Actor akActor) Global Native
{True for the Treasury's three collectors (gates the follow-refusal guards;
 mirrors the is_tax_collector decorator).}

Bool Function Venture_IsActiveRetainer(Actor akActor) Global Native
{True for a retainer still in service (not deserted or hostile), unlike
 Venture_IsRetainer, which counts any record. Gates HireRetainer and AssignWork's
 assign-retainer popup; the RetainerPersist sweep frees a seated alias on false.}

; ── Combat-gear yield ─────────────────────────────────────────────────────────

Bool Function Native_Outfit_RecordExternalChange(Actor akActor, Form akItem, Bool abIsUnequip) Global Native
{Record an external outfit change for burst detection and classify it for the
 combat-gear yield (a pure helm/shield-slot unequip?). Pass UNEQUIPS only: every
 call counts toward the 3-in-500 ms burst latch, and the alias notes equip
 intrusions itself. True while burst-strip suppression is active. Replaces
 Native_Outfit_RecordExternalUnequip.}

Function Native_Outfit_RecordIntrusionEquip(Actor akActor, Form akItem) Global Native
{Note armor put on outside the active slot preset (the OutfitAlias's intrusion
 equip), for Native_Outfit_ResolveBurst to weigh against the burst's unequips.
 A Devious Device or a blacklisted piece is not counted.}

Int Function Native_Outfit_ResolveBurst(Actor akActor) Global Native
{What a latched burst was, decided once per latch: 1 = a strip, or a fight with
 another mod that enforces an outfit (yield); 2 = a re-dress (re-apply the
 preset; the latch is dropped); 3 = no latch (also when the active preset is
 still worn in full). Never 0: an older DLL without it reads 0, so fall back to
 Native_Outfit_IsBurstSuppressed.}

Int Function Native_Outfit_UndressWeapons(Actor akActor) Global Native
{Undress: takes the weapon out of each hand and the arrows or bolts off, recording
 each copy; the outfit settle keeps them off (a fight aside) until
 Native_Outfit_DressWeapons. Returns how many came off.}

Int Function Native_Outfit_DressWeapons(Actor akActor) Global Native
{Dress: puts back the copies Native_Outfit_UndressWeapons took off, each in its
 hand, and ends the hold. Returns how many went on.}

Bool Function Native_Outfit_HasUndressWeapons(Actor akActor) Global Native
{True while an Undress holds the actor's weapons or ammo off.}

Bool Function Native_Outfit_ShouldYieldCombatGear(Actor akActor) Global Native
{True when outfit enforcement should yield this debounce round: the yield
 setting is on, the actor is out of combat, and the settled burst was only
 helm/shield unequips (a mod such as FollowerLivePackage taking gear off between
 fights). Consumes the burst's classification: ask once per debounce.}

Bool Function Native_Outfit_IsSystemEnabled() Global Native
{The outfit system master switch (key outfitSystemEnabled). False = SeverActions
 dresses nobody, and every enforcement path must early-out on it. The Papyrus face
 of the atomic the decorator and SituationMonitor read.}

Bool Function Venture_Audit_Collect() Global Native
{Atomically latch the audit PAID and send the detail home. Call it first and
 take the gold only on true; false = not demanding, or another call won.}

Bool Function Venture_Audit_Refuse() Global Native
{Latch the audit REFUSED (terminal); Papyrus starts the fight. False unless the
 audit was demanding.}

Actor Function Venture_Audit_Collector(Int aiIndex) Global Native
{The placed collector ref: 0 = Legate Cassius, 1 = Livia, 2 = Drusilla. None if
 it cannot be resolved from SeverActions.esp.}

Function Native_SettingsRecord(String asPage, String asKey, String asValue) Global Native
{Record a value into the global settings file under the settings handler's
 page/key (feeding the Authority too). The file is replayed on load and wins, so
 a property write without this reverts on the next load. Native_SettingsApply
 includes it.}
String Function Native_SettingsGetValue(String asKey, String asDefault) Global Native
{The global settings file's value for asKey, or asDefault when it has no record.
 Lets a load-time restore of a per-save copy defer to the file (which the replay
 applies and which always wins), in either run order.}
Function Native_ClearSAFollowOwnership(Actor akActor) Global Native
{Release SA's claim on this follower (clears hasFollowPkg and isSandboxing in
 the cosave). hasFollowPkg must be false for track-only followers: CellCatchup
 and FollowDriftMonitor use it to drag an actor through doors and re-assert
 follow. Papyrus decides track-only; this applies it.}

Bool Function Native_IsNFFManaged(Actor akActor) Global Native
{True when NFF holds this actor in a running alias of the vanilla DialogueFollower
 quest (0x0750BA, which NFF overrides), i.e. NFF owns them. Factions cannot tell:
 NFF stamps the vanilla CurrentFollowerFaction our own follower tests read.
 Always false without NFF.}

Int[] Function Follower_DialogueFollowerAliasIds(Actor akActor) Global Native
{The alias IDs (Quest.GetAlias) the actor fills in the vanilla DialogueFollower quest
 (0x0750BA), running or not; empty when none.}

Int Function Follower_RepairCurrentFollowerFaction(Actor akExclude) Global Native
{Puts CurrentFollowerFaction (rank 0) back on every living roster follower but akExclude
 who lacks it, and returns how many it repaired.}

Int Function Follower_RecruitTrack(Actor akActor, Faction akSAFaction, Float afGameTimeSec) Global Native
{A recruit's own bookkeeping in one call: marks the roster row a follower, stamps the interaction
 time, adds akSAFaction and the bard-audience exclusion. Returns 1 on their first recruit.}

Bool Function Follower_RecruitAI(Actor akActor) Global Native
{SeverActions mode's recruit AI in one call: Confidence 3, Aggression 1, Assistance 2 where lower
 (not for the coward style), CurrentFollowerFaction rank 0, DismissedFollowerFaction off. True for
 a coward, whose values it left alone. Take the dismiss's undo snapshot (Aggression, Confidence) first.}

Bool Function Native_WasEverFollower(Actor akActor) Global Native
{True iff the actor is or ever was a registered companion (roster flag or the
 sticky FLWD everFollower bit). False for rows made only by travel, forced
 combat, casual follow or a home/work spot. The returning-vs-first-recruit test;
 Native_HasFollowerData is not.}

Int Function Sched_AliasIndexIn(Actor akActor, Quest akQuest) Global Native
{The alias ID akActor is seated in for akQuest, from the engine's own record,
 or -1. Lets the schedule pools reclaim a seat whose recorded index was lost
 (EmptySchedAlias releases by index) without a Papyrus alias scan. Read-only.}

Bool Function Native_IsNFFInstalled() Global Native
{TRUE when nwsFollowerFramework.esp is in the load order.}

; == Follower ownership - the single source of truth =========================
; 0 None | 1 SeverActions | 2 NFF | 3 DLC (Serana) | 4 CustomAI | 5 Vanilla
Int Function Native_GetFollowerOwner(Actor akActor) Global Native
{Who owns this follower's AI, computed fresh from every signal (NFF alias seat,
 Serana, custom-AI keyword / NFF ignore token / curated list, our store flags,
 CurrentFollowerFaction). A framework's claim outranks our own flags, which go
 stale. Ask this instead of re-deriving ownership from single flags.}

String Function Native_GetFollowerOwnerName(Actor akActor) Global Native
{Native_GetFollowerOwner's verdict as a token for logs: "None", "SeverActions",
 "NFF", "DLC", "CustomAI", "Vanilla".}

Bool Function Native_IsTrackOnlyFollower(Actor akActor) Global Native
{The track-only safety gate (plan 3.1 C): true when NFF (2), the DLC (3) or a
 custom AI (4) drives this actor, so SA must never apply its own packages. Every
 gate reads this, never a FollowerManager cast (None without the Followers
 module, which would read false). Ownership only: Tracking mode is not folded in (home, work and schedule fills
 stay live under it, D45); the follow / wait sites read
 SeverActions_ModuleBase.IsFollowHandsOff (this OR the mode).}

Int Function Follow_HeldState(Actor akActor, Faction akWaitingFaction, Faction akActiveFaction) Global Native
{What SA holds on akActor that a wait or follow tears down, plus the follow verdicts, as one bitmask (SeverActions_Follow's
 HELD_* properties). HELD_VALID is set on every answer, so 0 (an older DLL) or -1 (None) means unknown. The factions
 are the Follow script's waiting and actively-following fills.}

Actor[] Function Native_ScanPlayerCellFollowerCandidates(Faction akOurFaction) Global Native
{Native_ScanPlayerCellForLiveActors, cut to the actors FollowerManager's load scans can act on: a member of
 akOurFaction, of CurrentFollowerFaction or of Serana's faction, or a holder of the custom-AI keyword.}

Int Function Native_HydrateFollowerSystem_RebuildOpinions() Global Native
{Only the FollowerSystemHydrator's opinions pass: rebuild every rostered
 follower's companionOpinions string from the pair store. For mid-session
 callers (recruit, NFF adopt batch, an inter-follower assessment reply);
 Native_HydrateFollowerSystem_Run is load-only, since it also re-applies essential
 and combat-style values that would stomp a brawl's or yield's temporary ones.
 Returns the number rebuilt.}

String Function Camp_ConsentTally(Actor akActor) Global Native
{"have/needed" for a leaderless camp's consent roll (e.g. "2/3"), or "" when the
 camp has a living chief, has sworn, or the actor is in no camp.}

; ── Schedule tick pre-filter (ScheduleTickFilter.h) ──────────────────────────
; Return only the actors the 30s FollowerManager schedule pass must touch. The
; filter never decides anything: it can only prove "nothing to do" and omit, so
; anything it cannot see is returned and the Papyrus reconcile runs with every
; guard. One bounded exception: a block the reconcile already noted (see
; Sched_GetTransitionDue). Results are sorted by FormID so the caller's chunk
; cursor is stable.

Actor[] Function Sched_GetTransitionDue(Float afGameHour, Float afWorkStart, Float afWorkEnd, Float afPlayStart, Float afPlayEnd) Global Native
{Every NPC due this pass: a home/work/relax transition (a relax-only NPC included), a registered follower still
 holding a schedule alias or a guard seat, an on-shift guard due its reinforce, an orphaned alias hold, a held NPC in
 a hold the schedule yields to (Sched_HoldYield), or a guard seat held outside work hours. An NPC with no schedule
 alias and no guard seat whose block the reconcile already noted
 (Sched_NoteHold: a journey, a follow, a wait, a teammate, a framework seat, a yield that is not an arrest's) is left
 out while what _SchedHoldBlock reads is unchanged, and is returned again within ten passes. The caller passes the
 four schedule window rows it reads with Settings_GetFloat; per-NPC work-hour overrides are read natively, as
 DetermineScheduleTypeFor applies them. Alias system only (Route B keys on KEY_LAST_SCHEDULED_TYPE): gate on
 SchedSystemActive().}

Actor[] Function Sched_GetSceneSuspendMismatched() Global Native
{Homed, 3D-loaded NPCs whose live scene state disagrees with the cosaved
 home-scene-suspend flag (all CheckSceneSuspendedHomes can act on; usually
 empty). Flagged actors whose home was cleared are included, so a suspend can
 always be undone.}

; The schedule's other natives, not filters: Sched_HoldYield, Sched_GetAssignedRows and Sched_GetHomedRoster
; (ScheduleTickFilter.h), Sched_NoteHold (HomeSandboxVerifier.h), the home anchor natives (PackageManager.cpp).

Int Function Sched_EnsureHomeAnchor(Actor akActor, ObjectReference akSavedMarker) Global Native
{The schedule's home anchor check: links akActor under SeverActions_HomeAnchorKW to akSavedMarker (may be None), else
 to her tracked marker, over any other link; with neither, a link that is no home marker is cleared. 0 in place (or no
 keyword on this ESP), 1 re-linked, -1 no usable marker or refused; 2 and -2 as 0 and -1 with akSavedMarker lost.}

Bool Function Sched_HomeMarkerLost(Actor akActor, ObjectReference akSavedMarker) Global Native
{Whether akSavedMarker can no longer be akActor's home marker: deleted, not a placed XMarker, or held by another
 NPC's row. False for None, with no keyword on this ESP, and on an older DLL.}

ObjectReference Function Sched_GetHomeAnchor(Actor akActor) Global Native
{The home marker akActor's tracked link names, None when there is none or it is not usable (also on an older DLL).}

Int Function LinkedRef_Probe(Actor akActor, ObjectReference akTarget, Keyword akKeyword) Global Native
; True while akActor's tracked link under akKeyword is an actor (a steward visit). Compared by address,
; so a freed target is never handed to the VM.
Bool Function LinkedRef_HeldByActor(Actor akActor, Keyword akKeyword) Global Native
{akActor's link under akKeyword, judged by address so a script is never handed its target: 1 none, 2 akTarget,
 0 another target (also on an older DLL).}

Int Function Sched_HoldYield(Actor akActor) Global Native
{Which other hold the schedule gives way to: 0 none, 1 crafting (CrafterAlias 3 or CrafterApproachAlias 6 of quest
 0x000D62), 2 a spell cast (SpellCastCaster aliases 124-127), 3 a Levy patrol (quest 0x16AC46), 4 Walk With Me leads
 them, 5 a SexLab or OStim scene, 6 an arrest's prisoner in custody, 7 an arrest's guard on task, 8 the owner of a
 persuasion window, 9 another mod holds them (ExternalHold.h, whatever it runs). The schedule's aliases (101) would
 beat 1-5; its fallback overrides (100-110) would beat or tie 6-8, since any override beats every alias. Read-only.}

Int Function Sched_NoteHold(Actor akActor, Int aiReason) Global Native
{Records why the schedule holds nothing on akActor (FollowerManager's SCHED_HOLD_* codes; 0 drops the note) for the
 Assigned NPCs card and for Sched_GetTransitionDue, which leaves a noted block out. The DLL reads what
 _SchedHoldBlock reads at this call and keeps it only if it still shows the block, so note once the caller's own
 changes to her are done. Returns the previous code (0 when none). Not saved: cleared on revert.}

Function Sched_ReportHandoff(Actor akActor, Int aiType, String asOutcome) Global Native
{Schedule verifier handoff boundary. Only committed changes start a new recovery budget.}

Actor[] Function Sched_GetAssignedRows() Global Native
{Every living actor whose row holds a home, a work spot or a relax spot, follower or not, sorted by FormID.}

Actor[] Function Sched_GetHomedRoster(Bool abLoadedOnly) Global Native
{The actors with a home who are in memory and not deleted (the dead included), sorted by FormID; with abLoadedOnly,
 only those whose 3D is loaded. Empty when there are none.}

Int Function Sched_BlockInputs(Actor akActor) Global Native
{What FollowerManager._SchedHoldBlock reads on akActor, in one call: 1 (always set, so 0 is None or an older DLL), 2 a
 live journey, 4 the guard of a live arrest, 8 a member of SeverActions_ActivelyFollowing, 16 a player teammate, 32 an
 NFF seat, 64 x (WaitingForPlayer + 1) and 512 x Sched_HoldYield. Decode by division (FollowerManager's BLOCKIN_*).}

Actor[] Function Sched_SleepersToRouse(Actor[] akSleepers) Global Native
{Of the home sleepers given, the ones ProcessHomeSleep must act on inside the sleep window: dead, a registered follower
 again, a player teammate, or no longer using furniture (FurnitureLib.IsUsing). The deleted are left out.}

; --- Intimacy gates ----------------------------------------------------------
; Main tracks no intimate history (that is the NSFW sibling's
; SexualHistoryStore); these gates back the 0046 consent section and the
; persona/trade decorators.

Function Native_IntimateHistory_SetEnabled(Bool abEnabled) Global Native
{Live-apply the intimacy master toggle to the native gate; records nothing. The
 settings handler (and so the MCM row) applies it itself.}

Function Native_IntimateHistory_SetGenderGate(Int aiGate) Global Native
{Live-apply the surfacing gender gate (0 everyone, 1 women only, 2 men only);
 records nothing, as SetEnabled.}

String Function Native_ClosestInventoryNames(Actor akActor, String asQuery, Int aiMaxCount) Global Native
{Comma-joined names of akActor's items that fuzzy-match asQuery, best first, at
 most aiMaxCount ("" for none). The BuyItem/SellItem failure event tells the LLM
 what the seller carries, since on localized games it often names the English item.}

; ── Debt confirm prompt (non-pausing overlay) ───────────────────────────────
; Replaces a SkyMessage modal, which does not render while the dialogue menu is
; up. The choice returns as the SeverActions_DebtChoice ModEvent (strArg =
; accept|deny|denySilent, numArg = amount, sender = the NPC counterparty).

Bool Function Magelight_OpenDebtPrompt(Actor akCounterparty, Int aiAmount, String asReason, Int aiDueDays, Int aiCreditLimit, Bool abPlayerIsCreditor, Int aiTimeoutMs) Global Native
; The same card for CreateRecurringDebt / ForgiveDebt / AddToDebt: asMode =
; recurring|forgive|add (anything else = the CreateDebt card). aiDays = interval
; (recurring) else 0; aiCurrentAmount = the total before the charge (add) else 0.
; Same DebtChoice event; the caller remembers which operation it opened.
Bool Function Magelight_OpenDebtPromptMode(Actor akCounterparty, String asMode, Int aiAmount, String asReason, Int aiDays, Int aiCreditLimit, Int aiCurrentAmount, Bool abPlayerIsCreditor, Int aiTimeoutMs) Global Native
Function Magelight_CloseDebtPrompt() Global Native
Bool Function Magelight_IsDebtPromptOpen() Global Native
Bool Function Magelight_IsDebtPromptAvailable() Global Native

; The "wants to tag along" card for an NPC's own StartFollowing (setting followersTagAlongAsk). Returns 0 = follow
; now (the setting is off, or VR immersive mode), 1 = asked (SeverActions_TagAlongChoice follows: strArg
; accept|deny|denySilent, sender = the NPC), 2 = could not ask (no card can open now): no follow.
Int Function Magelight_OpenTagAlongPrompt(Actor akNpc, Int aiTimeoutMs) Global Native
; Whether the player's trespass woke the actor or they noticed it (TrespassMonitor): SeverActions_Arrest holds them on
; the player with its own package override until the trespass ends. Still true for 10 s after it ends. False on an older DLL.
Bool Function Trespass_HoldsUp(Actor akActor) Global Native

; ── Bio Blocks: MCM apply / faction-rule surface (for VR) ───────────────────
; SeverActions' own MCM natives, not a public API: they may change in any release.
; Another mod uses the frozen BioApi_* functions below (API/BIO_BLOCKS_API.md).
; Authoring stays in the UI/JSON; these apply existing blocks to the crosshair
; target and manage faction rules. Titles[] and Ids[] are parallel arrays.
String[] Function Native_BioBlock_TabList() Global Native
String[] Function Native_BioBlock_BlockTitlesInTab(String tab) Global Native
Int[] Function Native_BioBlock_BlockIdsInTab(String tab) Global Native
Bool Function Native_BioBlock_Apply(Actor akActor, Int blockId) Global Native
Bool Function Native_BioBlock_Unapply(Actor akActor, Int blockId) Global Native
String[] Function Native_BioBlock_AssignedTitles(Actor akActor) Global Native
Int[] Function Native_BioBlock_AssignedIds(Actor akActor) Global Native
String[] Function Native_BioBlock_TargetFactionNames(Actor akActor) Global Native
Bool Function Native_BioBlock_GrantTargetFaction(Actor akActor, Int factionIndex, Int blockId) Global Native
String[] Function Native_BioBlock_FactionRuleNames() Global Native
Bool Function Native_BioBlock_RemoveFactionRule(Int index) Global Native

; ── Bio Blocks PUBLIC API (v1; v2 added ListApplied and the SeverActions_BioBlockChanged ModEvent; v3 one-block tabs;
; v4 ListBlocks, GetContent and keys on SeverActions' shipped blocks) ──
; For other mods. Frozen: these signatures never change and are never removed (fomod/public_api.json).
; A block is named by KEY, "<author>.<mod>:<local>" in a-z 0-9 _ - (the local part may use dots too), e.g.
; "jdoe.grumpyguards:grumpy"; "severause.severactions:*" is reserved.
; Recipe, rules and caveats: Data/SKSE/Plugins/SeverActions/API/BIO_BLOCKS_API.md.
; The API version: 4. An older SeverActions has no such native (the call fails and returns 0).
Int Function BioApi_Version() Global Native
; Create or update the keyed block; call it on every load (an unchanged call writes nothing). Title and content are
; the provider's; asTab applies only when the block is created. False when refused (a malformed or reserved key, an
; empty title, a '{' in the title or content) or when the player deleted this block.
Bool Function BioApi_Define(String asKey, String asTitle, String asContent, String asTab) Global Native
; True while a block with this key is in the player's library.
Bool Function BioApi_Exists(String asKey) Global Native
; Apply the keyed block to an NPC; already applied is True, an unknown or deleted key False. In a one-block tab (v3)
; it replaces the NPC's other blocks of that tab, already applied or not. Apply ONCE, on your own event, never on
; every load: the player may remove it from that NPC.
Bool Function BioApi_Apply(Actor akActor, String asKey) Global Native
; Remove the keyed block from an NPC in this save; False when it was not applied in it. An every-save one stays.
Bool Function BioApi_Unapply(Actor akActor, String asKey) Global Native
; True when the keyed block is applied to this NPC, in this save or every save (a faction grant does not count).
Bool Function BioApi_IsApplied(Actor akActor, String asKey) Global Native
; v2. Every block the NPC's bio shows (v3: one per one-block tab), one TAB-separated record each (split with
; StringUtil.Split(s, "\t")): "direct" or "faction", the tab, the title, then the key, absent for the player's own
; block. Faction-rule blocks are matched now.
String[] Function BioApi_ListApplied(Actor akActor) Global Native
; v3. Mark a tab one-block: a bio shows at most one block of it, Apply replaces the one the NPC had, and a faction
; rule grants one. Call it on every load after the Define that creates the tab. False when the tab does not exist or
; the player set it by hand.
Bool Function BioApi_SetTabExclusive(String asTab, Bool abExclusive) Global Native
; v3. True when the tab is one-block.
Bool Function BioApi_IsTabExclusive(String asTab) Global Native
; v4. Every block a mod can apply (each with a key: other mods' and SeverActions' shipped ones, never the player's
; own), one TAB-separated record each: "intimate" or "general" (from the tab's name), the tab, the title, the key.
; abIncludeIntimate False leaves the intimate ones out.
String[] Function BioApi_ListBlocks(Bool abIncludeIntimate) Global Native
; v4. The keyed block's text as the bio shows it, "" when the key names no block.
String Function BioApi_GetContent(String asKey) Global Native

; Custom-AI override: classify an NPC as a normal follower even when the curated
; custom-AI list matches them. Cosaved in 'CAIO', so the owner verdict is right
; from kPostLoadGame; FollowerManager mirrors changes into its StorageUtil list
; and pushes back any listed actor the record lacks on every load.
Function Native_SetCustomAIOverride(Actor akActor, Bool abForceNormal) Global Native
Bool Function Native_HasCustomAIOverride(Actor akActor) Global Native
; Init K1's one-time seed of 'CAIO' from the StorageUtil list, add only, under the
; migration claim "CustomAIOverrideSeed". True when the actor was not in it yet.
Bool Function CustomAI_SeedOverride(Actor akActor) Global Native
; True when a custom-AI follower shows a positive dismiss signal (vanilla
; DismissedFollowerFaction, WaitingForPlayer = -1, or any *dismiss*-named
; faction), as opposed to a transient behaviour flip. Both untrack paths use it.
Bool Function Native_IsCustomFollowerDismissed(Actor akActor) Global Native

; Actors currently wearing a slot preset (the slot registry, replacing the
; legacy lock registry).
Actor[] Function Native_OutfitSlot_GetActorsWithActivePreset() Global Native

; Hold the active slot preset after an ad-hoc per-item change (Equip/
; UnequipMultipleItems). It stays active, its pieces stay on and every teardown
; still reclaims its catalog copies, but nothing re-applies it (the OutfitAlias,
; the 3D-load re-equip) until the next apply, clear or GetDressed re-apply.
; False when there is no active slot preset.
Bool Function Native_OutfitSlot_HoldActivePreset(Actor akActor) Global Native

; True while the active slot preset is held. An older DLL leaves it unbound,
; which reads False (enforce).
Bool Function Native_OutfitSlot_IsActivePresetHeld(Actor akActor) Global Native

; The spell facts (SpellFactsCore): one reading for teaching, learning, the pages
; and the prompts. The required skill is the higher of the spell's vanilla
; casting perk tier and its effects' highest minimum skill (0..100); the tier is
; 0 Novice .. 4 Master; the school is "Destruction" and so on, or "" for none.
; An older DLL leaves them unbound: 0, 0, "" and False.
Int Function Spell_GetRequiredSkill(Spell akSpell) Global Native
Int Function Spell_GetTier(Spell akSpell) Global Native
String Function Spell_GetSchool(Spell akSpell) Global Native
; True for a power, an ability or a disease: never taught or learned.
Bool Function Spell_IsUnteachable(Spell akSpell) Global Native
; True when the spell can do nothing cast at a dead actor (SpellFactsCore::NothingForTheDead): CastSpell
; refuses it on a corpse. An older DLL reads False, so nothing is refused.
Bool Function Spell_NothingForTheDead(Spell akSpell) Global Native

; The learning rule (SpellLearnCore). Reach: 0 within the learner's skill, 1 a
; stretch (up to 25 below the requirement), 2 far beyond them (they may still
; try). The lesson's failure chance 0..95 counts the teacher's own skill (None:
; a tome) and the difficulty setting. An older DLL reads 0 for both.
Int Function Spell_GetReach(Actor akLearner, Spell akSpell) Global Native
Int Function Spell_LessonFailChance(Actor akLearner, Spell akSpell, Actor akTeacher, Float afDifficultyMult) Global Native
; A spell learned from beyond the learner's skill is unstable (an NPC only).
Function Spell_MarkUnstable(Actor akActor, Spell akSpell) Global Native
; 0 stable; -1 it was unstable and the caster has now mastered it; otherwise the
; chance (0..60) that casting it misfires, scaled by afDifficultyMult (0 = never).
Int Function Spell_MisfireChance(Actor akActor, Spell akSpell, Float afDifficultyMult) Global Native
; A cast of an unstable spell went right: True when practice settled it.
Bool Function Spell_NotePractice(Actor akActor, Spell akSpell) Global Native
; The tier a lesson's mishap plays out at: the spell's own, one harsher on a
; stretch or beyond (capped at Master).
Int Function Spell_GetMishapTier(Actor akLearner, Spell akSpell) Global Native

; Studying a spell tome (an NPC reads a tome they carry over game hours of quiet
; reading; SpellLearnStore). FindTomeOnActor: the carried tome whose spell or
; title best matches the name, or None. StartStudy: the hours it needs, or -1
; (not a tome, a power, known already, the player, not carried). StudyDue: one
; student whose reading is done, or None (call until None). StudyHoursLeft: -1
; when they study nothing.
Book Function Spell_FindTomeOnActor(Actor akActor, String asName) Global Native
Int Function Spell_StartStudy(Actor akActor, Book akTome) Global Native
Actor Function Spell_StudyDue() Global Native
Book Function Spell_StudyBook(Actor akActor) Global Native
Float Function Spell_StudyHoursLeft(Actor akActor) Global Native
Function Spell_EndStudy(Actor akActor) Global Native
Int Function Spell_StudyCount() Global Native
; The actor's carried tomes changed (the sever_spell_tomes decorator's cache).
Function Spell_ForgetTomes(Actor akActor) Global Native
; The actors studying a tome who are alive, loaded and within afRadius units of the player.
Actor[] Function Spell_StudentsNearPlayer(Float afRadius) Global Native
; True while akActor sits on a seat a book can be read on (a chair, stool, bench, throne or writing chair; never a
; workbench, bed or lean marker).
Bool Function Spell_OnReadingSeat(Actor akActor) Global Native
; Record a lesson's or tome study's outcome in the learning history (the
; sever_spell_history decorator): aiOutcome 0 failed, 1 learned roughly, 2
; learned; akTeacher None with akTome = a study; aiReach from Spell_GetReach.
Function Spell_NoteLearning(Actor akLearner, Actor akTeacher, Spell akSpell, Book akTome, Int aiOutcome, Int aiReach, Bool abUnstable) Global Native

; Why the outfit system leaves a piece alone, as bits (a piece can be several):
; 1 a Devious Device, 2 on the undress blacklist (any item), 4 body-mod gear
; (its body framework's); 0 none. A guarded piece is never taken off, stashed
; or taken back by an outfit; bits 1 and 4 are never minted or saved into an
; NPC's outfit, and bit 4 is never put on.
Int Function Native_Outfit_PieceGuard(Form akItem) Global Native

; May the actor's sleep outfit (preset presetName) come off for the gear they
; wore before bed: its preset index + 1, 0 = leave them alone. A yes is spent by
; Native_Outfit_WearOwnGear.
Int Function Native_Outfit_BeginOwnGear(Actor akActor, String presetName) Global Native

; Put back on the pieces the actor wore before bed and forget them; call it once
; the sleep outfit is off. How many are on (0 when none are remembered).
Int Function Native_Outfit_WearOwnGear(Actor akActor) Global Native

; Hand an actor with an active slot preset to the outfit reconciler (the
; outfitReconciler setting): it looks at them at once and re-applies the preset
; where needed. False for an actor with no slot preset (a legacy lock keeps its
; Papyrus path), while the reconciler or the outfit system is off, and on an
; older DLL (unbound): the caller then re-dresses them itself.
Bool Function Native_Outfit_Reconcile(Actor akActor) Global Native

; Remember which copies of their armor the actor wears now for their slot
; preset presetName, so applying it wears those copies (NpcPresetIdentity).
Function Native_OutfitSlot_RememberWornCopies(Actor akActor, String presetName) Global Native

; The player-facing line naming the pieces of the actor's active preset that
; another mod takes away (the preset cannot go back on), or "" when none.
String Function Native_OutfitSlot_TakenAwayNotice(Actor akActor) Global Native

; Release the DefaultOutfit a lock, Undress or slot preset parked: restore it
; onto the base when nothing holds the suppression any more and forget the
; parking, so the load pass stops re-nulling the base. False while a legacy lock
; or slot preset is active. Call where the parking's owner ends (Dress's stash
; branch, ClearPreset, deleting the active preset).
Bool Function Native_Outfit_ReleaseDefaultOutfitSuppression(Actor akActor) Global Native

; Resume after a native apply or synchronous equip loop: drops the hard suspend
; and the watchdog like Native_Outfit_ResumeLock, then keeps the actor suspended
; for exactly aiMs ms (0 = 2000), so the OutfitAlias events still queued for the
; op's own strips and equips are not counted as external changes. For an op
; whose equips have settled, use Native_Outfit_ResumeLock.
Function Native_Outfit_ResumeLockKeepGrace(Actor akActor, Int aiMs) Global Native

; Forget the situation monitor's tracked situation for akActor, so the next scan
; sees a change and a rule for the situation they are already in applies at once.
Function SituationMonitor_ResetActorSituation(Actor akActor) Global Native

; A wait took akActor over from the safe-interior relax: the monitor keeps the
; visit's claim but yields it, so neither its exit nor a rescue moves them.
Function SituationMonitor_YieldSafeInterior(Actor akActor) Global Native

; The followers load pass (FollowerManager.RunDeferredMaintenance) reads this session's token
; as it begins and reports with it once every saved safe-interior relax is ended and the follow
; state re-set. Until that report, or 60 s into the session, the monitor starts no relax; a
; report with another session's token (a pass a save suspended) is ignored.
Int Function SituationMonitor_LoadPassToken() Global Native
Function SituationMonitor_NoteLoadPassDone(Int aiToken) Global Native

; Owned suspend for a long outfit op (BuildPreset, ApplyPresetBySlot,
; ClearPreset): the Native_Outfit_SuspendLock watchdog (5 min), plus an owner.
; While live, the untokened resumes (Native_Outfit_ResumeLock, ResumeLockKeepGrace)
; leave the actor suspended; only Native_Outfit_ResumeLockOwned with this token,
; or the watchdog, ends it. A nested SuspendLock only lengthens the deadline.
; Returns the token; 0 = an older DLL without owners (pair plain Suspend/Resume).
; Used by SeverActions_OutfitSlot's _BeginOwnedOutfitOp / _EndOwnedOutfitOp.
Int Function Native_Outfit_SuspendLockOwned(Actor akActor) Global Native

; End the owned suspend for aiToken: drops owner, hard suspend and watchdog, and
; leaves a grace of aiGraceMs ms (0 = none; 2000 after equips, as
; ResumeLockKeepGrace). False, changing nothing, when another token owns the actor.
; Token 0 is the untokened resume and is refused while any op owns the actor.
Bool Function Native_Outfit_ResumeLockOwned(Actor akActor, Int aiToken, Int aiGraceMs) Global Native

; The OR of the slot masks of every worn piece outfit enforcement leaves alone
; (a blacklisted piece or a Devious Device). A Papyrus re-equip must skip an item
; whose Armor.GetSlotMask() overlaps it, as the native cell-load pass does, or
; the engine strips the protected piece to make room. 0 when none (or an older DLL).
Int Function Native_Outfit_WornProtectedSlotMask(Actor akActor) Global Native

Int[] Function Debt_ApplyChange(Int id, Int delta, Bool forgive = False) Global Native
{Signed applied delta and balance, or an empty array when no change was made.}
Int Function Debt_EndAgreement(Int id, Actor creditor, Actor debtor) Global Native
{Stop future charges. Returns the final balance or -1 for a stale or mismatched agreement.}

; The MCM Economy page's debt lines (D34): one per resolvable debt between the
; player and a counterparty, in store order, "Name: <amount>g" plus
; " (rate, reason, due)" when any is set. True = debts owed to the player, false =
; debts the player owes. Uses DebtStore's formatters, as the World page does.
; Empty on an older DLL.
String[] Function Native_Debt_GetPlayerViewLines(Bool abPlayerIsCreditor) Global Native

; The survival word for a 0-100 need value (D34), matching SeverActions_Survival's
; Get<Need>LevelName word for word (thresholds 25/50/75). aiNeedType 0 hunger,
; 1 fatigue, else cold. "" on an older DLL.
String Function Native_Survival_GetSeverityLabel(Int aiNeedType, Int aiValue) Global Native

; Survival's stat penalties, kept in the cosave (SurvivalPenaltyCore.h kinds: 0 SpeedMult, 1 StaminaRateMult,
; 2 MagickaRateMult, 3 HealRateMult; amounts 0-100). AdoptPenalties takes an actor into the ledger once with the
; old StorageUtil amounts and gives back what lost records left stacked: 1 when adopted now, 0 if already.
; SetPenalty moves the actor value to a new penalty and records it, returning the previous one.
; PenaltiesAdopted: whether the actor is in the ledger yet.
Bool Function Survival_PenaltiesAdopted(Actor akActor) Global Native
Int Function Survival_AdoptPenalties(Actor akActor, Int aiSpeed, Int aiStaminaRegen, Int aiMagickaRegen, Int aiHealthRegen) Global Native
Int Function Survival_SetPenalty(Actor akActor, Int aiKind, Int aiPenalty) Global Native

; The game hours a tracked follower lay in a bed since the last call, at most afMaxHours (SurvivalRestCore.h): each
; hour is returned once, a Wait or Sleep skip included. 0 out of bed, or on an older DLL.
Float Function Survival_TakeBedRest(Actor akActor, Float afMaxHours) Global Native
; Signed cold rate in points/hour. Returns awake hours, or -1 if tracking was stopped.
Float Function Survival_Advance(Actor akActor, Float hours, Float bed, Float slept, Float hungerRate, Float fatigueRate, Float coldPerHour) Global Native
Function Survival_ExpectUse(Actor akActor, Form akItem) Global Native
Float Function Survival_ApplyMeal(Actor akActor, Int restore, Bool isMeal) Global Native
; Whether the actor's needs were ever set: a follower at 0/0/0 is rested and fed, not new. False on an older DLL.
Bool Function Survival_HasNeeds(Actor akActor) Global Native
; Whether the food is on the party's food blacklist (FoodBlacklistCore.h): no follower eats it unless told to.
; False on an older DLL.
Bool Function Survival_IsFoodBlacklisted(Form akFood) Global Native

; Quick wheel (QuickWheelBridge), the only wheel (D8). The DLL owns the key/chord
; and routes a pick through HotkeySink (SeverActions_Hotkey_<Name>, strArg
; wheel:<id>). Wheel_IsNative: a UI host is present and the wheel view exists;
; false = the key shows the not-installed notice.
Bool Function Wheel_IsNative() Global Native
; Push a wheel key (DX scancode, -1 = none) to the sink and record it in the
; global settings file. No script caller (a rebind is the settings handler's
; keybind apply); kept for an older pex.
Function Wheel_SetKey(Int dxScanCode) Global Native
; Load-time sync: returns the key in force, the global file's when it holds one,
; else the save's (then recorded). Never 0, so 0 = an older DLL. The DLL now runs
; this itself at session start (KernelSession); kept for an older pex.
Int Function Wheel_SyncKey(Int savedKey) Global Native
; The config-menu key's load-time sync: same contract, same native caller, kept
; for an older pex.
Int Function Magelight_SyncMenuKey(Int savedKey, Bool savedShift) Global Native
Bool Function Magelight_GetMenuKeyShift() Global Native
; Open (or close) the wheel now, as the key/chord does.
Function Wheel_Open() Global Native

Actor Function Native_GetLastDialoguePartner() Global Native
{The player's most recent dialogue partner, or None: the last vanilla Dialogue
 Menu partner or the last NPC to speak to the player through SkyrimNet,
 whichever came later. Never the player. Backs hotkey target mode "Last Talked
 To" (DialoguePartnerTracker.h).}

; Write a setting through the settings handler, applying it live (a VR chord
; rebinds at once) and recording it. Native_SettingsRecord only records. Queued
; to the game thread; asValue goes into JSON unescaped (numbers, bools, simple
; words only).
Function Native_SettingsApply(String asPage, String asKey, String asValue) Global Native
; The VR chords as the DLL holds them (Magelight button codes: 1 B/Y, 2 Grip,
; 7 A/X, 32 stick click, 33 trigger, 35 touchpad; 0 = no modifier).
; asWhich: menuButton / menuModifier / menuHand / wheelButton / wheelModifier /
; wheelHand (hand: 0 either, 1 left, 2 right); -1 for any other asWhich.
Int Function Native_GetVRChord(String asWhich) Global Native
; True on Skyrim VR - gates the MCM's controller-chord section.
Bool Function Native_IsVRRuntime() Global Native
; The game's language (Skyrim.ini sLanguage: ENGLISH, FRENCH, GERMAN, ITALIAN,
; SPANISH, RUSSIAN, POLISH, CZECH, JAPANESE, CHINESE), the value SkyUI uses to
; pick Interface/Translations/SeverActions_<language>.txt. ENGLISH when unset.
String Function Native_GetGameLanguage() Global Native

; String localization (SeverActions_L10n.json) for notification / MessageBox /
; HUD text SkyUI translation files cannot reach. Resolves the UI language where the game font draws it, else the
; game's -> English -> the key. Native_L10nFmt fills {0}/{1} ("" for unused).
String Function Native_L10n(String asKey) Global Native
String Function Native_L10nFmt(String asKey, String asArg0 = "", String asArg1 = "") Global Native
; ── Instance-aware inventory ──────────────────────────────────────────────
; A base FormID does not identify an item: enchanting, tempering and renaming
; live on the instance (ExtraEnchantment / ExtraHealth / ExtraTextDisplayData).
; Deciding an item's fate by FormID decides it for the player's own piece too.

Bool Function StackHasPlayerWork(Actor akActor, Form akItem) Global Native
{True when the actor holds a copy of akItem the player enchanted, tempered or
 renamed. Ask before removing or overwriting an item chosen by FormID.}

Int Function CountPlainCopies(Actor akActor, Form akItem) Global Native
{How many of the actor's copies of akItem are not player-modified (safe to take).}

Int Function RemovePlainCopies(Actor akActor, Form akItem, Int aiCount, ObjectReference akDest = None) Global Native
{Remove up to aiCount unmodified copies, never a player-modified one; returns how
 many went. akDest None destroys them, else moves them there. Use instead of
 Actor.RemoveItem for any item picked by FormID (RemoveItem cannot pick the stack).
 On an NPC a slot preset lent a copy to, that copy is the one taken, and none
 once it has left them.}

String Function GetCustomItemName(Actor akActor, Form akItem) Global Native
{The name akActor's copy of akItem carries of its own, or "": the one the player gave it at an enchanting
 table, or a quest-made copy's name once the game has worked it out (FindBookInInventory makes it).
 Callers fall back to the base form's name.}

; ── Hearth's base (the persistent command camp) on the Survival page ──────
; The second camp slot's twins of Magelight_SetCampStatus / SetCampMeta, called
; by SeversHearth_Camp.psc; tier 1 bivouac / 2 encampment / 3 command.
Function Magelight_SetBaseStatus(Bool active, String location, Int tier, Int occupants) Global Native
Function Magelight_SetBaseMeta(Float hoursEstablished, Float distanceUnits) Global Native
Function Magelight_SetBaseBeds(Int bedrolls) Global Native
; Hearth mirrors its cosaved tent/banner skin here for the Settings page:
; 0 auto (follows the civil war), 1 Nord, 2 Imperial.
Function Magelight_SetCampFactionSkin(Int skin) Global Native
; Hearth's camp kit for the Survival page's camp card: 0 a full camp, 1 small, 2 small and indoors.
Function Magelight_SetCampKit(Int kit) Global Native

; ── LLM relays ──

Bool Function LLM_DispatchBanter(Actor[] followers, String[] recentBanter, String modEventName) Global Native
{Native_LLM_Dispatch for sever_follower_banter with the context built in the DLL: each follower's mood and
combat style, every pair's values and blurbs, and recentBanter's JSON objects (None followers are skipped).
False when nothing was sent.}

Bool Function Native_LLM_DispatchRelationshipAssess(Actor akActor, String modEventName) Global Native
{Native_LLM_Dispatch for sever_relationship_assess with the context built in
 C++ (FormID, trimmed social graph and relationship memories, capped). The
 reply arrives as a ModEvent named modEventName. False when refused (no
 bridge, master toggle off, prompt missing).}

; --- Kernel natives (plan 6.3: M-J JSON, M-G LLM lanes, M-T travel, M-W follow pool, M-K hotkey codes) ---
Int Function Json_GetInt(String asJson, String asPointer) Global Native
{The integer at a JSON pointer ("/eid", "/pairs/0/affinity"; a bare key means "/key").
 Strict when the text parses; for a malformed LLM reply, a substring search: the
 pointer's last key, the N-th occurrence for an array index, the value up to the
 next comma or closing brace. 0 when absent.}
Float Function Json_GetFloat(String asJson, String asPointer) Global Native
{The number at a JSON pointer, same rules; 0.0 when absent.}
String Function Json_GetString(String asJson, String asPointer) Global Native
{The string at a JSON pointer (a number or bool as its text, a container as its
 JSON), same rules; the tolerant mode decodes \" \\ \/ and keeps other escapes
 verbatim. "" when absent.}
Int Function Json_ArrayCount(String asJson, String asPointer) Global Native
{The element count of the array (or member count of the object) at a JSON
 pointer ("" = the root). 0 when absent.}
String Function Bounty_CleanCrime(String asCrime) Global Native
{The label a bounty event stores for this crime: one of the seven tokens
 (assault, theft, murder, trespass, pickpocket, contempt, abuse_of_power), or
 any other crime as a short clean label (CrimeTypeCore). "" when nothing is left.}
Bool Function Custody_IsHeld(Actor akActor) Global Native
{True while an SA arrest has the actor as suspect or prisoner, or the jailed
 roster holds them: the follow paths leave such a follower where the arrest put
 them.}
Bool Function Parley_Arm(Actor akSuspect, Actor akGuard, Faction akCrimeFaction, Int aiQuote, Int aiCost, Bool abBribe, Int aiFlags) Global Native
{Start (or, after a load, restart with a fresh time budget) the driver that keeps a parley's guard and
 suspect talking (ParleyDriver.h); the suspect needs a state-7 arrest session. False when another parley
 is live, the session is missing or the arrest module is absent. Its SeverActions_Parley events go to
 SeverActions_ArrestPlayer.OnParleyEvent.}
Function Parley_Disarm(Actor akSuspect) Global Native
{Stop the parley's driver. Idempotent.}
Function Parley_SetFlags(Actor akSuspect, Int aiFlags) Global Native
{The parley's whole flag set (ParleyCore.h: 1 plea refused, 2 no more coin, 4 demand, 8 resisting).}
Bool Function Parley_Protect(Actor akActor, Bool abOn) Global Native
{abOn: make the actor protected on the reference (only the player can kill them) and return true;
 false, and nothing changed, for one already essential or protected. Off: clear that flag once they
 have been out of combat a few seconds.}
Bool Function LLMLane_TryClaim(String asLane, Float afTtlSeconds) Global Native
{Claim a named in-flight lane for one class of LLM call (M-G); false while a
 live claim holds it. The claim expires after the TTL on a steady clock (0 =
 300 s, capped at an hour) and every lane clears on revert. Release when the
 reply lands.}
Bool Function LLMLane_Release(String asLane) Global Native
{Release a lane; false when it was not held (already released or expired).}
Bool Function LLMLane_IsHeld(String asLane) Global Native
{True while a live claim holds the lane: a tick gate's read before firing,
 without claiming.}
String Function Native_GetTravelState(Actor akActor) Global Native
{The travel state Native_SetTravelState recorded ("traveling", "waiting",
 "complete", "timeout"; "" when not traveling). Scripts read this, not the
 SeverTravel_State StorageUtil key (prompts still read that key).}
Int Function FollowPool_Claim(Actor akActor, String asOwner) Global Native
{Claim an alias index of the 200-alias follow pool (quest 0x0016A78D) under an
 owner tag ("follow", "camp"): the actor's own claim, else an alias the actor
 already fills, else the first alias unclaimed and unfilled. -1 when exhausted.
 The caller fills the alias (ForceRefTo) and releases the claim when it clears it.}
Bool Function FollowPool_Release(Int aiIndex) Global Native
{Release the claim on an alias index; false when none was held.}
String Function FollowPool_OwnerOf(Int aiIndex) Global Native
{The owner tag of the claim on an alias index, "" when free.}
Int Function FollowPool_ReleaseEmptyClaims() Global Native
{Release every follow-pool claim whose alias holds nobody; returns how many. Only
 where no seat is mid-fill (the load sweep): a fresh claim is empty until its alias is filled.}
Int[] Function Pool_FilledIndices(Quest akQuest, ObjectReference akHolder = None) Global Native
{The GetNthAlias indices of akQuest's reference aliases that hold a reference
 (only those holding akHolder when it is given), ascending, in one call: a
 Papyrus walk pays a frame per GetNthAlias. Empty for None or no match.}

ReferenceAlias[] Function Pool_AliasesAt(Quest akQuest, Int[] aiIndices) Global Native
{akQuest's aliases at the given GetNthAlias indices, same length and order (None for an index out of range or one that
 is no reference alias), in one call.}

Actor[] Function Pool_KeepableHoldersAt(Quest akQuest, Int[] aiIndices) Global Native
{For each of the given GetNthAlias seats, the actor it holds when she is neither deleted nor disabled, else None; same
 length and order. A sweep that finds that same actor in the seat can skip its IsDeleted and IsDisabled reads.}
Int Function Hotkey_GetCode(String asId) Global Native
{The bound DirectInput code of a hotkey id (an int keybind row of the settings
 table: FollowToggleKey ... SetupSmallCampKey ... TieUntieKey, ConfigMenuKey, WheelMenuKey), read
 from the Settings Authority; -1 when unbound or not an int keybind row.}
Bool Function Hotkey_SetCode(String asId, Int aiCode) Global Native
{Bind a hotkey id to a code (<= 0 unbinds): queued to the settings handler's
 keybind apply on the game thread, which writes the MCM display property and the
 Authority, as a web rebind does (per save, not in the global file). False for an
 unknown id.}
Int[] Function Hotkey_BoundCodes() Global Native
{The distinct bound codes over every int keybind row, ascending (diagnostics).}
Bool Function Hotkey_SinkInstalled() Global Native
{Is the DLL's InputEvent sink registered on the device manager? It is what makes
 the hotkeys work (the MCM's Hotkey System line). False early in a load (taken at
 kDataLoaded, retried at session start) or with no input device manager yet.}
String Function Hotkey_AbsentModule(String asHotkeyId) Global Native
{The player-facing module id whose absence refuses the hotkey (never a support
 bundle); "" when met, outside Modular, or for an id that is not a hotkey.}
Bool Function Verb_Send(String asModule, String asActionId, String asArgs, Form akSender) Global Native
{The one verb encoder for Papyrus callers (M-V): the DLL looks actionId up in
 its verb table and sends the owning module's SeverActions_Verb_<Name> ModEvent
 (or runs a native row). asModule is cross-checked (the table decides; a
 mismatch logs). asArgs is the 7-field pipe tail after the actionId:
 target|target2|str|int|str2|targetFid|target2Fid (FormIDs signed decimal, ""
 and 0 allowed); akSender is the primary target when known. False for an unknown
 verb, a refused module (Modular only) or a native row with no resolvable target.}
Function Native_Persuasion_EndFor(Actor akGuard) Global Native
{End akGuard's persuasion window only (see SeverActionsNative.Native_Persuasion_Begin).
 Idempotent; None is a no-op.}

; ── Furniture occupancy (FurnitureOccupancy.h) ─────────────────────────────
ObjectReference Function Furniture_SeatFor(Actor akActor, ObjectReference akFurniture, Float afRedirectRadius) Global Native
{akFurniture when it has a place for akActor (a free marker, or one akActor already holds or is
 heading to), else the nearest furniture of the same kind with a place within afRedirectRadius of
 it (0 = no redirect), else None. None too for a ref that is not furniture.}

; ── Outfit slots (OutfitSlotStore.h) ───────────────────────────────────────
Bool Function Native_OutfitSlot_UsesPresetOutfit(Actor akActor) Global Native
{True when akActor's default or sleep outfit is one of the 1600 preset BGSOutfits, the only
 case in which the engine reads a preset's LeveledItem.}

Actor[] Function Native_OutfitSlot_GetActorsUsingPresetOutfit() Global Native
{The outfit slot owners Native_OutfitSlot_UsesPresetOutfit is true for, in one call. Usually empty.}

Bool Function Native_OutfitSlot_GivesPieces(Actor akActor, Int presetIdx) Global Native
{True when the player gave akActor the pieces of that preset (the Outfits page's Give): they are
 hers, never lent or taken back.}

Bool Function Native_OutfitSlot_IsGivenPiece(Actor akActor, Form akItem) Global Native
{True when a given preset of akActor lists akItem: her copy is never taken back by any preset.}

; ── Recruit requests (RecruitRequests.h) ───────────────────────────────────
Bool Function RecruitRequest_ShouldAsk(Actor akActor) Global Native
{True when Settings > Behavior > Ask Before Recruiting says a recruit the player orders asks
 akActor first: an NPC who was never a companion, or everyone.}
Int Function RecruitRequest_Open(Actor akActor) Global Native
{Opens a request for akActor to answer in dialogue (two minutes; ends early if the player walks
 away or they join another way). 1 = opened, 2 = one was open and its window restarts, 0 = no
 actor, or they are in a SexLab or OStim scene.}
Bool Function RecruitRequest_Close(Actor akActor, Bool abDeclined) Global Native
{Ends akActor's request. abDeclined records a refusal for the next ask; otherwise they joined and
 their refusals are forgotten. True when a request was open.}
String Function RecruitRequest_DeclinesText(Actor akActor) Global Native
{How often and how long ago akActor turned the player down ("twice, the last about 3 hours ago"),
 or "" when they never have.}

; ── Attendance (Attendance.h) ──
Function Attend_Set(Actor akAttendant, Actor akPrincipal, String asRole) Global Native
{Records akAttendant attending akPrincipal as asRole, for both NPCs' prompts. An empty asRole keeps the role already
 given while the principal is the same. Call after the work target is set.}
Function Attend_Clear(Actor akAttendant) Global Native
{Forgets akAttendant's attendance and its role.}

; ── Survivable dismemberment (LivingDismember.h) ───────────────────────────
Function LivingDismember_Restore(Actor akActor) Global Native
{Regrows every limb akActor lost and lived without (Dismembering Framework's reset) and lifts the
 hold: alive and able to stand again, their aggression put back; with only broken bones, mends them.
 Nothing for anyone else.}

Int Function LivingDismember_Tend(Actor akTender, Actor akTarget) Global Native
{akTender binds akTarget's bare stumps and splints their broken bones; the player spends a Linen Wrap.
 Returns 1 bandaged, 2 splinted, 3 both, 0 nothing to tend, -1 no Linen Wrap, -2 too far, -3 refused.}

Int Function LivingDismember_TendPose(Actor akTender, Actor akTarget) Global Native
{How akTender works on akTarget: 0 they cannot (nothing to tend, or no hand or no footing of their own), 1 standing,
 2 on one knee (akTarget is on the ground, or a leg break needs splinting).}

; ── Duel PUBLIC API (v1) ───────────────────────────────────────────────────
; For other mods: a sanctioned fight between two actors, a companion included. Frozen: these signatures never change
; and are never removed (fomod/public_api.json). Recipe, lifecycle and caveats:
; Data/SKSE/Plugins/SeverActions/API/DUEL_API.md. ModEvents, numArg = the handle, sender = the first fighter:
; "SeverActions_DuelStarted" once SeverActions has freed the pair and started the fight, and "SeverActions_DuelEnded"
; on every end (strArg = ended / expired / load / death / calledoff).
; 1, or 0 when duels are unavailable (a Modular install without the combat module). An older SeverActions has no
; such native (the call fails and returns 0).
Int Function Duel_ApiVersion() Global Native
; Starts a duel between akA and akB lasting at most afMaxSeconds of unpaused play: a handle above 0, or 0 when
; refused (the same actor twice, dead, unloaded, already dueling, in an SA brawl, custody or captivity, in a scene,
; a duration that is not a positive number, or no combat module).
Int Function Duel_Begin(Actor akA, Actor akB, Float afMaxSeconds) Global Native
; Ends the duel and puts everything back. False when the handle names no live duel (it already ended).
Bool Function Duel_End(Int aiHandle) Global Native
; True while akActor is in a duel.
Bool Function Duel_IsActive(Actor akActor) Global Native
; Not part of the API (SeverActions_Brawl's duel handlers): the handle of akActor's duel, 0 for none.
Int Function Native_Duel_HandleOf(Actor akActor) Global Native

; ── Brawl teammate strip (BrawlManager.h, BrawlStripCore.h; saved in 'BRWU') ──
; What SeverActions_Brawl's teammate strip took from an actor, per actor, beside its StorageUtil keys. aiBits are
; SeverActions_Brawl's STRIP_* values: 1 was a teammate, 2 dismissed from NFF, 4 joined NFF's spar faction, 8 on the
; reload restore's list, 16 queued for a framework re-seat, 32 that re-seat goes to NFF.
Function Brawl_StripMark(Actor akActor, Int aiBits, Faction akSparFaction = None) Global Native
{Adds aiBits to akActor's record, making one when they have none; akSparFaction, when given, is the spar faction.}
Function Brawl_StripUnmark(Actor akActor, Int aiBits) Global Native
{Clears aiBits from akActor's record; a record left with no bits is dropped. None: nothing.}
Int Function Brawl_Session(Actor akActor) Global Native
{Positive ID for this unarmed fight. Zero outside it, including armed duels.}

Int Function Brawl_StripBits(Actor akActor) Global Native
{akActor's bits, 0 for no record. None: the bits any record holds.}
Faction Function Brawl_StripSparFaction(Actor akActor) Global Native
{The spar faction akActor's record joined, None for none.}
Actor[] Function Brawl_StripActors(Int aiBits) Global Native
{Every actor whose record holds any of aiBits.}

; The assessments' clocks, in game seconds, 0 = never: slot 0 last sent, 1 next due, 2 the bond's Start over, 3 and 4 the
; inter-follower assessment's last sent and next due.
Float Function Assess_GetTime(Actor akActor, Int aiSlot) Global Native
Function Assess_SetTime(Actor akActor, Int aiSlot, Float afGameSeconds) Global Native

; A forced fight's or a surrender's undo record ('CBUN'), kept where StorageUtil drops values. aiField: 0 the original
; Confidence, 1 the original Aggression, 2 the relationship rank toward the partner before the fight.
Function CombatUndo_Set(Actor akActor, Int aiField, Float afValue) Global Native
Bool Function CombatUndo_Has(Actor akActor, Int aiField) Global Native
; The recorded value, 0.0 when none (test CombatUndo_Has first).
Float Function CombatUndo_Get(Actor akActor, Int aiField) Global Native
; aiField -1 clears the whole record, the partner included.
Function CombatUndo_Clear(Actor akActor, Int aiField) Global Native
; The forced fight's partner; None clears it.
Function CombatUndo_SetPartner(Actor akActor, Actor akPartner) Global Native
Actor Function CombatUndo_GetPartner(Actor akActor) Global Native

; SA's sandbox overrides and SexLab / OStim scenes ('SCYD', SceneYield.h). Called by SeverActions_ModuleBase's
; AddSandboxOverride, RemoveSandboxOverride and _SceneYieldSwap only.
Bool Function SceneYield_Defer(Actor akActor, Package akPackage, Int aiPriority, Int aiFlags) Global Native
{Records the override. True when akActor is in a scene: add nothing now, the DLL adds it when the scene is over.}
Bool Function SceneYield_Release(Actor akActor, Package akPackage) Global Native
{Drops the override's record. True when a scene had it off (the owner still held it).}
Bool Function SceneYield_IsOn(Actor akActor, Package akPackage) Global Native
{True while the record says the override should be on.}

; What a recruit or a turn on the player changed (FollowerData, FLWD v23), put back at dismissal or Start over. aiField:
; 0 the original Aggression, 1 the original Confidence, 2 the original rank toward the player, 3 the rank before a turn
; on the player, 4 hands-off at recruit (1 or 0). A dismissal keeps it.
Function Follower_SetUndo(Actor akActor, Int aiField, Float afValue) Global Native
Bool Function Follower_HasUndo(Actor akActor, Int aiField) Global Native
; The recorded value, 0.0 when none (test Follower_HasUndo first).
Float Function Follower_GetUndo(Actor akActor, Int aiField) Global Native
Function Follower_ClearUndo(Actor akActor, Int aiField) Global Native

; A dismissed companion who attacks neutrals on sight (an outlaw's Very Aggressive): caps the aggression at Aggressive
; and takes their outlaw factions off ('KPCE', KeptPeace.h). Call after the dismissal restored their own aggression.
; True when it capped or stripped them.
Bool Function KeptPeace_Keep(Actor akActor) Global Native
; Gives back what KeptPeace_Keep changed (they turned on the player's side). False when nothing was kept.
Bool Function KeptPeace_End(Actor akActor) Global Native

; Off-screen life's story subjects (OffScreenLifeDataStore, 'OSLD' v7): NPCs whose days off-screen life writes without a
; home, so SA never seats, moves or packages them.
Actor[] Function OffScreen_StorySubjects() Global Native
{The subjects who may get an event now: alive, not silenced, not following, not homed and not loaded near the player.
 Drops the mark of a subject who died or no longer exists.}
Bool Function OffScreen_MarkStorySubject(Actor akActor) Global Native
{Marks akActor (never the player, the dead or a child) and says so on the HUD; true when they are a subject after it.}
Bool Function OffScreen_UnmarkStorySubject(Actor akActor) Global Native
{Unmarks akActor and says so on the HUD; true when they were a subject. Their letters stay.}
String Function OffScreen_StoryPlace(Actor akActor) Global Native
{Where akActor's off-screen story is told from: their home, a subject's last place, or "".}
String Function OffScreen_StoryHold(Actor akActor) Global Native
{The hold their rumors go under and an off-screen arrest jails them in: their home, a subject's hold, or "".}
Int Function OffScreen_DispatchLifeEvent(Actor akActor, Bool consequencesEnabled, Float consequenceCooldownSec, Float lastConsequenceGT, Float currentGameTime) Global Native
{Builds the off-screen life prompt's context and sends it in one call, so the context never enters Papyrus.
1 sent (SeverActions_OffScreenLifeReady follows, as after Native_OffScreen_RequestLifeEventLLM), 0 no event for
akActor now (no home and no place), -1 the dispatch was refused. The times are game seconds.}
Function OffScreen_StoreLifeEventHistory(Actor akActor, Int maxEvents, Float currentGameTime) Global Native
{Writes akActor's newest maxEvents life events (Native_OffScreen_GetRecentLifeEvents' lines) to their life event
history in the DLL, so the text never passes through a script.}

; A text too long for one script string, in parts of at most 3500 bytes: part 0, 1, 2... until "". Each line
; break is "<br>", which no part is cut inside: the parts wait in StorageUtil for prompt 0280, which turns it back.
String Function Book_TextPart(Form akBook, Int part) Global Native
{Part `part` of akBook's text (GetBookText's, each line break as "<br>"), "" past the end. Ask for part 0 first:
 it reads the book.}
String Function Magelight_SelectedDiaryPart(Int part) Global Native
{Part `part` of the diary entry the player picked in the diary viewer (each line break as "<br>"), "" past the
 end. Ask for part 0 first: it takes the entry.}

; PapyrusUtil reads a saved StorageUtil string back only up to its first line break or tab, and misreads what the
; save held after it. Pack a text that may hold one before it goes into a StorageUtil string or string list.
String Function Letter_PackText(String asText, Bool abOneLine = False) Global Native
{asText with each line break as a mark Letter_DeliverToCourier turns back (a space when abOneLine, for a title) and
 each tab as a space. Packing a packed text changes nothing.}

Bool Function Letter_BeginWriting(Actor akWriter, Actor akRecipient, String asMatter, String asPaper = "") Global Native
{akWriter starts writing asMatter down as a letter for akRecipient (asPaper holding "official": fine paper and a
 formal register). False, and nothing happens, when either is dead, asMatter is empty, or akWriter already writes
 one or has just handed one over. The finished note comes
 with the SeverActions_LetterWritten ModEvent: sender = akWriter, strArg = "<note>|<recipient>", FormIDs as signed decimals.}

Int Function Letter_HandOff(Int ticket, Actor akSender, Actor akCourier, String asSubject, String asBody, String asReason, String asSenderName) Global Native
{Commit one courier queue head. 0 retry, 1 new note, 2 rejoined fragment, 3 already acknowledged.}

Bool Function Letter_DropIfMoot(Actor akSender, String asReason) Global Native
{True when a waiting letter is no longer worth carrying: a raise letter whose ask is settled or is an
 earlier one, or any with raise letters turned off. The sender then no longer counts on it having been sent.}

; SunHelm Survival swaps a waterskin only for a drink it sees: after a RemoveItem of one, the next emptier skin goes
; to whoever the larder took it from, else to akDrinker. Anything else, or SunHelm absent: nothing.
Function SunHelm_LeaveNextWaterskin(Actor akDrinker, Form akDrunk) Global Native

; Commission mutations return only after inventory and active order state agree.
Int Function Commission_Place(Actor crafter, Actor customer, Form item, Int count, String itemName, String crafterName, String customerName, Int priceTotal, Int depositPaid, Float etaDays) Global Native
Bool Function Commission_Collect(Int id, Actor crafter, Form item, Int count, Int balance) Global Native
Int Function Commission_Cancel(Int id, Int refund) Global Native

Int Function Assessment_CommitOpinions(Actor assessor, Int sequence, Actor[] snapshot, String response) Global Native
Bool Function Assessment_ValidBond(String response) Global Native

; Opt-in, follower-funded meal from an open shop after personal and shared food ran out.
; Narrative text only. Inventory resolution and payment still use the original form and quote.
String Function Survival_MealText(String kind, String item, String buyer, String seller, Int gold) Global Native
Bool Function Survival_RequestMeal(Actor buyer) Global Native
Form[] Function Survival_VisitForms(Int ticket) Global Native
Int Function Survival_BeginMeal(Int ticket) Global Native
Int Function Survival_PollMeal(Int ticket) Global Native
Function Survival_EndMeal(Int ticket, String reason) Global Native
; origin mirrors Provision::Source. 0 ticket settlement, 1 BuyItem, 2 SellItem, 3 BuyMeal.
; Result 0 ordinary trade, 1 handled, 2 settled, 3 unable to start a meal.
Int Function Survival_MealTrade(Actor buyer, Actor seller, String item, Int quantity, Int total, Int ticket, Int origin) Global Native

; One actor-bound offer. A confirmation token is single use and cleared on load.
String[] Function Agreement_Prepare(Actor who, String mode, String service, String place, String job, String weekly, String upfront, String total, String reference, String payKind = "auto", String objective = "", String principal = "") Global Native
String Function Magelight_AgreementPrompt(Actor who, Int token, Bool openCard) Global Native
Bool Function Agreement_ReplaceWait(Actor who, Int handle) Global Native
Bool Function Agreement_Copy(Actor who, Int token) Global Native
Bool Function Agreement_Start(Actor who, Int token) Global Native
String Function Agreement_Failure(Actor who, Int token) Global Native
Bool Function Agreement_Finish(Actor who, Int token, Bool started, String reason = "") Global Native
Bool Function Agreement_Blocks(Actor who, String service) Global Native
ObjectReference[] Function Container_Candidates(Actor who, String containerName, String containerRefID) Global Native
String Function Container_Identity(Actor who, ObjectReference target, Bool reached, Bool requireOpen) Global Native
; Keeps a captive's hold marker (furniture) from anybody on a sandbox package. The DLL repeats it every load.
Function Kidnap_KeepMarker(ObjectReference akMarker) Global Native
String[] Function Review_Take(Actor who, Int ticket) Global Native
Bool Function Review_ClaimSale(Actor who) Global Native
; Hands back a claim whose sale was refused, so the next attempt goes through.
Function Review_ReleaseSale(Actor who) Global Native
Bool Function Review_HandoffAllowed(Actor seller) Global Native
