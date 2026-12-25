Scriptname SeverActions_Loot extends Quest
{The items module's actions (pickup, give/take, loot, use, book reading) and its verb
dispatcher OnVerb_Items - by Severause. GiveItem/UseItem also draw on a merchant's chest.}

; =============================================================================
; CONSTANTS
; =============================================================================

float Property INTERACTION_DISTANCE = 150.0 AutoReadOnly
; The most parts of text one reading stores (3500 bytes each): prompt 0280 prints exactly this many keys.
Int Property READING_TEXT_PARTS = 16 AutoReadOnly

; =============================================================================
; BOOK READING STATE - the title and text live in per-actor StorageUtil (read by
; the prompt via papyrus_util), never quest properties: book text runs to tens of
; KB and a property would ride every save.
; =============================================================================

Actor Property BookReader Auto Hidden
{The NPC currently reading a book aloud. None if nobody is reading.}

Float Property BookReadingStartTime = 0.0 Auto Hidden
{Real time when reading started. Used for auto-timeout.}

Float Property BookReadingTimeout = 300.0 Auto Hidden
{Max reading duration in seconds before auto-clearing state (5 minutes).}

; Real time when the last reading narration was sent. Used for auto-continue.
Float BookReadingLastNarrationTime = 0.0

; The Inventory page's last Eat / Drink (UseItemForm_Execute): the item, who used it, and the real time
; until which a second press of it is refused.
Actor _pageConsumeActor
Form _pageConsumeItem
Float _pageConsumeUntil

Float Property BookReadingContinueDelay = 15.0 Auto Hidden
{Seconds to wait after speech queue empties before sending a continue narration.}

Float Property BookReadingUpdateInterval = 5.0 Auto Hidden
{How often to check speech queue during book reading (seconds).}

Int Property BookReadMode = 0 Auto Hidden
{0 = Read Aloud (Verbatim), 1 = Summarize and React}

; =============================================================================
; ANIMATION PROPERTIES
; =============================================================================

Idle Property IdleGive Auto
Idle Property IdleTake Auto
Idle Property IdlePickUpItem Auto
; Unused: the ESP fills it with a furniture idle no container accepts (_SearchIdle picks the right one).
Idle Property IdleSearchingChest Auto
Idle Property IdleLootBody Auto
Idle Property IdleForceDefaultState Auto

; Consume animations
Idle Property IdleDrinkPotion Auto
Idle Property IdleEatSoup Auto

; Book/note reading animations
Idle Property IdleBook_Reading Auto
Idle Property IdleBook_ReadingSitting Auto
Idle Property IdleNoteRead Auto

; No SurvivalScript property (DR2): a meal or a drink goes to Survival as the
; survival.ateFood / drank verbs (UseItem_Execute).

; =============================================================================
; LOAD-TIME SETUP
; =============================================================================

Function InitializeDiaryEvents()
{Register this script's ModEvents and re-arm the reading tick. Run on every
load and new game by SeverActions_Mod_Items stage 0.}
    ; BookReader is saved but a pending tick is not: re-arm or a reading
    ; session spanning a save goes silent.
    If BookReader != None
        ChronoArm(BookReadingUpdateInterval)
    EndIf
    ClearTransferredDocument()
    ClearDocumentInspection()
    RegisterForModEvent("SeverActions_DiaryEntrySelected", "OnDiaryEntrySelected")
    RegisterForModEvent("SeverActions_DiaryCancelled", "OnDiaryCancelled")
    ; Sent by the native CombatSpoilsScanner; no other script on the quest may register this name.
    RegisterForModEvent("SeverActions_CombatSpoils", "OnCombatSpoils")
    ; The items module's verb event (M-V, DR16): see OnVerb_Items.
    RegisterForModEvent("SeverActions_Verb_Items", "OnVerb_Items")
    ; Sent by the DLL when a WriteLetter letter is written; no other script on the quest may register this name.
    RegisterForModEvent("SeverActions_LetterWritten", "OnLetterWritten")
    Debug.Trace("[SeverActions_Loot] Registered for diary selection events")
EndFunction

Event OnCombatSpoils(String eventName, String strArg, Float numArg, Form sender)
    {CombatSpoilsScanner: the player's combat ended with notable spoils on the
     fallen (strArg). One event so nearby NPCs can react or loot on their own.}
    If strArg == ""
        Return
    EndIf
    SkyrimNetApi.RegisterEvent("combat_spoils", \
        "The fighting is over. Worthwhile spoils lie on the fallen: " + strArg + ".", \
        Game.GetPlayer(), None)
EndEvent

Event OnDiaryCancelled(String eventName, String strArg, Float numArg, Form sender)
    {The diary viewer closed without a pick: release the reader slot, which
     otherwise blocks ReadBook for every NPC until the timeout.}
    ; Only a viewer claim (no reading keys yet): a normal read started since is left alone.
    If BookReader != None && StorageUtil.GetIntValue(BookReader, "SeverActions_ReadingBook", 0) == 0
        Debug.Trace("[SeverActions_Loot] Diary viewer cancelled - releasing BookReader")
        BookReader = None
        BookReadingStartTime = 0.0
    EndIf
EndEvent

; =============================================================================
; AI PACKAGE PROPERTIES
; =============================================================================

Package Property GoToRefPackage Auto
ReferenceAlias Property TargetRefAlias Auto

; =============================================================================
; MOVEMENT HELPER FUNCTIONS
; =============================================================================

Bool Function WalkToReference(Actor akActor, ObjectReference akTarget, float maxWaitTime = 15.0)
    {Forwarder to SeverActions_WalkLib, which resolves the go-to package and the
     TargetRef alias itself; the two properties above stay for their VMAD fills.}
    ; M-I-STUB 3.9.14-beta25 (P3-06): forwards to SeverActions_WalkLib.WalkToReference
    return SeverActions_WalkLib.WalkToReference(akActor, akTarget, maxWaitTime)
EndFunction

; =============================================================================
; STRING HELPERS
; =============================================================================

String Function EscapeJsonString(String text) Global
    return SeverActionsNative.EscapeJsonString(text)
EndFunction

String Function ToLowerCase(String text) Global
    return SeverActionsNative.StringToLower(text)
EndFunction

String Function _StripLeadingArticle(String text) Global
{text less one leading "the ", "a " or "an " (any case: Papyrus String == folds case), so an item name
the LLM passed with its article splices cleanly after "any"; text itself when nothing would be left.}
    Int len = StringUtil.GetLength(text)
    If len > 4 && StringUtil.Substring(text, 0, 4) == "the "
        return StringUtil.Substring(text, 4)
    ElseIf len > 3 && StringUtil.Substring(text, 0, 3) == "an "
        return StringUtil.Substring(text, 3)
    ElseIf len > 2 && StringUtil.Substring(text, 0, 2) == "a "
        return StringUtil.Substring(text, 2)
    EndIf
    return text
EndFunction

; =============================================================================
; CONTAINER LOOKUP BY REFID
; =============================================================================

ObjectReference Function GetContainerByRefID(String refIdStr)
{Convert a RefID string to an ObjectReference. Decimal format only.}
    if refIdStr == ""
        return None
    endif

    int refId = refIdStr as int
    if refId == 0 && refIdStr != "0"
        Debug.Trace("[SeverActions_Loot] Failed to parse RefID as decimal: " + refIdStr)
        return None
    endif
    
    Form foundForm = Game.GetFormEx(refId)
    if !foundForm
        Debug.Trace("[SeverActions_Loot] GetFormEx returned None for RefID: " + refIdStr)
        return None
    endif
    
    ObjectReference containerRef = foundForm as ObjectReference
    if !containerRef
        Debug.Trace("[SeverActions_Loot] Form is not an ObjectReference: " + refIdStr)
        return None
    endif
    
    return containerRef
EndFunction

; =============================================================================
; ACTION HANDLERS
; =============================================================================

; --- PickUpItem by name/type ---

Bool Function PickUpItem_IsEligible(Actor akActor, String itemType) Global
{Check if actor can pick up a nearby item matching the given name/type.}
    if !akActor || akActor.IsDead() || akActor.IsInCombat()
        return false
    endif

    return SeverActionsNative.FindNearbyItemOfType(akActor, itemType, 1000.0) != None
EndFunction

Function PickUpItem_Execute(Actor akActor, String itemType)
{Pick up a nearby item matching the given name/type.}
    if !akActor || itemType == ""
        return
    endif

    ObjectReference nearbyItem = SeverActionsNative.FindNearbyItemOfType(akActor, itemType, 1000.0)

    if nearbyItem
        Form itemBase = nearbyItem.GetBaseObject()
        String itemName = itemBase.GetName()

        if WalkToReference(akActor, nearbyItem)
            if IdlePickUpItem
                PlayAnimationAndWait(akActor, IdlePickUpItem, 1.5)
            endif
            ; Owned: silent native pickup plus the SA tracked bounty if witnessed.
            ; Never Activate an owned ref: the vanilla theft alarm bounties the
            ; PLAYER, even for a follower's pickup. Unowned: Activate, which keeps
            ; enchant/temper extras and has no crime to raise.
            if SeverActionsNativeExt.IsRefOwnedByNonPlayer(nearbyItem)
                SeverActionsNativeExt.PickUpItemSilent(akActor, nearbyItem)
                ApplyTheftBounty(akActor, "the " + itemName)
            else
                nearbyItem.Activate(akActor)
            endif
            ResetToDefaultIdle(akActor)
            SkyrimNetApi.RegisterEvent("item_picked_up", akActor.GetDisplayName() + " picked up " + itemName, akActor, None)
        else
            SkyrimNetApi.RegisterEvent("item_unreachable", akActor.GetDisplayName() + " couldn't reach " + itemName, akActor, None)
        endif
    else
        SkyrimNetApi.RegisterEvent("item_not_found", akActor.GetDisplayName() + " couldn't find any " + _StripLeadingArticle(itemType) + " nearby", akActor, None)
    endif
EndFunction

; =============================================================================
; ACTION: LootContainer - resolve once, then retain the same reference
; =============================================================================

Bool Function LootContainer_IsEligible(Actor akActor, String containerName, String containerRefID = "") Global
    ObjectReference[] matches = SeverActionsNativeExt2.Container_Candidates(akActor, containerName, containerRefID)
    return matches && matches.Length == 1
EndFunction

ObjectReference Function _ResolveContainerTarget(Actor akActor, String containerName, String containerRefID)
    ObjectReference[] matches = SeverActionsNativeExt2.Container_Candidates(akActor, containerName, containerRefID)
    if StringUtil.Find(containerName, "0x") == 0
        ; SkyrimNet 1.5 names the container by its ID, which is nothing to say aloud.
        containerName = "container"
    endif
    if !matches || matches.Length == 0
        SkyrimNetApi.RegisterEvent("container_not_found", akActor.GetDisplayName() + " couldn't locate that " + containerName + " nearby. Check the current Nearby Objects before trying again.", akActor, None)
    elseif matches.Length > 1
        SkyrimNetApi.RegisterEvent("container_not_found", "Several nearby containers match " + containerName + ". Clarify which one by location, then use its containerRefID from Nearby Objects.", akActor, None)
    else
        return matches[0]
    endif
    return None
EndFunction

String Function _NearestContainerID(Actor akActor, String containerName)
    {For the Actions page, which sends only a name: among several matches, the nearest.}
    ObjectReference[] matches = SeverActionsNativeExt2.Container_Candidates(akActor, containerName, "")
    if matches && matches.Length > 1
        return SeverActionsNativeExt2.Container_Identity(akActor, matches[0], false, false)
    endif
    return ""
EndFunction

Bool Function _ContainerReady(Actor akActor, ObjectReference akContainer, String displayName, Bool requireOpen)
    if SeverActionsNativeExt2.Container_Identity(akActor, akContainer, true, requireOpen) != ""
        return true
    endif
    SkyrimNetApi.RegisterEvent("container_unreachable", akActor.GetDisplayName() + " can no longer access " + displayName, akActor, None)
    return false
EndFunction

Function LootContainer_Execute(Actor akActor, String containerName, String itemsToTake, String containerRefID = "")
    if !akActor || containerName == ""
        return
    endif
    ObjectReference akContainer = _ResolveContainerTarget(akActor, containerName, containerRefID)
    if !akContainer
        return
    endif
    String targetID = SeverActionsNativeExt2.Container_Identity(akActor, akContainer, false, false)
    if targetID == ""
        return
    endif
    String displayName = akContainer.GetBaseObject().GetName() + " [containerRefID: " + targetID + "]"
    Debug.Trace("[SeverActions_Loot] " + akActor.GetDisplayName() + " looting container: " + displayName)
    LootRef_Helper(akActor, akContainer, None, 2.5, displayName, "container", "took", itemsToTake)
EndFunction

Bool Function TryPickLock(Actor akActor, ObjectReference akContainer, String displayName)
    {One lockpicking attempt; true when the lock is open. Key-only locks (level
     255) never yield. Chance = 30 + Lockpicking - lock level, clamped 5..95;
     success unlocks the ref for good. Raises no vanilla crime either way.}
    Int lockLevel = akContainer.GetLockLevel()
    if lockLevel >= 255
        SkyrimNetApi.RegisterEvent("container_locked", \
            akActor.GetDisplayName() + " tried " + displayName + ", but it needs its key: no pick will turn that lock.", akActor, None)
        return false
    endif
    ; Vanilla IdleLockPick, by FormID so no ESP fill is needed; plays whatever the roll's outcome.
    Idle lockIdle = Game.GetFormFromFile(0x000BB051, "Skyrim.esm") as Idle
    if lockIdle
        PlayAnimationAndWait(akActor, lockIdle, 3.0)
        ResetToDefaultIdle(akActor)
        Utility.Wait(0.2)
    endif
    if !_ContainerReady(akActor, akContainer, displayName, false)
        return false
    endif
    if !akContainer.IsLocked()
        return true
    endif
    if akContainer.GetLockLevel() != lockLevel
        SkyrimNetApi.RegisterEvent("container_locked", "The lock on " + displayName + " has changed.", akActor, None)
        return false
    endif
    Int skill = akActor.GetAV("Lockpicking") as Int
    Int chance = 30 + skill - lockLevel
    if chance < 5
        chance = 5
    elseif chance > 95
        chance = 95
    endif
    if Utility.RandomInt(0, 99) < chance
        akContainer.Lock(false)
        SkyrimNetApi.RegisterEvent("lock_picked", \
            akActor.GetDisplayName() + " worked the lock on " + displayName + " open.", akActor, None)
        return true
    endif
    SkyrimNetApi.RegisterEvent("lockpick_failed", \
        akActor.GetDisplayName() + " tried to pick the lock on " + displayName + " and couldn't turn it.", akActor, None)
    return false
EndFunction

; =============================================================================
; ACTIONS: SearchContainer / SearchCorpse - reveal the contents, take nothing
; =============================================================================

Function SearchContainer_Execute(Actor akActor, String containerName, String containerRefID = "")
    if !akActor || containerName == ""
        return
    endif
    ObjectReference akContainer = _ResolveContainerTarget(akActor, containerName, containerRefID)
    if !akContainer
        return
    endif
    String targetID = SeverActionsNativeExt2.Container_Identity(akActor, akContainer, false, false)
    if targetID == ""
        return
    endif
    String displayName = akContainer.GetBaseObject().GetName() + " [containerRefID: " + targetID + "]"
    if !WalkToReference(akActor, akContainer)
        SkyrimNetApi.RegisterEvent("container_unreachable", akActor.GetDisplayName() + " couldn't reach " + displayName, akActor, None)
        return
    endif
    if !_ContainerReady(akActor, akContainer, displayName, false)
        return
    endif
    if akContainer.IsLocked()
        if !TryPickLock(akActor, akContainer, displayName)
            return
        endif
    endif
    PlayAnimationAndWait(akActor, _SearchIdle(akActor, akContainer), 2.5)
    ResetToDefaultIdle(akActor)
    if !_ContainerReady(akActor, akContainer, displayName, true)
        return
    endif
    _FireSearchEvent(akActor, akContainer, displayName, "container_searched", "searches")
EndFunction

Function SearchCorpse_Execute(Actor akActor, String corpseName)
    {Pat down a corpse and describe what it carries as an event.}
    if !akActor || corpseName == ""
        return
    endif
    Actor akCorpse = SeverActionsNativeExt.FindNearestDeadByName(akActor, corpseName, 4096.0)
    if !akCorpse || !akCorpse.IsDead()
        SkyrimNetApi.RegisterEvent("corpse_not_found", akActor.GetDisplayName() + " couldn't find " + corpseName, akActor, None)
        return
    endif
    String displayName = akCorpse.GetDisplayName()
    if !WalkToReference(akActor, akCorpse)
        SkyrimNetApi.RegisterEvent("corpse_unreachable", akActor.GetDisplayName() + " couldn't reach " + displayName, akActor, None)
        return
    endif
    if IdleLootBody
        PlayAnimationAndWait(akActor, IdleLootBody, 3.0)
    endif
    ResetToDefaultIdle(akActor)
    _FireSearchEvent(akActor, akCorpse, displayName, "corpse_searched", "searches the body of")
EndFunction

Function _FireSearchEvent(Actor akActor, ObjectReference akSource, String displayName, String eventKind, String verb)
    {Shared tail of the Search actions: the contents event.}
    String contents = SeverActionsNativeExt.Native_Loot_DescribeContents(akSource, 10)
    if contents == ""
        ; SN-EVENT: container_searched corpse_searched
        SkyrimNetApi.RegisterEvent(eventKind, akActor.GetDisplayName() + " " + verb + " " + displayName + ": nothing there worth taking.", akActor, None)
    else
        ; SN-EVENT: container_searched corpse_searched
        SkyrimNetApi.RegisterEvent(eventKind, \
            akActor.GetDisplayName() + " " + verb + " " + displayName + ". Inside: " + contents + ".", \
            akActor, None)
    endif
EndFunction

; =============================================================================
; ACTION: LootCorpse - Loot a dead actor by name
; =============================================================================

Bool Function LootCorpse_IsEligible(Actor akActor, String corpseName) Global
    if !akActor || akActor.IsDead() || akActor.IsInCombat() || corpseName == ""
        return false
    endif

    ; Nearest DEAD match, so a live same-named actor cannot shadow the corpse.
    Actor akCorpse = SeverActionsNativeExt.FindNearestDeadByName(akActor, corpseName, 4096.0)
    if !akCorpse || !akCorpse.IsDead()
        return false
    endif

    return akActor.GetDistance(akCorpse) < 4096.0 && akCorpse.GetNumItems() > 0
EndFunction

Function LootCorpse_Execute(Actor akActor, String corpseName, String itemsToTake)
    if !akActor || corpseName == ""
        return
    endif

    Actor akCorpse = SeverActionsNativeExt.FindNearestDeadByName(akActor, corpseName, 4096.0)
    if !akCorpse
        SkyrimNetApi.RegisterEvent("corpse_not_found", akActor.GetDisplayName() + " couldn't find " + corpseName, akActor, None)
        return
    endif

    if !akCorpse.IsDead()
        Debug.Trace("[SeverActions_Loot] LootCorpse: " + corpseName + " is not dead, aborting")
        SkyrimNetApi.RegisterEvent("corpse_not_found", akActor.GetDisplayName() + " won't loot " + corpseName + ", who is still alive", akActor, None)
        return
    endif

    if akActor.GetDistance(akCorpse) > 4096.0
        SkyrimNetApi.RegisterEvent("corpse_unreachable", akActor.GetDisplayName() + " is too far from " + corpseName, akActor, None)
        return
    endif

    String displayName = akCorpse.GetDisplayName()
    LootRef_Helper(akActor, akCorpse, IdleLootBody, 3.0, displayName, "corpse", "looted", itemsToTake)
EndFunction

; Tracked bounty for the theft the last ProcessLoot / PickUpItemSilent recorded -
; the only consequence, as those raise no vanilla crime. No-op unless something
; was stolen, a witness saw it (1500u) and there is a crime faction.
; asWhat completes "was seen stealing ...": "the <item>" or "from <container>".
Function ApplyTheftBounty(Actor akActor, String asWhat)
    if !akActor
        return
    endif
    Int stolenValue = SeverActionsNativeExt.GetLastStolenValue()
    if stolenValue <= 0
        return
    endif
    if !SeverActionsNativeExt.IsTheftWitnessed(akActor, 1500.0)
        return   ; unseen theft is free — the goods stay flagged stolen
    endif
    Faction crimeFaction = SeverActionsNativeExt.GetLastStolenCrimeFaction()
    if !crimeFaction
        return
    endif
    ; The doer carries the bounty: a follower's theft is theirs, not the player's.
    SeverActionsNativeExt.Native_Bounty_ModFor(akActor, crimeFaction, stolenValue)
    SeverActionsNativeExt.Native_Bounty_AddEventFor(akActor, crimeFaction, stolenValue, "theft", SeverActionsNativeExt2.Hold_GetHoldNameForCrime(crimeFaction))
    Debug.Notification(SeverActionsNativeExt2.Native_L10nFmt("loot.bountyGold", ("" + stolenValue), ("" + akActor.GetDisplayName())))
    SkyrimNetApi.RegisterPersistentEvent(akActor.GetDisplayName() + " was seen stealing " + asWhat + ", and now carries a " + stolenValue + " gold bounty for it.", akActor, Game.GetPlayer())
EndFunction

; Shared body of LootContainer_Execute / LootCorpse_Execute: walk, animate, native
; ProcessLoot, then a "<kind>_looted" or "<kind>_unreachable" event.
Function LootRef_Helper(Actor akActor, ObjectReference akTarget, Idle anim, Float animDuration, String displayName, String kind, String verb, String itemsToTake)
    if !akActor || !akTarget
        return
    endif

    if WalkToReference(akActor, akTarget)
        if kind == "container"
            if !_ContainerReady(akActor, akTarget, displayName, false)
                return
            endif
            if akTarget.IsLocked() && !TryPickLock(akActor, akTarget, displayName)
                return
            endif
            anim = _SearchIdle(akActor, akTarget)
        endif
        if anim
            PlayAnimationAndWait(akActor, anim, animDuration)
        endif
        ; End the idle first: ProcessLoot can take a while on a big pile.
        ResetToDefaultIdle(akActor)
        Utility.Wait(0.2)

        if kind == "container" && !_ContainerReady(akActor, akTarget, displayName, true)
            return
        endif
        int itemsTaken = ProcessLootList(akActor, akTarget, itemsToTake)
        String desc = SeverActionsNative.GetLastLootDescription()

        if itemsTaken > 0 && desc != ""
            String suffix = ""
            if itemsTaken >= 30
                ; The description stops at 30 stacks. "all"/"everything" move every stack; the other
                ; modes take at most 30 stacks per call, so more may remain.
                if itemsToTake == "all" || itemsToTake == "everything"
                    suffix = " (and more besides)"
                else
                    suffix = " (as much as they could grab in one go)"
                endif
            endif
            ; SN-EVENT: container_looted corpse_looted
            SkyrimNetApi.RegisterEvent(kind + "_looted", akActor.GetDisplayName() + " " + verb + " " + desc + " from " + displayName + suffix, akActor, None)
            ApplyTheftBounty(akActor, "from " + displayName)
        else
            ; A named-item request gets a specific miss message.
            String nothingMsg = akActor.GetDisplayName() + " found nothing to take from " + displayName
            String mode = ToLowerCase(itemsToTake)
            if mode != "" && mode != "all" && mode != "everything" && mode != "valuables" && mode != "valuable" && mode != "gold" && mode != "septims" && mode != "money"
                nothingMsg = displayName + " had no " + itemsToTake + " for " + akActor.GetDisplayName() + " to take"
            endif
            ; SN-EVENT: container_looted corpse_looted
            SkyrimNetApi.RegisterEvent(kind + "_looted", nothingMsg, akActor, None)
        endif
    else
        ; SN-EVENT: container_unreachable corpse_unreachable
        SkyrimNetApi.RegisterEvent(kind + "_unreachable", akActor.GetDisplayName() + " couldn't reach " + displayName, akActor, None)
    endif
EndFunction

; =============================================================================
; ACTION: GiveItem - hand item(s) to another actor, from the pack or the merchant chest; the
; item text may list several, each for its own recipient (ItemList_Plan)
; =============================================================================

Bool Function GiveItem_IsEligible(Actor akActor, Actor akTarget, String itemName, Int aiCount = 1) Global
    if !akActor || !akTarget || akActor.IsDead() || akActor.IsInCombat()
        return false
    endif
    ; Own pack or merchant stock
    return MerchantHasItem(akActor, itemName)
EndFunction

Function GiveItem_Execute(Actor akActor, Actor akTarget, String itemName, Int aiCount = 1)
{Hands akTarget the items itemName lists (one, or several split at commas, each with an
 optional count and an optional "for <name>" recipient near the giver; ItemList_Plan), from the
 giver's pack or merchant chest, walking to each recipient in turn. One item_given event per
 recipient; what the giver lacks is named in one item_give_failed.}
    _GiveItem(akActor, akTarget, itemName, aiCount, False)
EndFunction

Function _GiveItem(Actor akActor, Actor akTarget, String itemName, Int aiCount, Bool abFromUi)
{GiveItem_Execute's body. The NPC giver walks to each recipient; a recipient walks to the player
 when the player gives, since the player cannot be walked. abFromUi: the player ordered the give
 on the Actions page, so a failure is also a HUD notification.}
    if !akActor || !akTarget || itemName == "" || akActor == akTarget
        Debug.Trace("[SeverActions_Loot] GiveItem refused: giver " + akActor + ", receiver " + akTarget + ", item '" + itemName + "'")
        return
    endif

    if aiCount < 1
        aiCount = 1
    endif

    Bool playerGives = (akActor == Game.GetPlayer())
    String giverName = akActor.GetDisplayName()

    String plan = SeverActionsNativeExt2.ItemList_Plan(akActor, akTarget, itemName, aiCount, 0, True, True)
    If aiCount == 1 && SeverActionsNativeExt2.Json_ArrayCount(plan, "/lines") == 0
        plan = RetrySingleItemPlan(akActor, akTarget, itemName, True, plan)
        If plan == "ambiguous"
            SkyrimNetApi.RegisterEvent("item_give_failed", "More than one item matches the requested name. Ask which one before moving anything.", akActor, akTarget)
            Return
        EndIf
    EndIf
    String missing = SeverActionsNativeExt2.Json_GetString(plan, "/missing")
    Int count = SeverActionsNativeExt2.Json_ArrayCount(plan, "/lines")
    if count <= 0
        ; The whole plan text goes in the trace: an empty count from a plan the native log says has
        ; lines is the case this line exists for.
        Debug.Trace("[SeverActions_Loot] GiveItem: " + giverName + " has no '" + itemName + "' to give (plan " + plan + ")")
        String failText = giverName + " doesn't have " + itemName + " to give"
        if missing != ""
            failText += " - " + missing
        endif
        SkyrimNetApi.RegisterEvent("item_give_failed", failText, akActor, akTarget)
        if abFromUi
            Debug.Notification(SeverActionsNativeExt2.Native_L10nFmt("loot.giveNoItem", giverName, itemName))
        endif
        return
    endif
    Debug.Trace("[SeverActions_Loot] GiveItem: " + giverName + " plans " + count + " line(s) of '" + itemName + "' for " + akTarget.GetDisplayName())

    Form[] items = SeverActionsNativeExt2.ItemList_Items(plan)
    Actor[] takers = SeverActionsNativeExt2.ItemList_Recipients(plan)
    ; Cleared by hand: some SKSE builds ignore CreateBoolArray's fill and leave stray Trues, and a
    ; True here skips the line silently (no walk, no event).
    Bool[] served = Utility.CreateBoolArray(count)
    Int i = 0
    while i < count
        served[i] = False
        ; Someone who died or went away since the plan: the named recipient takes their lines.
        if !takers[i] || takers[i].IsDead()
            takers[i] = akTarget
        endif
        i += 1
    endwhile

    i = 0
    while i < count
        if !served[i]
            Actor taker = takers[i]
            String[] gave = Utility.CreateStringArray(count)
            String[] wanted = Utility.CreateStringArray(count)
            Int movedAny = 0
            Int goldValue = 0
            Actor walker = akActor
            Actor goal = taker
            Idle walkerIdle = IdleGive
            if playerGives
                walker = taker
                goal = akActor
                walkerIdle = IdleTake
            endif
            Bool reached = SeverActions_WalkLib.WalkToReference(walker, goal)
            if reached && walkerIdle
                PlayAnimationAndWait(walker, walkerIdle, 2.0)
            endif
            Int j = i
            while j < count
                if !served[j] && takers[j] == taker
                    served[j] = True
                    String nm = SeverActionsNativeExt2.Json_GetString(plan, "/lines/" + j + "/name")
                    Int n = SeverActionsNativeExt2.Json_GetInt(plan, "/lines/" + j + "/n")
                    wanted[j] = SeverActions_ModuleBase.CountLabel(n, nm)
                    if reached
                        Int moved = SeverActionsNativeExt2.ItemList_HandOver(akActor, taker, items[j], n, True)
                        if moved > 0
                            gave[j] = SeverActions_ModuleBase.CountLabel(moved, nm)
                            If items[j] as Book
                                NoteDocumentTransfer(akActor, taker, items[j], nm)
                            EndIf
                            movedAny += moved
                            goldValue += GetFormValue(items[j]) * moved
                        endif
                    endif
                endif
                j += 1
            endwhile
            if reached
                ResetToDefaultIdle(walker)
            endif

            String takerName = taker.GetDisplayName()
            if movedAny > 0
                ; Auto-debt: a gift from a creditor adds its value to the receiver's debt, through
                ; the economy provider (DR2: items may not name its types); no module, no ledger.
                if goldValue > 0
                    SeverActions_ModuleBase.CallBool("economy", "autoAddToDebt", akActor, taker, "", goldValue)
                endif
                Debug.Trace("[SeverActions_Loot] GiveItem: " + giverName + " gave " + SeverActions_ModuleBase.JoinLabels(gave) + " to " + takerName)
                SkyrimNetApi.RegisterEvent("item_given", giverName + " gave " + SeverActions_ModuleBase.JoinLabels(gave) + " to " + takerName, akActor, taker)
            elseif !reached
                String walkerName = walker.GetDisplayName()
                String goalName = goal.GetDisplayName()
                String purpose = " to give "
                if playerGives
                    purpose = " to take "
                endif
                Debug.Trace("[SeverActions_Loot] GiveItem: " + walkerName + " did not reach " + goalName + " (distance " + (walker.GetDistance(goal) as Int) + ")")
                SkyrimNetApi.RegisterEvent("item_give_failed", walkerName + " couldn't reach " + goalName + purpose + SeverActions_ModuleBase.JoinLabels(wanted), akActor, taker)
                if abFromUi
                    Debug.Notification(SeverActionsNativeExt2.Native_L10nFmt("loot.giveNoReach", walkerName, goalName))
                endif
            else
                Debug.Trace("[SeverActions_Loot] GiveItem: " + giverName + " reached " + takerName + " but moved none of " + SeverActions_ModuleBase.JoinLabels(wanted))
                SkyrimNetApi.RegisterEvent("item_give_failed", giverName + " doesn't have " + SeverActions_ModuleBase.JoinLabels(wanted) + " to give", akActor, taker)
                if abFromUi
                    Debug.Notification(SeverActionsNativeExt2.Native_L10nFmt("loot.giveNoItem", giverName, SeverActions_ModuleBase.JoinLabels(wanted)))
                endif
            endif
        endif
        i += 1
    endwhile

    if missing != ""
        Debug.Trace("[SeverActions_Loot] GiveItem: " + giverName + " could not give everything: " + missing)
        SkyrimNetApi.RegisterEvent("item_give_failed", giverName + " couldn't give everything asked for: " + missing, akActor, akTarget)
    endif
EndFunction

Function DropItem_Execute(Actor akActor, String itemName, Int aiCount = 1)
{Drops at akActor's feet what itemName lists: items by name, several split at commas, each with an
 optional count, and the words weapons, shield and armor for every item of that kind (ItemList_Drop).
 The give idle plays first. One item_dropped event; what was not there or was kept is named in one
 item_drop_failed.}
    if !akActor || itemName == "" || akActor == Game.GetPlayer()
        Debug.Trace("[SeverActions_Loot] DropItem refused: actor " + akActor + ", item '" + itemName + "'")
        return
    endif
    if aiCount < 1
        aiCount = 1
    endif
    String dropperName = akActor.GetDisplayName()
    if IdleGive
        PlayAnimationAndWait(akActor, IdleGive, 2.0)
    endif
    String result = SeverActionsNativeExt2.ItemList_Drop(akActor, itemName, aiCount)
    ResetToDefaultIdle(akActor)
    String dropped = SeverActionsNativeExt2.Json_GetString(result, "/dropped")
    String missing = SeverActionsNativeExt2.Json_GetString(result, "/missing")
    Debug.Trace("[SeverActions_Loot] DropItem: " + dropperName + " dropped '" + dropped + "' of '" + itemName + "'; missing '" + missing + "'")
    if dropped != ""
        SkyrimNetApi.RegisterEvent("item_dropped", dropperName + " dropped " + dropped + " on the ground", akActor, None)
        if missing != ""
            SkyrimNetApi.RegisterEvent("item_drop_failed", dropperName + " couldn't drop everything asked for: " + missing, akActor, None)
        endif
    elseif missing != ""
        SkyrimNetApi.RegisterEvent("item_drop_failed", dropperName + " didn't drop " + itemName + ": " + missing, akActor, None)
    endif
EndFunction

Function GiveItemForm_Execute(Actor akActor, Actor akTarget, Form akItem, Int aiCount = 1)
{Hand a specific item form to akTarget with the give animation, for an item a
 name lookup cannot find (a courier letter retitled at delivery). No walk-up
 (the caller positions the giver) and no auto-debt (a letter or gift must not
 grow a tab).}
    if !akActor || !akTarget || !akItem
        return
    endif
    if aiCount < 1
        aiCount = 1
    endif
    if IdleGive
        PlayAnimationAndWait(akActor, IdleGive, 2.0)
    endif
    Int available = akActor.GetItemCount(akItem)
    Int transferred = aiCount
    if transferred > available
        transferred = available
    endif
    if transferred > 0
        akActor.RemoveItem(akItem, transferred, false, akTarget)
        NoteDocumentTransfer(akActor, akTarget, akItem, akItem.GetName())
    endif
    ResetToDefaultIdle(akActor)
EndFunction

; =============================================================================
; WRITE LETTER - the speaker writes a letter by hand and gives it away
; =============================================================================

Function WriteLetter_Execute(Actor akActor, Actor akTarget, String asMatter, String asPaper = "")
{WriteLetter action: akActor writes asMatter down as a letter for akTarget (asPaper holding "official":
 a writ on fine paper). The DLL has it written; OnLetterWritten hands the note over.}
    If !akActor || !akTarget || akActor == akTarget || asMatter == ""
        Return
    EndIf
    If !SeverActionsNativeExt2.Letter_BeginWriting(akActor, akTarget, asMatter, asPaper)
        Debug.Trace("[SeverActions_Loot] WriteLetter refused for " + akActor.GetDisplayName() + " (writing or just wrote one, someone dead, or no matter)")
    EndIf
EndFunction

Event OnLetterWritten(String eventName, String strArg, Float numArg, Form sender)
{The DLL: the letter sender was writing is in their inventory. strArg = "<note>|<recipient>", FormIDs as
 signed decimals. Hands it over: with the give animation when the writer is free and within reach, since
 the action's gates passed a while ago, else without a gesture.}
    Actor writer = sender as Actor
    Int bar = StringUtil.Find(strArg, "|")
    If !writer || bar < 1
        Return
    EndIf
    Form note = Game.GetFormEx(StringUtil.Substring(strArg, 0, bar) as Int)
    Actor reader = Game.GetFormEx(StringUtil.Substring(strArg, bar + 1) as Int) as Actor
    If !note || !reader
        Return
    EndIf
    Bool byHand = writer.Is3DLoaded() && reader.Is3DLoaded() && !writer.IsDead() && !writer.IsInCombat() \
        && !writer.IsBleedingOut() && writer.GetDistance(reader) <= 600.0 \
        && !SeverActionsNative.Native_IsActorInScene(writer) && !SeverActionsNative.Native_Outfit_IsInAnimationScene(writer)
    If byHand
        GiveItemForm_Execute(writer, reader, note, 1)
    Else
        writer.RemoveItem(note, 1, reader != Game.GetPlayer(), reader)
        NoteDocumentTransfer(writer, reader, note, note.GetName())
    EndIf
EndEvent

; =============================================================================
; TRANSACTION HELPERS - moved to SeverActions_Currency (P5b). Safe-exit stubs
; (M-I, check 20): a save can hold a frame suspended in the old bodies (F7).
; =============================================================================

Form Function ResolveItemForTransaction(Actor akSeller, String itemName) Global
    {Safe-exit stub: moved to SeverActions_Currency.ResolveItemForTransaction (P5b).}
    ; M-I-STUB 3.9.14-beta25 (P5b): moved to SeverActions_Currency, plan B19
    Return None
EndFunction

Int Function GetTransactionAvailableQty(Actor akSeller, Form akItemForm) Global
    {Safe-exit stub: moved to SeverActions_Currency.GetTransactionAvailableQty (P5b).}
    ; M-I-STUB 3.9.14-beta25 (P5b): moved to SeverActions_Currency, plan B19
    Return 0
EndFunction

Int Function TransferItemForTransaction(Actor akSeller, Actor akBuyer, Form akItemForm, Int aiCount = 1)
    {Safe-exit stub: moved to SeverActions_Currency.TransferItemForTransaction (P5b).
     A frame resumed inside the old body reports nothing moved; Currency refunds.}
    ; M-I-STUB 3.9.14-beta25 (P5b): moved to SeverActions_Currency, plan B19
    Return 0
EndFunction

; =============================================================================
; ACTION: TakeItem - the speaker takes item(s) from the player or any NPC
; =============================================================================

Function TakeItem_Execute(Actor akSpeaker, Actor akTarget, String itemName, Int aiCount = 1)
{The speaker walks to the target and takes the items itemName lists (one, or several split at
 commas, each with an optional count; ItemList_Plan) with the take animation. Gold, by name or a
 name that resolves to it, goes through TakeGoldFrom (the LLM often picks this action where
 CollectPayment was meant).}
    if !akSpeaker || !akTarget || itemName == ""
        return
    endif
    if akSpeaker == akTarget
        return
    endif

    if aiCount < 1
        aiCount = 1
    endif

    Bool targetIsPlayer = (akTarget == Game.GetPlayer())
    String speakerName = akSpeaker.GetDisplayName()
    String targetName = akTarget.GetDisplayName()

    String plan = SeverActionsNativeExt2.ItemList_Plan(akTarget, akSpeaker, itemName, aiCount, 0, False, True)
    If aiCount == 1 && SeverActionsNativeExt2.Json_ArrayCount(plan, "/lines") == 0
        plan = RetrySingleItemPlan(akTarget, akSpeaker, itemName, False, plan)
        If plan == "ambiguous"
            SkyrimNetApi.RegisterEvent("take_item_failed", "More than one item matches the requested name. Ask which one before moving anything.", akSpeaker, akTarget)
            Return
        EndIf
    EndIf
    String missing = SeverActionsNativeExt2.Json_GetString(plan, "/missing")
    Int count = SeverActionsNativeExt2.Json_ArrayCount(plan, "/lines")
    if count <= 0
        String failText = speakerName + " couldn't find " + itemName + " in " + targetName + "'s inventory"
        if missing != ""
            failText += " - " + missing
        endif
        SkyrimNetApi.RegisterEvent("take_item_failed", failText, akSpeaker, akTarget)
        return
    endif

    Form[] items = SeverActionsNativeExt2.ItemList_Items(plan)
    Int goldAsked = 0
    Bool anyItem = False
    Int i = 0
    while i < count
        if SeverActionsNativeExt2.Json_GetInt(plan, "/lines/" + i + "/gold") == 1
            goldAsked += SeverActionsNativeExt2.Json_GetInt(plan, "/lines/" + i + "/n")
        else
            anyItem = True
        endif
        i += 1
    endwhile

    if anyItem
        if !SeverActions_WalkLib.WalkToReference(akSpeaker, akTarget)
            SkyrimNetApi.RegisterEvent("take_item_failed", speakerName + " couldn't reach " + targetName + " to take " + itemName, akSpeaker, akTarget)
            return
        endif
        if IdleTake
            PlayAnimationAndWait(akSpeaker, IdleTake, 2.0)
        endif

        String[] took = Utility.CreateStringArray(count)
        String[] noted = Utility.CreateStringArray(count)
        Int takenAny = 0
        i = 0
        while i < count
            if SeverActionsNativeExt2.Json_GetInt(plan, "/lines/" + i + "/gold") != 1
                String nm = SeverActionsNativeExt2.Json_GetString(plan, "/lines/" + i + "/name")
                Int n = SeverActionsNativeExt2.Json_GetInt(plan, "/lines/" + i + "/n")
                Int transferred = SeverActionsNativeExt2.ItemList_HandOver(akTarget, akSpeaker, items[i], n, False)
                if transferred > 0
                    took[i] = SeverActions_ModuleBase.CountLabel(transferred, nm)
                    If items[i] as Book
                        NoteDocumentTransfer(akTarget, akSpeaker, items[i], nm)
                    EndIf
                    noted[i] = nm
                    if transferred > 1
                        noted[i] = nm + " (" + transferred + ")"
                    endif
                    takenAny += transferred
                endif
            endif
            i += 1
        endwhile

        ResetToDefaultIdle(akSpeaker)

        ; The player-target path keeps its older event name, item_taken_from_player.
        if takenAny > 0
            if targetIsPlayer
                Debug.Notification(SeverActionsNativeExt2.Native_L10nFmt("loot.tookItem", ("" + speakerName), SeverActions_ModuleBase.JoinLabels(noted, True)))
                SkyrimNetApi.RegisterEvent("item_taken_from_player", speakerName + " took " + SeverActions_ModuleBase.JoinLabels(took) + " from " + targetName, akSpeaker, akTarget)
            else
                SkyrimNetApi.RegisterEvent("item_taken", speakerName + " took " + SeverActions_ModuleBase.JoinLabels(took) + " from " + targetName, akSpeaker, akTarget)
            endif
        else
            SkyrimNetApi.RegisterEvent("take_item_failed", speakerName + " couldn't take " + itemName + " from " + targetName, akSpeaker, akTarget)
        endif
    endif

    if goldAsked > 0
        TakeGoldFrom(akSpeaker, akTarget, goldAsked)
    endif

    if missing != ""
        SkyrimNetApi.RegisterEvent("take_item_failed", speakerName + " couldn't take everything asked for from " + targetName + ": " + missing, akSpeaker, akTarget)
    endif
EndFunction

Function TakeItemFromPlayer_Execute(Actor akActor, String itemName, Int aiCount = 1)
{TakeItem_Execute with the player as the target: the takeItemFromPlayer verb,
 and user actions still naming this old executionFunctionName.}
    TakeItem_Execute(akActor, Game.GetPlayer(), itemName, aiCount)
EndFunction

Function TakeGoldFrom(Actor akSpeaker, Actor akTarget, Int aiAmount)
{The speaker takes gold from any actor with the take animation. Booked like the
 Currency actions: a ledger row when the player is a party, and the gold pays
 down anything the target owes the speaker.}
    MiscObject goldForm = Game.GetFormFromFile(0x0000000F, "Skyrim.esm") as MiscObject
    if !goldForm
        SkyrimNetApi.RegisterEvent("take_item_failed", akSpeaker.GetDisplayName() + " couldn't take gold from " + akTarget.GetDisplayName(), akSpeaker, akTarget)
        return
    endif

    Bool targetIsPlayer = (akTarget == Game.GetPlayer())

    Int targetGold = akTarget.GetItemCount(goldForm)
    if targetGold <= 0
        SkyrimNetApi.RegisterEvent("take_item_failed", akSpeaker.GetDisplayName() + " tried to take gold but " + akTarget.GetDisplayName() + " has none", akSpeaker, akTarget)
        return
    endif

    if WalkToReference(akSpeaker, akTarget)
        if IdleTake
            PlayAnimationAndWait(akSpeaker, IdleTake, 2.0)
        endif

        Int transferred = aiAmount
        if transferred > targetGold
            transferred = targetGold
        endif

        if transferred > 0
            akTarget.RemoveItem(goldForm, transferred, false, akSpeaker)
            ; The attributed row, right after the move (else it books as an
            ; unattributed "Other"). No double entry: GoldDeltaMonitor's deferred
            ; generic delta is dropped when a RecordEvent of the same amount and
            ; direction lands within LedgerStore's 1.5 s window.
            if targetIsPlayer
                SeverActionsNativeExt.Native_Ledger_RecordEvent(transferred, True, "take_gold", akSpeaker, "", "", 0)
            elseif akSpeaker == Game.GetPlayer()
                SeverActionsNativeExt.Native_Ledger_RecordEvent(transferred, False, "take_gold", akTarget, "", "", 0)
            endif
        endif

        ResetToDefaultIdle(akSpeaker)

        String speakerName = akSpeaker.GetDisplayName()
        if targetIsPlayer
            Debug.Notification(SeverActionsNativeExt2.Native_L10nFmt("loot.tookGold", ("" + speakerName), ("" + transferred)))
            SkyrimNetApi.RegisterEvent("gold_taken_from_player", speakerName + " took " + transferred + " gold from " + akTarget.GetDisplayName(), akSpeaker, akTarget)
        else
            SkyrimNetApi.RegisterEvent("gold_taken", speakerName + " took " + transferred + " gold from " + akTarget.GetDisplayName(), akSpeaker, akTarget)
        endif

        if transferred > 0
            ; Pay down what the target owes the speaker, as CollectPayment does
            ; (economy provider; no module, no debt).
            SeverActions_ModuleBase.CallBool("economy", "reduceDebtByPayment", akSpeaker, akTarget, "", transferred)
        endif
    else
        SkyrimNetApi.RegisterEvent("take_item_failed", akSpeaker.GetDisplayName() + " couldn't reach " + akTarget.GetDisplayName() + " to take gold", akSpeaker, akTarget)
    endif
EndFunction

; =============================================================================
; ACTION: BringItem - NPC picks up a nearby item and brings it to target
; =============================================================================

Bool Function BringItem_IsEligible(Actor akActor, Actor akTarget, String itemType) Global
{Check if actor can bring a nearby item matching the given name/type to the target.}
    if !akActor || !akTarget || akActor.IsDead() || akActor.IsInCombat()
        return false
    endif

    return SeverActionsNative.FindNearbyItemOfType(akActor, itemType, 1000.0) != None
EndFunction

Function BringItem_Execute(Actor akActor, Actor akTarget, String itemType)
{Bring a nearby item matching the given name/type to the target.}
    if !akActor || !akTarget || itemType == ""
        return
    endif

    ObjectReference nearbyItem = SeverActionsNative.FindNearbyItemOfType(akActor, itemType, 1000.0)

    if nearbyItem
        Form itemBase = nearbyItem.GetBaseObject()
        String itemName = itemBase.GetName()

        if WalkToReference(akActor, nearbyItem)
            if IdlePickUpItem
                PlayAnimationAndWait(akActor, IdlePickUpItem, 1.5)
            endif
            ; Owned-item contract: see PickUpItem_Execute. Never AddItem + Disable +
            ; Delete here: it skips the ownership check and strips enchant/temper extras.
            if SeverActionsNativeExt.IsRefOwnedByNonPlayer(nearbyItem)
                SeverActionsNativeExt.PickUpItemSilent(akActor, nearbyItem)
                ApplyTheftBounty(akActor, "the " + itemName)
            else
                nearbyItem.Activate(akActor)
            endif

            if WalkToReference(akActor, akTarget)
                if IdleGive
                    PlayAnimationAndWait(akActor, IdleGive, 2.0)
                endif
                akActor.RemoveItem(itemBase, 1, false, akTarget)
                ResetToDefaultIdle(akActor)
                SkyrimNetApi.RegisterEvent("item_brought", akActor.GetDisplayName() + " brought " + itemName + " to " + akTarget.GetDisplayName(), akActor, akTarget)
            else
                ; Couldn't reach target, but already picked up item - keep it
                ResetToDefaultIdle(akActor)
                SkyrimNetApi.RegisterEvent("target_unreachable", akActor.GetDisplayName() + " picked up " + itemName + " but couldn't reach " + akTarget.GetDisplayName(), akActor, akTarget)
            endif
        else
            SkyrimNetApi.RegisterEvent("item_unreachable", akActor.GetDisplayName() + " couldn't reach " + itemName, akActor, None)
        endif
    else
        SkyrimNetApi.RegisterEvent("item_not_found", akActor.GetDisplayName() + " couldn't find any " + _StripLeadingArticle(itemType) + " nearby", akActor, None)
    endif
EndFunction

; =============================================================================
; LOOT PROCESSING - native ProcessLoot; read GetLastLootDescription() right after
; for the event text.
; =============================================================================

int Function ProcessLootList(Actor akActor, ObjectReference akSource, String itemsToTake)
    if !akActor || !akSource
        return 0
    endif

    return SeverActionsNative.ProcessLoot(akActor, akSource, itemsToTake, 30)
EndFunction

; =============================================================================
; VALUE HELPERS
; =============================================================================

int Function GetFormValue(Form akForm) Global
    return SeverActionsNative.GetFormGoldValue(akForm)
EndFunction

; =============================================================================
; INVENTORY HELPERS
; =============================================================================

Bool Function ActorHasItemByName(Actor akActor, String itemName) Global
    Form f = GetItemFormByName(akActor, itemName)
    return f != None && akActor.GetItemCount(f) > 0
EndFunction

Form Function GetItemFormByName(Actor akActor, String itemName) Global
    return SeverActionsNative.FindItemByName(akActor, itemName)
EndFunction

Int Function TransferItemByName(Actor akFrom, Actor akTo, String itemName, Int aiCount = 1) Global
    Form f = GetItemFormByName(akFrom, itemName)
    if f
        Int available = akFrom.GetItemCount(f)
        Int toTransfer = aiCount
        if toTransfer > available
            toTransfer = available
        endif
        if toTransfer > 0
            akFrom.RemoveItem(f, toTransfer, true, akTo)
            return toTransfer
        endif
    endif
    return 0
EndFunction

; =============================================================================
; MERCHANT CHEST HELPERS
; =============================================================================

ObjectReference Function GetMerchantContainer(Actor akMerchant) Global
{The actor's merchant chest, or the actor itself when no vendor faction has one
(callers read that as "personal inventory"). Cached 5 s per actor in native.}
    if !akMerchant
        return None
    endif
    ObjectReference vendorChest = SeverActionsNative.GetMerchantContainer(akMerchant)
    if vendorChest
        return vendorChest
    endif
    return akMerchant
EndFunction

Form Function FindItemInContainer(ObjectReference akContainer, String itemName) Global
{Find an item by name in a container's inventory.}
    return SeverActionsNative.FindItemInContainer(akContainer, itemName)
EndFunction

Form Function FindItemInMerchantStock(Actor akMerchant, String itemName) Global
{Find an item in merchant's personal inventory OR their merchant chest.}
    if !akMerchant || itemName == ""
        return None
    endif

    Form personalItem = GetItemFormByName(akMerchant, itemName)
    if personalItem && akMerchant.GetItemCount(personalItem) > 0
        return personalItem
    endif

    ObjectReference merchantChest = GetMerchantContainer(akMerchant)
    if merchantChest && merchantChest != akMerchant
        return FindItemInContainer(merchantChest, itemName)
    endif
    
    return None
EndFunction

Bool Function MerchantHasItem(Actor akMerchant, String itemName) Global
{Check if merchant has item in personal inventory or merchant chest.}
    return FindItemInMerchantStock(akMerchant, itemName) != None
EndFunction

; =============================================================================
; ACTION: UseItem - eat, drink or use a consumable from the pack or merchant chest
; =============================================================================

Bool Function UseItem_IsEligible(Actor akActor, String itemName) Global
    if !akActor || akActor.IsDead() || itemName == ""
        return false
    endif

    Form itemForm = FindItemInMerchantStock(akActor, itemName)
    if !itemForm
        return false
    endif

    if !IsConsumable(itemForm)
        return false
    endif
    
    return true
EndFunction

Function UseItem_Execute(Actor akActor, String itemName)
    if !akActor || itemName == ""
        return
    endif

    ; Own pack first, then the merchant chest. Only a potion, food or an ingredient is used up: anything else
    ; (a book, a soul gem, gear) would record a "used" event for what did not happen.
    Form itemForm = GetItemFormByName(akActor, itemName)
    if itemForm && !IsConsumable(itemForm)
        itemForm = None
    endif

    if !itemForm || akActor.GetItemCount(itemForm) <= 0
        ObjectReference merchantChest = GetMerchantContainer(akActor)
        if merchantChest && merchantChest != akActor
            itemForm = FindItemInContainer(merchantChest, itemName)
            if itemForm && !IsConsumable(itemForm)
                itemForm = None
            endif
            if itemForm && merchantChest.GetItemCount(itemForm) > 0
                ; Into their pack, where EquipItem can consume it
                merchantChest.RemoveItem(itemForm, 1, true, akActor)
            else
                Debug.Trace("[SeverActions_Loot] UseItem: Could not find item '" + itemName + "' in merchant stock")
                return
            endif
        else
            Debug.Trace("[SeverActions_Loot] UseItem: Could not find item '" + itemName + "' in " + akActor.GetDisplayName() + "'s inventory")
            return
        endif
    endif

    if akActor.GetItemCount(itemForm) <= 0
        Debug.Trace("[SeverActions_Loot] UseItem: " + akActor.GetDisplayName() + " doesn't have " + itemName)
        return
    endif
    
    _ConsumeItem(akActor, itemForm, false)
EndFunction

Function UseItemForm_Execute(Actor akActor, Form itemForm)
    {The Inventory page's Eat / Drink: consume this exact item from the actor's own pack. The effect lands at
     once (the page refreshes from the count) and a follower's animation plays after it.}
    if !akActor || !itemForm
        return
    endif
    ; A second press of the same item before the first lands is refused: EquipItem adds an item the actor no
    ; longer holds, so it would be a second drink. Nothing yields between the test and the stamp, so a second
    ; stack cannot pass between them; the window is checked from both ends so a stamp from an earlier session
    ; (real time restarts at launch) never holds.
    Float now = Utility.GetCurrentRealTime()
    if akActor == _pageConsumeActor && itemForm == _pageConsumeItem && now < _pageConsumeUntil && _pageConsumeUntil - now <= 1.5
        Debug.Trace("[SeverActions_Loot] UseItemForm: " + itemForm + " already being used by " + akActor)
        return
    endif
    _pageConsumeActor = akActor
    _pageConsumeItem = itemForm
    _pageConsumeUntil = now + 1.5
    if akActor.IsDead() || akActor.GetItemCount(itemForm) <= 0 || !IsConsumable(itemForm)
        Debug.Trace("[SeverActions_Loot] UseItemForm: refused for " + akActor + " / " + itemForm)
        return
    endif
    _ConsumeItem(akActor, itemForm, true)
EndFunction

Function _ConsumeItem(Actor akActor, Form itemForm, Bool abFromInventoryPage)
    {Consume one itemForm from akActor's pack, tell Survival and SkyrimNet. A spoken action plays the eat or
     drink idle before the effect; the Inventory page's gets the effect and a page refresh first, then the
     idle. The player gets no idle: the inventory never animates them.}
    Bool animate = akActor != Game.GetPlayer()
    String actualItemName = itemForm.GetName()
    Debug.Trace("[SeverActions_Loot] UseItem: " + akActor.GetDisplayName() + " consuming " + actualItemName)

    Potion potionForm = itemForm as Potion
    Ingredient ingredientForm = itemForm as Ingredient
    Bool isFood = !potionForm || potionForm.IsFood()

    if animate && !abFromInventoryPage
        PlayConsumeAnimation(akActor, isFood, itemForm)
    endif

    ; EquipItem consumes it: effects applied, item removed (an ingredient also teaches its first effect)
    ; Reserve this equip before it can fire. Our ateFood verb owns exactly this meal.
    if animate && isFood
        SeverActionsNativeExt2.Survival_ExpectUse(akActor, itemForm)
    endif
    akActor.EquipItem(itemForm, false, true)

    if potionForm
        if isFood
            ; Survival owns hunger; it hears the meal through its verb
            SeverActionsNativeExt2.Verb_Send("survival", "ateFood", "||" + itemForm.GetFormID(), akActor)
            SkyrimNetApi.RegisterEvent("item_consumed", SeverActionsNativeExt2.Survival_MealText("ate", actualItemName, akActor.GetDisplayName(), "", 0), akActor, None)
        elseif potionForm.IsPoison()
            SkyrimNetApi.RegisterEvent("item_consumed", akActor.GetDisplayName() + " drank " + actualItemName + " - and it was poison", akActor, None)
        else
            ; Other potions and drinks still sate hunger slightly
            SeverActionsNativeExt2.Verb_Send("survival", "drank", "||" + itemForm.GetFormID(), akActor)
            SkyrimNetApi.RegisterEvent("item_consumed", akActor.GetDisplayName() + " drank " + actualItemName, akActor, None)
        endif
    elseif ingredientForm
        ; A raw ingredient counts as food (Survival picks the amount)
        SeverActionsNativeExt2.Verb_Send("survival", "ateFood", "||" + itemForm.GetFormID(), akActor)
        SkyrimNetApi.RegisterEvent("item_consumed", akActor.GetDisplayName() + " ate raw " + actualItemName, akActor, None)
    else
        SkyrimNetApi.RegisterEvent("item_consumed", akActor.GetDisplayName() + " used " + actualItemName, akActor, None)
    endif

    if abFromInventoryPage
        ; The new count before the idle's waits. The gatherer parses a negative FormID back to its 32 bits and
        ; skips this when the page has moved on to another actor.
        SeverActionsNative.Magelight_RefreshPage("inventory|" + akActor.GetFormID())
    endif

    if animate
        if abFromInventoryPage
            PlayConsumeAnimation(akActor, isFood, itemForm)
        endif
        ResetToDefaultIdle(akActor)
    endif
EndFunction

Bool Function IsConsumable(Form akForm) Global
    return SeverActionsNative.IsConsumable(akForm)
EndFunction

; TaberuAnimation (Eating Animations and Sounds) when installed, else the basic idles.
Function PlayConsumeAnimation(Actor akActor, Bool isFood, Form itemForm = None)
    if !akActor
        return
    endif

    if IdleForceDefaultState
        akActor.PlayIdle(IdleForceDefaultState)
        Utility.Wait(0.2)
    endif

    if itemForm && SeverActions_EatingAnimations.IsInstalled()
        if SeverActions_EatingAnimations.PlayEatingAnimation(akActor, itemForm)
            ; The spell cleans up in its OnEffectFinish; just wait out its duration
            float duration = SeverActions_EatingAnimations.GetAnimationDuration(itemForm)
            Utility.Wait(duration)
            return
        endif
    endif

    if isFood && IdleEatSoup
        akActor.PlayIdle(IdleEatSoup)
        Utility.Wait(2.0)
    elseif !isFood && IdleDrinkPotion
        akActor.PlayIdle(IdleDrinkPotion)
        Utility.Wait(1.5)
    else
        Utility.Wait(0.5)
    endif
EndFunction

; =============================================================================
; ACTION: ReadBook - read a book from the NPC's pack or the player's
; =============================================================================

Bool Function ReadBook_IsEligible(Actor akActor, String bookName)
{True when the actor can read the named book (any book when empty). False
while someone is already reading, unless that session has timed out. No
caller: ReadBook_Execute does the same reclaim.}
    if !akActor || akActor.IsDead() || akActor.IsInCombat()
        return false
    endif

    if BookReader != None
        ; Reclaim a stale session past its timeout
        if BookReadingStartTime > 0.0
            Float elapsed = Utility.GetCurrentRealTime() - BookReadingStartTime
            if elapsed > BookReadingTimeout
                Debug.Trace("[SeverActions_Loot] ReadBook: Timeout reached, clearing stale reading state")
                ClearBookReadingState()
            else
                return false
            endif
        else
            return false
        endif
    endif

    if bookName == ""
        return SeverActionsNative.HasBooks(akActor) || SeverActionsNative.HasBooks(Game.GetPlayer())
    endif

    ; Their pack first, then the player's (borrowed in place, see ReadBook_Execute)
    Form bookForm = SeverActionsNative.FindBookInInventory(akActor, bookName)
    if !bookForm
        bookForm = SeverActionsNative.FindBookInInventory(Game.GetPlayer(), bookName)
    endif
    return bookForm != None
EndFunction

Bool Function _IsBookTitle(Actor holder, Form bookForm, String title)
{True when title is the book's whole title, the record's or the holder's copy's own, ignoring case.}
    Return bookForm.GetName() == title || SeverActionsNativeExt2.GetCustomItemName(holder, bookForm) == title
EndFunction

Function ReadBook_Execute(Actor akActor, String bookName)
{Enter reading mode: the book text goes to StorageUtil for the reading prompt,
which shapes the NPC's next lines, and OnChronoTick_Loot nudges them to keep
going. A diary opens the diary viewer instead when the interface is available.}
    if !akActor || akActor.IsDead()
        return
    endif

    ; Already reading: the prompt is driving it, unless that session is stale. A viewer
    ; claim (no reading key yet) is live while the player still has its viewer open.
    if BookReader != None
        Bool liveViewer = StorageUtil.GetIntValue(BookReader, "SeverActions_ReadingBook", 0) == 0 && SeverActionsNative.Magelight_IsDiaryViewerOpen()
        if !liveViewer && BookReadingStartTime > 0.0 && (Utility.GetCurrentRealTime() - BookReadingStartTime) > BookReadingTimeout
            Debug.Trace("[SeverActions_Loot] ReadBook: clearing a stale reading session")
            ClearBookReadingState()
        else
            Debug.Trace("[SeverActions_Loot] ReadBook: Already in reading mode, ignoring duplicate execute")
            return
        endif
    endif

    ; Their pack first, then the player's. Reading is non-destructive, so a
    ; player's book is read in place, no transfer. The find tells the DLL whose copy
    ; the text below is read from (a quest letter's names are the copy's).
    Form bookForm = None
    Bool borrowed = false
    if bookName != ""
        Actor lender = Game.GetPlayer()
        bookForm = SeverActionsNative.FindBookInInventory(akActor, bookName)
        if !bookForm || !_IsBookTitle(akActor, bookForm, bookName)
            ; The player's book of exactly this title wins over a longer title in the reader's own pack.
            Form lent = SeverActionsNative.FindBookInInventory(lender, bookName)
            if lent && (!bookForm || _IsBookTitle(lender, lent, bookName))
                bookForm = lent
                borrowed = true
            elseif bookForm
                bookForm = SeverActionsNative.FindBookInInventory(akActor, bookName)   ; the last find decides whose text is read
            endif
        endif
    endif

    if !bookForm
        String npcName = akActor.GetDisplayName()
        if bookName != ""
            SkyrimNetApi.RegisterEvent("book_not_found", npcName + " looked for '" + bookName + "' but neither they nor " + Game.GetPlayer().GetDisplayName() + " is carrying it", akActor, None)
        else
            SkyrimNetApi.RegisterEvent("book_not_found", npcName + " has no books to read", akActor, None)
        endif
        return
    endif

    ; A quest-made copy has a name of its own ("Letter from Aventus"), which the find worked out;
    ; the record's name still holds the tag ("Letter from <Alias=Enemy>").
    String actualBookName = bookForm.GetName()
    Actor bookHolder = akActor
    if borrowed
        bookHolder = Game.GetPlayer()
    endif
    String copyName = SeverActionsNativeExt2.GetCustomItemName(bookHolder, bookForm)
    if copyName != ""
        actualBookName = copyName
    endif
    String npcName = akActor.GetDisplayName()

    ; A "'s Diary" title opens the diary viewer instead: the player picks one
    ; entry from SkyrimNet's diary DB to be read aloud (OnDiaryEntrySelected).
    if StringUtil.Find(actualBookName, "'s Diary") >= 0
        if SeverActionsNative.Magelight_IsAvailable() && !SeverActionsNative.Magelight_IsDiaryViewerOpen()
            Debug.Trace("[SeverActions_Loot] ReadBook: Diary detected - opening diary viewer for '" + actualBookName + "'")
            SeverActionsNative.Magelight_OpenDiaryViewerForBook(bookForm, akActor)
            ; The open reports nothing: the viewer being open now is the success test
            ; (it opens synchronously, or not at all: no entries, focus held, view not ready).
            if SeverActionsNative.Magelight_IsDiaryViewerOpen()
                ; Claim the reader slot for the selection handler; StartTime lets the
                ; stale-slot reclaim above release it.
                BookReader = akActor
                BookReadingStartTime = Utility.GetCurrentRealTime()
                return
            endif
            Debug.Trace("[SeverActions_Loot] ReadBook: the diary viewer did not open - falling back to normal read")
        else
            Debug.Trace("[SeverActions_Loot] ReadBook: Diary detected but the diary viewer is unavailable - falling back to normal read")
        endif
    endif

    ; The slot is claimed before the text is stored (a frame a part), so a second ReadBook in that time finds
    ; this reading under way. The text goes in before the reading flag below: the prompt never shows half of it.
    BookReader = akActor
    BookReadingStartTime = Utility.GetCurrentRealTime()
    Int textParts = _StoreReadingText(akActor, bookForm)

    if textParts == 0
        BookReader = None
        BookReadingStartTime = 0.0
        SkyrimNetApi.RegisterEvent("book_empty", npcName + " opened " + actualBookName + " but found it blank or unreadable", akActor, None)
        return
    endif

    Debug.Trace("[SeverActions_Loot] ReadBook: " + npcName + " reading '" + actualBookName + "' (" + textParts + " part(s) of text, borrowed=" + borrowed + ")")

    ; A scene beat so both characters know whose book it is
    if borrowed
        SkyrimNetApi.RegisterEvent("book_borrowed", \
            npcName + " borrows '" + actualBookName + "' from " + Game.GetPlayer().GetDisplayName() + "'s pack.", \
            akActor, Game.GetPlayer())
    endif

    ; Read by the prompt on the NPC's next line. SeverActions_ReadingBook:
    ; 1 = verbatim (BookReadMode 0), 2 = summary (BookReadMode 1).
    Int readingModeValue = 1
    if BookReadMode == 1
        readingModeValue = 2
    endif
    StorageUtil.SetIntValue(akActor, "SeverActions_ReadingBook", readingModeValue)
    StorageUtil.SetStringValue(akActor, "SeverActions_ReadingBookTitle", SeverActions_ModuleBase.StorageLine(actualBookName))

    ; The note idle for a note, else the book idle (seated or standing)
    Bool isNote = SeverActionsNative.IsNote(bookForm)
    Bool isSitting = akActor.GetSitState() >= 2  ; 2 = wanting to sit, 3 = sitting
    if isNote && IdleNoteRead
        if IdleForceDefaultState
            akActor.PlayIdle(IdleForceDefaultState)
            Utility.Wait(0.2)
        endif
        akActor.PlayIdle(IdleNoteRead)
    elseif isSitting && IdleBook_ReadingSitting
        akActor.PlayIdle(IdleBook_ReadingSitting)
    elseif IdleBook_Reading
        if IdleForceDefaultState
            akActor.PlayIdle(IdleForceDefaultState)
            Utility.Wait(0.2)
        endif
        akActor.PlayIdle(IdleBook_Reading)
    endif

    String openNarration
    if BookReadMode == 1
        openNarration = "*" + npcName + " opens '" + actualBookName + "' and begins reading through it quietly.*"
    else
        ; Worded so the LLM recites nothing before the text is in its prompt
        openNarration = "*" + npcName + " pulls out '" + actualBookName + "' and leafs through it for the right page - they have not found it yet, so not a word of it can be read or quoted until they do.*"
    endif
    SkyrimNetApi.DirectNarration(openNarration, akActor, None)

    SkyrimNetApi.RegisterPersistentEvent(npcName + " is reading '" + actualBookName + "' aloud.", akActor, None)

    ; Start the auto-continue loop (OnChronoTick_Loot)
    BookReadingLastNarrationTime = Utility.GetCurrentRealTime()
    ChronoArm(BookReadingUpdateInterval)
EndFunction

String Function _ReadingTextKey(Int part)
{The StorageUtil key of part `part` of the text being read: the bare key for part 0, then ...1, ...2.}
    If part <= 0
        Return "SeverActions_ReadingBookText"
    EndIf
    Return "SeverActions_ReadingBookText" + part
EndFunction

Int Function _StoreReadingText(Actor akReader, Form akBook)
{Stores the text akReader is about to read under the reading keys, in parts: akBook's text, or with None
 the diary entry the player picked. A string of 4096 bytes or more in a script makes a save unloadable, so the
 text never crosses whole; prompt 0280 prints the parts one after another. The DLL hands each line break
 over as "<br>", which the prompt turns back: a saved StorageUtil string is cut at a real one. Returns the
 parts stored (0 = no text); a text beyond READING_TEXT_PARTS parts loses its end.}
    Int stored = 0
    Int part = 0
    While part < READING_TEXT_PARTS
        String piece = ""
        ; Past the text's end nothing is asked for: the rest of the pass drops an earlier, longer text's parts.
        If part == stored
            If akBook
                piece = SeverActionsNativeExt2.Book_TextPart(akBook, part)
            Else
                piece = SeverActionsNativeExt2.Magelight_SelectedDiaryPart(part)
            EndIf
        EndIf
        If piece != ""
            StorageUtil.SetStringValue(akReader, _ReadingTextKey(part), piece)
            stored += 1
        Else
            StorageUtil.UnsetStringValue(akReader, _ReadingTextKey(part))
        EndIf
        part += 1
    EndWhile
    If stored == READING_TEXT_PARTS
        Debug.Trace("[SeverActions_Loot] Reading: the text filled all " + READING_TEXT_PARTS + " parts; anything longer is left out")
    EndIf
    Return stored
EndFunction

Function ClearBookReadingState()
{Clear all book reading state. Call when reading finishes or times out.}
    ; The slot is freed before the idle reset, which waits: a new reading started in that wait keeps its own state.
    Actor reader = BookReader
    BookReader = None
    BookReadingStartTime = 0.0
    BookReadingLastNarrationTime = 0.0
    if reader != None
        Debug.Trace("[SeverActions_Loot] ReadBook: Clearing reading state for " + reader.GetDisplayName())
        StorageUtil.UnsetIntValue(reader, "SeverActions_ReadingBook")
        StorageUtil.UnsetStringValue(reader, "SeverActions_ReadingBookTitle")
        Int part = 0
        While part < READING_TEXT_PARTS
            StorageUtil.UnsetStringValue(reader, _ReadingTextKey(part))
            part += 1
        EndWhile
        ResetToDefaultIdle(reader)
    endif
EndFunction

; =============================================================================
; DIARY VIEWER - ENTRY SELECTION
; =============================================================================

Event OnDiaryEntrySelected(string eventName, string strArg, float numArg, Form sender)
{The player picked a diary entry (MagelightDiaryBridge buffers its text natively).
 strArg = NPC name, sender = the reader.}
    Debug.Trace("[SeverActions_Loot] Diary entry selected for '" + strArg + "'")

    String title = SeverActionsNative.Magelight_GetSelectedDiaryTitle()

    if SeverActionsNativeExt2.Magelight_SelectedDiaryPart(0) == ""
        Debug.Trace("[SeverActions_Loot] Diary: Empty content - aborting")
        BookReader = None
        return
    endif

    ; BookReader (set at diary detection) first; the sender if it was cleared since.
    Actor reader = BookReader
    if !reader
        reader = sender as Actor
    endif
    if !reader
        Debug.Trace("[SeverActions_Loot] Diary: Could not resolve reader actor")
        return
    endif

    String npcName = reader.GetDisplayName()
    Debug.Trace("[SeverActions_Loot] Diary: Starting reading - '" + title + "' by " + npcName)

    BookReader = reader
    BookReadingStartTime = Utility.GetCurrentRealTime()

    ; Always verbatim (1): the player picked this entry. The text first, so the prompt never shows half of it.
    _StoreReadingText(reader, None)
    StorageUtil.SetIntValue(reader, "SeverActions_ReadingBook", 1)
    StorageUtil.SetStringValue(reader, "SeverActions_ReadingBookTitle", title)

    Bool isSitting = reader.GetSitState() >= 2
    if isSitting && IdleBook_ReadingSitting
        reader.PlayIdle(IdleBook_ReadingSitting)
    elseif IdleBook_Reading
        if IdleForceDefaultState
            reader.PlayIdle(IdleForceDefaultState)
            Utility.Wait(0.2)
        endif
        reader.PlayIdle(IdleBook_Reading)
    endif

    String openNarration = "*" + npcName + " opens their diary to a specific entry and begins reading it aloud.*"
    SkyrimNetApi.DirectNarration(openNarration, reader, None)

    SkyrimNetApi.RegisterPersistentEvent(npcName + " is reading a diary entry aloud.", reader, None)

    BookReadingLastNarrationTime = Utility.GetCurrentRealTime()
    ChronoArm(BookReadingUpdateInterval)
EndEvent

Function StopReading_Execute(Actor akActor)
{Stop the current book reading session. Can be called by the NPC or externally.}
    if BookReader == None
        return
    endif
    String npcName = BookReader.GetDisplayName()
    ClearBookReadingState()
    SkyrimNetApi.RegisterEvent("book_reading_stopped", npcName + " stopped reading", akActor, None)
EndFunction

; =============================================================================
; BOOK READING AUTO-CONTINUE LOOP
; =============================================================================

Function ChronoArm(Float afSeconds)
    {Arm this script's one-shot chronometer tick (see the Chronometer block in
     SeverActionsNativeExt2.psc): event and callback names unique to this script,
     a re-arm replaces the pending tick, no tick survives a load, and one in-flight
     tick can still land after a clear, so the handler is state-guarded.}
    RegisterForModEvent("SeverActions_Tick_Loot", "OnChronoTick_Loot")
    SeverActionsNativeExt2.Chrono_Request("SeverActions_Tick_Loot", afSeconds)
EndFunction

Event OnChronoTick_Loot(String eventName, String strArg, Float numArg, Form sender)
    ; The reading monitor: nudges the reader on whenever the speech queue goes idle
    if BookReader == None
        return
    endif

    ; Summary mode: 2 min timeout, 30 s of silence before a nudge. The session's own
    ; mode (a diary entry is always verbatim, and the setting can change mid-read).
    Bool isSummaryMode = StorageUtil.GetIntValue(BookReader, "SeverActions_ReadingBook", 0) == 2
    Float activeTimeout = BookReadingTimeout
    Float activeContinueDelay = BookReadingContinueDelay
    if isSummaryMode
        activeTimeout = 120.0
        activeContinueDelay = 30.0
    endif

    Float totalElapsed = Utility.GetCurrentRealTime() - BookReadingStartTime
    if totalElapsed > activeTimeout
        Debug.Trace("[SeverActions_Loot] ReadBook: Auto-continue timeout reached, stopping")
        Actor reader = BookReader
        String npcName = reader.GetDisplayName()
        ClearBookReadingState()
        SkyrimNetApi.RegisterEvent("book_reading_stopped", npcName + " finished reading", reader, None)
        return
    endif

    Int queueSize = SkyrimNetApi.GetSpeechQueueSize()
    Float timeSinceLastNarration = Utility.GetCurrentRealTime() - BookReadingLastNarrationTime

    if queueSize == 0 && timeSinceLastNarration >= activeContinueDelay
        String npcName = BookReader.GetDisplayName()
        String narration
        if isSummaryMode
            narration = "*" + npcName + " shares their thoughts on what they've read.*"
        else
            narration = "*" + npcName + " continues reading aloud.*"
        endif
        SkyrimNetApi.DirectNarration(narration, BookReader, None)
        BookReadingLastNarrationTime = Utility.GetCurrentRealTime()
        Debug.Trace("[SeverActions_Loot] ReadBook: Auto-continue triggered for " + npcName)
    endif

    ChronoArm(BookReadingUpdateInterval)
EndEvent

; =============================================================================
; ANIMATION HELPERS (Non-Global to access properties)
; =============================================================================

Idle Function _SearchIdle(Actor akActor, ObjectReference akContainer)
    {Turns them to the container and returns the idle that fits it: kneeling at a chest, a sack or anything low,
     standing at what is waist-high. None for someone seated or mounted.}
    if akActor.GetSitState() != 0 || akActor.IsOnMount()
        return None
    endif
    akActor.SetAngle(0.0, 0.0, akActor.GetAngleZ() + akActor.GetHeadingAngle(akContainer))
    ; By model, not name, so it holds in every language. A boss chest is taller than a barrel, and a sack's
    ; origin sits mid-mesh, so height alone would have both searched standing.
    String model = akContainer.GetBaseObject().GetWorldModelPath()
    Bool low = StringUtil.Find(model, "chest") >= 0 || StringUtil.Find(model, "sack") >= 0
    if !low && akContainer.GetPositionZ() + akContainer.GetHeight() - akActor.GetPositionZ() >= 70.0
        return Game.GetFormFromFile(0x0006FF0F, "Skyrim.esm") as Idle   ; IdleSearchingTable
    endif
    return Game.GetFormFromFile(0x0006FF14, "Skyrim.esm") as Idle       ; IdleSearchingChest
EndFunction

Function PlayAnimationAndWait(Actor akActor, Idle akIdle, float waitTime = 2.0)
    if !akActor || !akIdle
        return
    endif
    if IdleForceDefaultState
        akActor.PlayIdle(IdleForceDefaultState)
        Utility.Wait(0.2)
    endif
    akActor.PlayIdle(akIdle)
    Utility.Wait(waitTime)
EndFunction

Function ResetToDefaultIdle(Actor akActor)
    {End an idle and hand the actor back to their package. A PlayIdle the graph is not ready for is
     dropped silently, which left looters kneeling, so a standing actor also gets the animation event,
     again once the first has had a moment to land. Not one seated, in bed, mounted or fighting: the
     event stands them up or drops their combat stance.}
    if !akActor
        return
    endif
    if IdleForceDefaultState
        akActor.PlayIdle(IdleForceDefaultState)
    endif
    if akActor.GetSitState() == 0 && akActor.GetSleepState() == 0 && !akActor.IsOnMount() && !akActor.IsInCombat()
        Debug.SendAnimationEvent(akActor, "IdleForceDefaultState")
        Utility.Wait(0.3)
        Debug.SendAnimationEvent(akActor, "IdleForceDefaultState")
    endif
    akActor.EvaluatePackage()
EndFunction

; -----------------------------------------------------------------------------
; Safe-exit stubs (M-I, check 20): removed functions a suspended frame in a save
; may still call (F7). Never remove one; registry fomod/safe_exit_stubs.json.
; -----------------------------------------------------------------------------

Function SetLastLootedItem(Actor akActor, Form akItem, int count)
    {Safe-exit stub for a removed dead function.}
    ; M-I-STUB 3.9.14-beta25 (P3-08): dead code removed by the modular-install audit fix (89ed67cb, 2026-09-13)
EndFunction

; ============================================================================
; M-V VERB DISPATCHER (plan 3.0 M-V, DR10)
; ============================================================================
; Every verb_table.json row dispatched to items arrives as SeverActions_Verb_Items
; with the 8 pipe fields. The ONE script defining OnVerb_Items (F4: a shared
; callback name runs on every script of the form); InitializeDiaryEvents registers it.
Event OnVerb_Items(String eventName, String strArg, Float numArg, Form sender)
    String actionId = SeverActions_ModuleBase.VerbField(strArg, 0)
    String targetName = SeverActions_ModuleBase.VerbField(strArg, 1)
    String target2Name = SeverActions_ModuleBase.VerbField(strArg, 2)
    String strParam = SeverActions_ModuleBase.VerbField(strArg, 3)
    Int intParam = SeverActions_ModuleBase.VerbField(strArg, 4) as Int
    String str2Param = SeverActions_ModuleBase.VerbField(strArg, 5)
    Int targetFid = SeverActions_ModuleBase.VerbField(strArg, 6) as Int
    Int target2Fid = SeverActions_ModuleBase.VerbField(strArg, 7) as Int
    Debug.Trace("[SeverActions_Loot] OnVerb_Items: " + actionId + " target=" + targetName + " target2=" + target2Name \
        + " str=" + strParam + " int=" + intParam + " str2=" + str2Param + " fid=" + targetFid + " fid2=" + target2Fid)

    ; The sender, then the encoded FormID, then the fuzzy name; names are
    ; re-canonicalized to display names for the branches that pass one on.
    Actor target = SeverActions_ModuleBase.VerbActor(sender, targetFid, targetName)
    If !target
        Debug.Trace("[SeverActions_Loot] OnVerb_Items: could not resolve target '" + targetName + "' for " + actionId)
        Return
    EndIf
    targetName = target.GetDisplayName()
    Actor target2 = SeverActions_ModuleBase.VerbActor(None, target2Fid, target2Name)
    If target2
        target2Name = target2.GetDisplayName()
    ElseIf target2Name != ""
        Debug.Trace("[SeverActions_Loot] OnVerb_Items: target2 name '" + target2Name + "' did not resolve to an actor (action=" + actionId + ")")
    EndIf

    ; -- Plunder: the Execute functions apply the owned-item theft contract themselves --
    If actionId == "searchCorpse"
        ; strParam = corpse name - reveal-only, no take.
        SearchCorpse_Execute(target, strParam)

    ElseIf actionId == "searchContainer"
        ; strParam = container name - reveal-only, no take.
        SearchContainer_Execute(target, strParam, _NearestContainerID(target, strParam))

    ElseIf actionId == "lootCorpse"
        ; strParam = corpse name; str2Param ('detail') = items to take.
        String corpseTake = str2Param
        If corpseTake == ""
            corpseTake = "everything"
        EndIf
        LootCorpse_Execute(target, strParam, corpseTake)

    ElseIf actionId == "lootContainer"
        String contTake = str2Param
        If contTake == ""
            contTake = "everything"
        EndIf
        LootContainer_Execute(target, strParam, contTake, _NearestContainerID(target, strParam))

    ElseIf actionId == "pickUpItem"
        PickUpItem_Execute(target, strParam)

    ElseIf actionId == "bringItem"
        ; target2 = the recipient (required by the page).
        If target2
            BringItem_Execute(target, target2, strParam)
        EndIf

    ElseIf actionId == "giveItem"
        ; target = giver, target2 = receiver, strParam = item name, intParam =
        ; count (the Actions page's Count field; 0 = field left blank = 1).
        If target2
            Int giveCount = intParam
            If giveCount < 1
                giveCount = 1
            EndIf
            ; The ambient director sends this verb too, marked in str2: only the page's gives notify.
            _GiveItem(target, target2, strParam, giveCount, str2Param != "ambient")
        EndIf

    ElseIf actionId == "takeItemFromPlayer"
        ; target = NPC taking, strParam = item name, intParam = count
        Int takeCount = intParam
        If takeCount < 1
            takeCount = 1
        EndIf
        TakeItemFromPlayer_Execute(target, strParam, takeCount)

    ElseIf actionId == "readAloud"
        ReadBook_Execute(target, strParam)

    ElseIf actionId == "stopReading"
        StopReading_Execute(target)

    ; -- Magic and property (the items module's sibling scripts, A7) --
    ElseIf actionId == "teachSpell"
        ; target = the teacher; target2 = the student (none named = the player). A named one that did not resolve is
        ; refused, never turned into a lesson for the player.
        SeverActions_SpellTeach teachSys = (Self as Quest) as SeverActions_SpellTeach
        If teachSys
            If target2
                teachSys.TeachSpellTo(target, target2, strParam)
            ElseIf target2Name == ""
                teachSys.TeachSpell(target, strParam)
            EndIf
        EndIf

    ElseIf actionId == "learnSpell"
        SeverActions_SpellTeach learnSys = (Self as Quest) as SeverActions_SpellTeach
        If learnSys
            learnSys.LearnSpell(target, strParam)
        EndIf

    ElseIf actionId == "studySpellTome"
        ; target = the student; intParam = the tome's FormID (the Inventory page's row), else strParam names it.
        SeverActions_SpellTeach studySys = (Self as Quest) as SeverActions_SpellTeach
        If studySys
            If intParam != 0
                studySys.StudyTome(target, Game.GetFormEx(intParam) as Book)
            Else
                studySys.StudySpellTome(target, strParam)
            EndIf
            If target
                SeverActionsNative.Magelight_RefreshPage("inventory|" + target.GetFormID())   ; the Learning view shows the study
            EndIf
        EndIf

    ElseIf actionId == "castSpell"
        ; target = caster (Subject), strParam = spell name, target2 = optional
        ; target NPC (empty/"0" = aimed cast in front of caster)
        SeverActions_SpellCast castSys = (Self as Quest) as SeverActions_SpellCast
        If castSys
            String castTargetName = target2Name
            If castTargetName == ""
                castTargetName = "0"
            EndIf
            castSys.CastSpell_Execute(target, strParam, castTargetName, false, true, true)
        EndIf

    ElseIf actionId == "transferOwnership"
        ; target = NPC giving away ownership (speaker); strParam = property
        ; name (blank = use actor's current location)
        SeverActions_Property propSys = (Self as Quest) as SeverActions_Property
        If propSys
            propSys.TransferOwnership(target, strParam)
        EndIf

    ; -- The ambient director's two item actions (SeverActions_Ambient) --
    ElseIf actionId == "takeItem"
        ; target = the taker, target2 = who holds the item, strParam = item name,
        ; intParam = count (0 = 1).
        If target2
            Int takeAmbientCount = intParam
            If takeAmbientCount < 1
                takeAmbientCount = 1
            EndIf
            TakeItem_Execute(target, target2, strParam, takeAmbientCount)
        EndIf

    ElseIf actionId == "useItem"
        ; target = the user, strParam = the item in their own pack; intParam = its FormID as signed decimal
        ; (the Inventory page's exact row), 0 = resolve strParam by name.
        If intParam != 0
            UseItemForm_Execute(target, Game.GetFormEx(intParam))
        Else
            UseItem_Execute(target, strParam)
        EndIf

    Else
        Debug.Trace("[SeverActions_Loot] OnVerb_Items: unknown actionId '" + actionId + "' (not a row this dispatcher carries)")
    EndIf

    ; Refresh once the verb has run: the DLL's own refresh fires one frame after
    ; routing, before this stack has changed the stores.
    SeverActionsNative.Magelight_RefreshPage("world")
    SeverActionsNative.Magelight_RefreshPage("enterprises")
EndEvent

; Only the most recently passed paper is in focus.
; This slot is independent of BookReader and never starts recitation or narration.
Function ClearTransferredDocument()
    SeverActionsNativeExt2.Chrono_Cancel("SeverActions_TransferredDocumentExpiry")
    UnregisterForModEvent("SeverActions_TransferredDocumentExpiry")
    Actor reader = StorageUtil.GetFormValue(Self, "SeverActions_TransferPreview_Reader") as Actor
    If reader
        StorageUtil.UnsetStringValue(reader, "SeverActions_TransferPreview_Paper")
        StorageUtil.UnsetStringValue(reader, "SeverActions_TransferPreview_Title")
    EndIf
    StorageUtil.UnsetFormValue(Self, "SeverActions_TransferPreview_Reader")
    StorageUtil.UnsetFloatValue(Self, "SeverActions_TransferPreview_Deadline")
EndFunction

Function NoteDocumentTransfer(Actor giver, Actor reader, Form paper, String title)
    If !reader || !(paper as Book)
        Return
    EndIf
    If reader == Game.GetPlayer()
        If StorageUtil.GetFormValue(Self, "SeverActions_TransferPreview_Reader") == giver
            ClearTransferredDocument()
        EndIf
        Return
    EndIf
    If reader.IsDead() || reader.GetItemCount(paper) <= 0
        Return
    EndIf
    ; Skip diaries and ambiguous stacks. Prime quest alias resolution only for the handed copy.
    ClearTransferredDocument()
    If title == "" || SeverActionsNative.StringContains(title, "'s Diary") || reader.GetItemCount(paper) > 1
        Return
    EndIf
    Form found = SeverActionsNative.FindBookInInventory(reader, title)
    If found != paper
        Return
    EndIf
    String shown = SeverActionsNativeExt2.GetCustomItemName(reader, paper)
    If shown != ""
        title = shown
    EndIf
    If SeverActionsNative.StringContains(title, "'s Diary")
        Return
    EndIf
    String body = SeverActionsNativeExt2.Book_TextPart(paper, 0)
    If body == ""
        Return
    EndIf
    ; The body is already packed for StorageUtil. Keep the title separate so
    ; concatenation cannot cut a full-size part. Publish body last.
    StorageUtil.SetFormValue(Self, "SeverActions_TransferPreview_Reader", reader)
    StorageUtil.SetFloatValue(Self, "SeverActions_TransferPreview_Deadline", Utility.GetCurrentRealTime() + 180.0)
    StorageUtil.SetStringValue(reader, "SeverActions_TransferPreview_Title", SeverActions_ModuleBase.StorageLine(title))
    StorageUtil.SetStringValue(reader, "SeverActions_TransferPreview_Paper", body)
    RegisterForModEvent("SeverActions_TransferredDocumentExpiry", "OnTransferredDocumentExpiry")
    SeverActionsNativeExt2.Chrono_Request("SeverActions_TransferredDocumentExpiry", 180.0)
    Debug.Trace("[SeverActions_Loot] Passed document available to " + reader.GetDisplayName())
EndFunction

Event OnTransferredDocumentExpiry(String eventName, String strArg, Float numArg, Form sender)
    Float left = StorageUtil.GetFloatValue(Self, "SeverActions_TransferPreview_Deadline", 0.0) - Utility.GetCurrentRealTime()
    If left > 0.0
        SeverActionsNativeExt2.Chrono_Request("SeverActions_TransferredDocumentExpiry", left)
    Else
        ClearTransferredDocument()
    EndIf
EndEvent


; The short-lived inspection result is independent of
; the transfer preview and of the book-reading session.
Function ClearDocumentInspection()
    SeverActionsNativeExt2.Chrono_Cancel("SeverActions_InspectDocumentExpiry")
    UnregisterForModEvent("SeverActions_InspectDocumentExpiry")
    Actor reader = StorageUtil.GetFormValue(Self, "SeverActions_Inspection_Reader") as Actor
    If reader
        StorageUtil.UnsetStringValue(reader, "SeverActions_Inspection_Status")
        StorageUtil.UnsetStringValue(reader, "SeverActions_Inspection_Title")
        StorageUtil.UnsetStringValue(reader, "SeverActions_Inspection_First")
        StorageUtil.UnsetStringValue(reader, "SeverActions_Inspection_Second")
        StorageUtil.UnsetStringValue(reader, "SeverActions_Inspection_Third")
    EndIf
    StorageUtil.UnsetFormValue(Self, "SeverActions_Inspection_Reader")
    StorageUtil.UnsetFloatValue(Self, "SeverActions_Inspection_Until")
EndFunction

Event OnDocumentInspectionExpiry(String eventName, String strArg, Float numArg, Form sender)
    Float remaining = StorageUtil.GetFloatValue(Self, "SeverActions_Inspection_Until", 0.0) - Utility.GetCurrentRealTime()
    If remaining > 0.0
        SeverActionsNativeExt2.Chrono_Request("SeverActions_InspectDocumentExpiry", remaining)
    Else
        ClearDocumentInspection()
    EndIf
EndEvent

Int Function DocumentTitleScore(String title, String query, Form paper)
    ; Exact titles outrank fragments. A request by type always needs one unique match.
    If title == "" || query == "" || SeverActionsNative.StringContains(title, "'s Diary")
        Return 0
    EndIf
    If query == "document" || query == "paper"
        Return 1
    ElseIf query == "book"
        If !SeverActionsNative.IsNote(paper)
            Return 1
        EndIf
        Return 0
    ElseIf query == "note" || query == "letter"
        If SeverActionsNative.IsNote(paper) || SeverActionsNative.StringContains(title, "letter") || SeverActionsNative.StringContains(title, "note")
            Return 1
        EndIf
        Return 0
    ElseIf SeverActionsNative.StringEquals(title, query)
        Return 4
    ElseIf StringUtil.GetLength(query) >= 3 && SeverActionsNative.StringContains(title, query)
        Return 3
    ElseIf IsSingleSpellingEdit(query, title)
        Return 2
    EndIf
    Return 0
EndFunction

String Function FindInspectionDocument(Actor reader, String query)
    If query == ""
        Return "clarify"
    EndIf
    If !SeverActionsNative.HasBooks(reader)
        Return "missing"
    EndIf
    ; Only inspect the speaking actor's inventory. Skip non-books before resolving display names.
    Int i = reader.GetNumItems()
    Int best = 0
    Int matches = 0
    Form chosen = None
    String title = ""
    While i > 0
        i -= 1
        Form candidate = reader.GetNthForm(i)
        If candidate as Book
            String display = SeverActionsNativeExt2.GetCustomItemName(reader, candidate)
            If display == ""
                display = candidate.GetName()
            EndIf
            Int score = DocumentTitleScore(display, query, candidate)
            If score > best
                matches = 1
                best = score
                chosen = candidate
                title = display
            ElseIf score > 0 && score == best && candidate != chosen
                matches += 1
            EndIf
        EndIf
    EndWhile
    If !chosen || reader.GetItemCount(chosen) <= 0
        Return "missing"
    EndIf
    If matches != 1 || reader.GetItemCount(chosen) != 1
        Return "clarify"
    EndIf
    ; Bind quest substitutions to the carried copy. Do not read a different form on a fuzzy hit.
    Form located = SeverActionsNative.FindBookInInventory(reader, title)
    If located != chosen
        located = SeverActionsNative.FindBookInInventory(reader, chosen.GetName())
        If located != chosen
            Return "unavailable"
        EndIf
    EndIf
    String first = SeverActionsNativeExt2.Book_TextPart(chosen, 0)
    If first == ""
        Return "unavailable"
    EndIf
    ; Keep each packed, UTF-8-safe native segment in its own storage key.
    String second = SeverActionsNativeExt2.Book_TextPart(chosen, 1)
    String third = ""
    String status = "found"
    If second != ""
        third = SeverActionsNativeExt2.Book_TextPart(chosen, 2)
        If third != "" && SeverActionsNativeExt2.Book_TextPart(chosen, 3) != ""
            status = "excerpt"
        EndIf
    EndIf
    If reader.GetItemCount(chosen) != 1
        Return "unavailable"
    EndIf
    StorageUtil.SetStringValue(reader, "SeverActions_Inspection_Title", SeverActions_ModuleBase.StorageLine(title))
    StorageUtil.SetStringValue(reader, "SeverActions_Inspection_First", first)
    If second != ""
        StorageUtil.SetStringValue(reader, "SeverActions_Inspection_Second", second)
    EndIf
    If third != ""
        StorageUtil.SetStringValue(reader, "SeverActions_Inspection_Third", third)
    EndIf
    Return status
EndFunction

Function InspectDocument_Execute(Actor akActor, String bookName)
    If !akActor || akActor == Game.GetPlayer() || akActor.IsDead() || akActor.IsInCombat()
        Return
    EndIf
    If StorageUtil.GetIntValue(akActor, "SeverActions_ReadingBook", 0) != 0
        Return
    EndIf
    ; Refuse an immediate double dispatch. Publish only after the lookup has finished.
    If StorageUtil.GetFloatValue(Self, "SeverActions_Inspection_Until", 0.0) - Utility.GetCurrentRealTime() > 39.0
        Return
    EndIf
    ClearDocumentInspection()
    StorageUtil.SetFloatValue(Self, "SeverActions_Inspection_Until", Utility.GetCurrentRealTime() + 45.0)
    StorageUtil.SetFormValue(Self, "SeverActions_Inspection_Reader", akActor)
    RegisterForModEvent("SeverActions_InspectDocumentExpiry", "OnDocumentInspectionExpiry")
    SeverActionsNativeExt2.Chrono_Request("SeverActions_InspectDocumentExpiry", 45.0)
    String outcome = FindInspectionDocument(akActor, SeverActionsNative.TrimString(bookName))
    If StorageUtil.GetFormValue(Self, "SeverActions_Inspection_Reader") != akActor
        Return
    EndIf
    StorageUtil.SetStringValue(akActor, "SeverActions_Inspection_Status", outcome)
    ; Only the fact of checking goes in public history. Target the original NPC and player.
    Int err = SkyrimNetApi.DirectNarration(akActor.GetDisplayName() + " checks their pack for the document in question.", akActor, Game.GetPlayer())
    Debug.Trace("[SeverActions_Loot] InspectDocument outcome=" + outcome + " narration=" + err)
    If err != 0
        ClearDocumentInspection()
    EndIf
EndFunction

; Try one spelling edit only on a failed single-name request.
; Keep punctuation, word boundaries, numbers and the initial letter intact.
Bool Function IsAsciiLetter(String value)
    Int ch = StringUtil.AsOrd(value)
    Return (ch >= 65 && ch <= 90) || (ch >= 97 && ch <= 122)
EndFunction

Bool Function IsSingleSpellingEdit(String query, String title)
    Int n = StringUtil.GetLength(query)
    Int size = StringUtil.GetLength(title)
    If n < 8 || size < 8 || n > 96 || size > 96 || n > size + 1 || size > n + 1
        Return False
    EndIf
    Int i = 0
    While i < n && i < size && StringUtil.GetNthChar(query, i) == StringUtil.GetNthChar(title, i)
        i += 1
    EndWhile
    If i == 0 || (i == n && i == size)
        Return False
    EndIf
    If n > size
        Return IsAsciiLetter(StringUtil.GetNthChar(query, i)) && (i == size || StringUtil.Substring(query, i + 1) == StringUtil.Substring(title, i))
    ElseIf size > n
        Return IsAsciiLetter(StringUtil.GetNthChar(title, i)) && (i == n || StringUtil.Substring(title, i + 1) == StringUtil.Substring(query, i))
    EndIf
    String x = StringUtil.GetNthChar(query, i)
    String y = StringUtil.GetNthChar(title, i)
    If !IsAsciiLetter(x) || !IsAsciiLetter(y)
        Return False
    EndIf
    If i + 1 == n || StringUtil.Substring(query, i + 1) == StringUtil.Substring(title, i + 1)
        Return True
    EndIf
    Return StringUtil.GetNthChar(query, i + 1) == y && StringUtil.GetNthChar(title, i + 1) == x && (i + 2 == n || StringUtil.Substring(query, i + 2) == StringUtil.Substring(title, i + 2))
EndFunction

Bool Function CanRetrySingleName(String value)
    If StringUtil.GetLength(value) < 8 || StringUtil.GetLength(value) > 96 || !IsAsciiLetter(StringUtil.GetNthChar(value, 0))
        Return False
    EndIf
    If StringUtil.Find(value, ",") >= 0 || StringUtil.Find(value, ";") >= 0 || StringUtil.Find(value, "|") >= 0 || StringUtil.Find(value, "+") >= 0
        Return False
    EndIf
    Return !SeverActionsNative.StringContains(value, " and ") && !SeverActionsNative.StringContains(value, " for ") && !SeverActionsNative.StringContains(value, " to ") && !SeverActionsNative.IsGoldName(value)
EndFunction

String Function RetrySingleItemPlan(Actor holder, Actor recipient, String query, Bool giving, String original)
    ; Never reinterpret partial orders, quantities, recipient directives or stock limits.
    If SeverActionsNativeExt2.Json_ArrayCount(original, "/lines") != 0 || !CanRetrySingleName(query)
        Return original
    EndIf
    String reason = SeverActionsNativeExt2.Json_GetString(original, "/missing")
    If StringUtil.Find(reason, "no '" + query + "' (") != 0 || StringUtil.Find(reason, "; ") >= 0
        Return original
    EndIf
    Form hit = None
    String corrected = ""
    Int i = holder.GetNumItems()
    While i > 0
        i -= 1
        Form candidate = holder.GetNthForm(i)
        If candidate
            String label = candidate.GetName()
            String renamed = ""
            If (candidate as Weapon) || (candidate as Armor) || (candidate as Book)
                renamed = SeverActionsNativeExt2.GetCustomItemName(holder, candidate)
            EndIf
            If label == query || renamed == query
                Return original
            EndIf
            If IsSingleSpellingEdit(query, label) || (renamed != "" && IsSingleSpellingEdit(query, renamed))
                If (hit && hit != candidate) || (((candidate as Book) || (renamed != "" && renamed != label)) && holder.GetItemCount(candidate) != 1)
                    Return "ambiguous"
                EndIf
                hit = candidate
                corrected = label
                If renamed != "" && renamed != label
                    If !IsSingleSpellingEdit(query, renamed)
                        Return original
                    EndIf
                    corrected = renamed
                EndIf
            EndIf
        EndIf
    EndWhile
    If !hit || !CanRetrySingleName(corrected) || holder.GetItemCount(hit) <= 0
        Return original
    EndIf
    ; Retain the native eligibility, transfer and recipient checks. No direct inventory mutation.
    String retry = SeverActionsNativeExt2.ItemList_Plan(holder, recipient, corrected, 1, 0, giving, True)
    If SeverActionsNativeExt2.Json_ArrayCount(retry, "/lines") != 1 || SeverActionsNativeExt2.Json_GetString(retry, "/missing") != ""
        Return original
    EndIf
    Form[] plannedItems = SeverActionsNativeExt2.ItemList_Items(retry)
    Actor[] plannedTargets = SeverActionsNativeExt2.ItemList_Recipients(retry)
    If plannedItems.Length != 1 || plannedItems[0] != hit || plannedTargets.Length != 1 || plannedTargets[0] != recipient
        Return original
    EndIf
    If SeverActionsNativeExt2.Json_GetInt(retry, "/lines/0/n") != 1 || SeverActionsNativeExt2.Json_GetInt(retry, "/lines/0/gold") != 0
        Return original
    EndIf
    Debug.Trace("[SeverActions_Loot] Unique spelling correction confirmed by inventory planner")
    Return retry
EndFunction
