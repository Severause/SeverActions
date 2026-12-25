Scriptname SeverActions_Currency extends Quest
{Economy module: the gold and item-trade actions, the player's payment/trade prompts, and the
 economy verb dispatcher (OnVerb_Economy) - by Severause}

MiscObject Property Gold001 Auto
{Gold coin - set to Gold001 (0x0000000F) in CK, or leave empty for auto-lookup}

Idle Property IdleGive Auto
{Animation for giving gold}

Idle Property IdleTake Auto
{Animation for taking/receiving gold}

Idle Property IdleThreaten Auto
{Animation for threatening/demanding (optional)}

Sound Property GoldSound Auto
{Sound effect for gold transactions}

Bool Property UseGiveAnimation = True Auto
Bool Property UseTakeAnimation = True Auto
Bool Property UseThreatenAnimation = True Auto
Bool Property UseGoldSound = True Auto
Float Property AnimDelay = 0.6 Auto

; Conjured gold (NPCs may give gold they don't carry). Legacy host of the Settings Authority
; row allowConjuredGold, read once by its migration; every read goes through Settings_GetBool.
; The False default only seeds a fresh save; an older save may hold True and keeps it.
Bool Property AllowConjuredGold = False Auto

; ===== INITIALIZATION =====

Event OnInit()
    Debug.Trace("[SeverActions_Currency] Initialized")
    Maintenance()
EndEvent

Function Maintenance()
    if Gold001 == None
        Gold001 = Game.GetFormFromFile(0x0000000F, "Skyrim.esm") as MiscObject
        if Gold001 == None
            Debug.Trace("[SeverActions_Currency] ERROR: Could not find Gold001!")
        else
            Debug.Trace("[SeverActions_Currency] Gold001 found via auto-lookup")
        endif
    endif

    ; Maintenance is the economy load function (OnInit, and the economy provider's stage 1 on
    ; every load and new game), so both registrations are re-made on every load (DR16).
    ; The Magelight payment prompt posts the player's choice here.
    RegisterForModEvent("SeverActions_CollectPaymentChoice", "OnCollectPaymentChoice")
    ; Currency, trade, crafting and debt verbs (M-V); the enterprises verbs run natively.
    RegisterForModEvent("SeverActions_Verb_Economy", "OnVerb_Economy")
    RegisterForModEvent("SeverActions_MealVisit", "OnMealVisit")
    RegisterForModEvent("SeverActions_AgreementGoldCue", "OnAgreementGoldCue")
    RegisterForModEvent("SeverActions_AgreementJoin", "OnAgreementJoin")
EndFunction

Function OnGameLoaded()
    {Safe-exit forwarder to Maintenance for an older provider pex. The Final Audit half moved
     to SeverActions_Enterprises.Maintenance (P9-02).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): the Final Audit half moved to SeverActions_Enterprises; forwards to Maintenance
    Maintenance()
EndFunction

Function ApplyFinalAuditCourtPackage()
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
EndFunction

Int Function FinalAuditEscortSize() Global
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return 0
EndFunction

Int Function FinalAuditGarrisonFirst() Global
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return 0
EndFunction

Int Function FinalAuditGarrisonLast() Global
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return 0
EndFunction

Function PostFinalAuditGarrisons()
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
EndFunction

Function EnsureFinalAuditEscort()
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
EndFunction

Function SetFinalAuditEscortSandbox(Bool abSandbox)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
EndFunction

Function ApplyFinalAuditApproachPackages()
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
EndFunction

Function StandDownFinalAudit()
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
EndFunction

Function DisbandFinalAudit()
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
EndFunction

; ===== HELPERS =====

Function PlayGiveAnimation(Actor akActor)
    if akActor && UseGiveAnimation && IdleGive
        akActor.PlayIdle(IdleGive)
        Utility.Wait(AnimDelay)
    endif
EndFunction

Function PlayTakeAnimation(Actor akActor)
    if akActor && UseTakeAnimation && IdleTake
        akActor.PlayIdle(IdleTake)
        Utility.Wait(AnimDelay)
    endif
EndFunction

Function PlayThreatenAnimation(Actor akActor)
    if akActor && UseThreatenAnimation && IdleThreaten
        akActor.PlayIdle(IdleThreaten)
        Utility.Wait(AnimDelay)
    endif
EndFunction

Event OnAgreementGoldCue(String eventName, String strArg, Float numArg, Form sender)
    PlayGoldSound(sender as Actor)
EndEvent

Event OnAgreementJoin(String eventName, String strArg, Float numArg, Form sender)
    {The hire window's Travel with me choice: the companion card, with its one-time fee.}
    Actor speaker = sender as Actor
    If speaker && numArg >= 1.0
        AcceptAgreement(speaker, "accept", "companion", "here", "none", "0", (numArg as Int) as String, "0", "0")
    EndIf
EndEvent

Function PlayGoldSound(Actor akActor)
    if akActor && UseGoldSound && GoldSound
        GoldSound.Play(akActor)
    endif
EndFunction

; Records a currency action's gold in the player's ledger, only when the player is a party
; (NPC-to-NPC trades stay out). isOut follows the player's gold: True = it left the player.
Function _LogToLedger(Actor akSender, Actor akReceiver, Int aiAmount, String asSource, String asReason = "")
    If aiAmount <= 0 || !akSender || !akReceiver
        Return
    EndIf
    Actor player = Game.GetPlayer()
    If akSender == player
        SeverActionsNativeExt.Native_Ledger_RecordEvent(aiAmount, True,  asSource, akReceiver, "", asReason, 0)
    ElseIf akReceiver == player
        SeverActionsNativeExt.Native_Ledger_RecordEvent(aiAmount, False, asSource, akSender,   "", asReason, 0)
    EndIf
EndFunction

; Moves up to aiAmount of akFrom's gold to akTo and returns what moved. With abAllowConjure and
; allowConjuredGold on, it mints the whole sum for akTo WITHOUT debiting akFrom, unless akFrom is
; the player, who always pays real coin.
Int Function TransferGold(Actor akFrom, Actor akTo, Int aiAmount, Bool abAllowConjure = False)
    if !akFrom || !akTo || aiAmount <= 0 || !Gold001
        return 0
    endif
    if akFrom.IsDead() || akTo.IsDead()
        return 0
    endif

    Int available = akFrom.GetItemCount(Gold001)
    Int moved = aiAmount
    
    if abAllowConjure && akFrom != Game.GetPlayer() && SeverActionsNativeExt2.Settings_GetBool("allowConjuredGold")
        akTo.AddItem(Gold001, moved, False)
        PlayGoldSound(akTo)
        return moved
    endif
    
    if moved > available
        moved = available
    endif
    if moved <= 0
        return 0
    endif

    akFrom.RemoveItem(Gold001, moved, False, akTo)
    PlayGoldSound(akTo)
    return moved
EndFunction

; =============================================================================
; ACTION: GiveGold - NPC voluntarily gives gold to another actor
; Use for: gifts, tips, charity, rewards, generosity
; =============================================================================

Bool Function GiveGold_IsEligible(Actor akGiver, Actor akRecipient, Int aiAmount)
    if !akGiver || !akRecipient || aiAmount <= 0 || !Gold001
        return False
    endif
    if akGiver == akRecipient
        return False
    endif
    if akGiver.IsDead() || akRecipient.IsDead()
        return False
    endif
    
    if akGiver != Game.GetPlayer() && SeverActionsNativeExt2.Settings_GetBool("allowConjuredGold")
        return True
    endif
    
    return (akGiver.GetItemCount(Gold001) >= aiAmount)
EndFunction

Function GiveGold_Execute(Actor akGiver, Actor akRecipient, Int aiAmount)
    if !akGiver || !akRecipient || !Gold001
        return
    endif
    
    Debug.Trace("[SeverActions_Currency] GiveGold: " + akGiver.GetDisplayName() + " giving " + aiAmount + " gold to " + akRecipient.GetDisplayName())
    
    PlayGiveAnimation(akGiver)
    Int moved = TransferGold(akGiver, akRecipient, aiAmount, True)
    
    if moved > 0
        SkyrimNetApi.RegisterEvent("gold_given", akGiver.GetDisplayName() + " gave " + moved + " gold to " + akRecipient.GetDisplayName(), akGiver, akRecipient)
        _LogToLedger(akGiver, akRecipient, moved, "give_gold")
        ; Auto-reduce debt if giver owes recipient
        SeverActions_Debt debtScript = SeverActions_Debt.GetInstance()
        if debtScript
            debtScript.ReduceDebtByPayment(akRecipient, akGiver, moved)
        endif
    else
        SkyrimNetApi.RegisterEvent("gold_failed", akGiver.GetDisplayName() + " has no gold to give", akGiver, akRecipient)
    endif
EndFunction

; =============================================================================
; ACTION: RepayDebt - the DEBTOR pays back what they owe (CollectPayment is the
; creditor-initiated twin). The amount is clamped to the sum owed so a
; hallucinated figure can't overpay; 0 or omitted pays everything owed.
; =============================================================================

Function RepayDebt_Execute(Actor akDebtor, Actor akCreditor, Int aiAmount)
    if !akDebtor || !akCreditor || !Gold001
        return
    endif
    if akDebtor == akCreditor
        return
    endif

    Int owed = SeverActionsNativeExt.Native_Debt_SumOwed(akCreditor, akDebtor)
    if owed <= 0
        SkyrimNetApi.RegisterEvent("repay_debt_failed", akDebtor.GetDisplayName() + " owes " + akCreditor.GetDisplayName() + " nothing", akDebtor, akCreditor)
        return
    endif

    if aiAmount <= 0 || aiAmount > owed
        aiAmount = owed
    endif

    Debug.Trace("[SeverActions_Currency] RepayDebt: " + akDebtor.GetDisplayName() + " paying " + aiAmount + " of " + owed + " gold owed to " + akCreditor.GetDisplayName())

    PlayGiveAnimation(akDebtor)
    ; Conjure allowed for an NPC debtor, as for GiveGold; the player pays real coin (see TransferGold).
    Int moved = TransferGold(akDebtor, akCreditor, aiAmount, True)

    if moved > 0
        SkyrimNetApi.RegisterEvent("debt_repaid", akDebtor.GetDisplayName() + " paid " + moved + " gold toward their debt to " + akCreditor.GetDisplayName(), akDebtor, akCreditor)
        _LogToLedger(akDebtor, akCreditor, moved, "repay_debt")
        SeverActions_Debt debtScript = SeverActions_Debt.GetInstance()
        if debtScript
            debtScript.ReduceDebtByPayment(akCreditor, akDebtor, moved)
        endif
    else
        SkyrimNetApi.RegisterEvent("repay_debt_failed", akDebtor.GetDisplayName() + " has no gold to pay with", akDebtor, akCreditor)
    endif
EndFunction

; =============================================================================
; ACTION: CollectPayment - the COLLECTOR (speaker) receives gold owed by the PAYER
; Use for: payment after sales, services, trades, settling debts
; A player payer gets a confirmation prompt first.
; =============================================================================

Bool Function CollectPayment_IsEligible(Actor akCollector, Actor akPayer, Int aiAmount)
    if !akCollector || !akPayer || aiAmount <= 0 || !Gold001
        return False
    endif
    if akCollector == akPayer
        return False
    endif
    if akCollector.IsDead() || akPayer.IsDead()
        return False
    endif

    return (akPayer.GetItemCount(Gold001) > 0)
EndFunction

Function CollectPayment_Execute(Actor akCollector, Actor akPayer, Int aiAmount)
    if !akCollector || !akPayer || !Gold001
        return
    endif

    If akPayer == Game.GetPlayer() && SeverActionsNativeExt2.Agreement_Blocks(akCollector, "payment")
        Return
    EndIf

    ; Final Audit: the LLM uses CollectPayment for the tax collector's demand, so route it to
    ; the assessment. aiAmount is ignored: the sum (40% of the purse) was fixed when the case
    ; opened and is not negotiable. Module_IsUsable first: without Enterprises (Modular) the
    ; collector test still reads the cosaved audit refs, and an unbound CallBool would
    ; swallow the payment.
    if SeverActionsNativeExt2.Module_IsUsable("enterprises") && \
       SeverActionsNativeExt2.Venture_Audit_IsCollector(akCollector) && \
       SeverActionsNativeExt2.Venture_Audit_State() == "demanding" && \
       akPayer == Game.GetPlayer()
        Debug.Trace("[SeverActions_Currency] CollectPayment on a Final Audit collector -> routing to the assessment (LLM asked for " + aiAmount + ")")
        ; The enterprises provider's service: SeverActions_Enterprises.CollectAuthorizedTaxes.
        SeverActions_ModuleBase.CallBool("enterprises", "collectAuthorizedTaxes", akCollector)
        return
    endif

    ; Belt over Maintenance's registration (SKSE dedups it): without the handler the
    ; prompt's choice is dropped silently.
    RegisterForModEvent("SeverActions_CollectPaymentChoice", "OnCollectPaymentChoice")

    Debug.Trace("[SeverActions_Currency] CollectPayment: " + akCollector.GetDisplayName() + " collecting " + aiAmount + " gold from " + akPayer.GetDisplayName())
    
    ; A player payer gets the non-pausing Magelight prompt (its choice arrives in
    ; OnCollectPaymentChoice), or the SkyMessage modal when it is unavailable or already open.
    Actor player = Game.GetPlayer()
    if akPayer == player
        String collectorName = akCollector.GetDisplayName()

        if SeverActionsNative.Magelight_IsPaymentPromptAvailable() && \
           !SeverActionsNative.Magelight_IsPaymentPromptOpen()
            if SeverActionsNative.Magelight_OpenPaymentPrompt(akCollector, aiAmount, collectorName, 20000)
                ; Choice arrives asynchronously via OnCollectPaymentChoice.
                return
            endif
        endif

        _CollectPaymentPlayerModal(akCollector, aiAmount, collectorName)
        return
    endif

    PlayTakeAnimation(akCollector)
    Int moved = TransferGold(akPayer, akCollector, aiAmount, False)

    if moved > 0
        if moved < aiAmount
            SkyrimNetApi.RegisterEvent("payment_collected", akCollector.GetDisplayName() + " collected " + moved + " gold from " + akPayer.GetDisplayName() + " (partial payment)", akCollector, akPayer)
        else
            SkyrimNetApi.RegisterEvent("payment_collected", akCollector.GetDisplayName() + " collected " + moved + " gold from " + akPayer.GetDisplayName(), akCollector, akPayer)
        endif
        _LogToLedger(akPayer, akCollector, moved, "collect_payment")
        ; Auto-reduce debt if payer owes collector
        SeverActions_Debt debtScript = SeverActions_Debt.GetInstance()
        if debtScript
            debtScript.ReduceDebtByPayment(akCollector, akPayer, moved)
        endif
    else
        SkyrimNetApi.RegisterEvent("payment_failed", akPayer.GetDisplayName() + " has no gold to pay", akCollector, akPayer)
    endif
EndFunction

; The player's CollectPayment choice, from both prompt paths (Magelight -> OnCollectPaymentChoice,
; SkyMessage -> _CollectPaymentPlayerModal). asChoice: "accept" / "deny" / "denySilent", the
; strings PromptPanel posts.
Function _ApplyCollectPaymentChoice(Actor akCollector, Actor akPayer, Int aiAmount, String asChoice, String asCollectorName)
    if asChoice == "accept"
        PlayTakeAnimation(akCollector)
        Int moved = TransferGold(akPayer, akCollector, aiAmount, False)

        if moved > 0
            if moved < aiAmount
                SkyrimNetApi.RegisterEvent("payment_collected", asCollectorName + " collected " + moved + " gold from " + akPayer.GetDisplayName() + " (partial payment)", akCollector, akPayer)
            else
                SkyrimNetApi.RegisterEvent("payment_collected", asCollectorName + " collected " + moved + " gold from " + akPayer.GetDisplayName(), akCollector, akPayer)
            endif
            _LogToLedger(akPayer, akCollector, moved, "collect_payment")
            SeverActions_Debt debtScript = SeverActions_Debt.GetInstance()
            if debtScript
                debtScript.ReduceDebtByPayment(akCollector, akPayer, moved)
            endif
        else
            SkyrimNetApi.RegisterEvent("payment_failed", akPayer.GetDisplayName() + " has no gold to pay", akCollector, akPayer)
        endif

    elseif asChoice == "deny"
        ; Narrate so the NPC reacts.
        SkyrimNetApi.DirectNarration(akPayer.GetDisplayName() + " refused to pay " + asCollectorName, akCollector)

    elseif asChoice == "denySilent"
        ; No event, no narration.
        Debug.Trace("[SeverActions_Currency] CollectPayment: Player silently declined payment to " + asCollectorName)

    else
        Debug.Trace("[SeverActions_Currency] CollectPayment: unknown choice '" + asChoice + "'")
    endif
EndFunction

; Fallback when the Magelight prompt is unavailable or already open: a SkyMessage modal with the
; same three options. Without SkyMessage the result is empty and the payment silently declined.
Function _CollectPaymentPlayerModal(Actor akCollector, Int aiAmount, String asCollectorName)
    String promptText = asCollectorName + " is requesting " + aiAmount + " gold. Pay them?"
    String result = ""
    If SeverActionsNativeExt2.Native_IsSkyMessageInstalled()
        result = SeverActions_SkyMessageLib.Show(promptText, "Yes", "No", "No (Silent)")
    EndIf
    String choice = "denySilent"
    if result == "Yes"
        choice = "accept"
    elseif result == "No"
        choice = "deny"
    endif

    _ApplyCollectPaymentChoice(akCollector, Game.GetPlayer(), aiAmount, choice, asCollectorName)
EndFunction

; From MagelightCollectPaymentBridge on a click or when its timer auto-accepts. strArg = the
; choice, numArg = the amount (round-tripped, so no pending state is kept), sender = collector.
Event OnCollectPaymentChoice(String asEventName, String asChoice, Float afAmount, Form akSender)
    Actor akCollector = akSender as Actor
    if !akCollector
        Debug.Trace("[SeverActions_Currency] OnCollectPaymentChoice: sender is not an Actor - ignoring")
        return
    endif

    Int aiAmount = afAmount as Int
    if aiAmount <= 0
        Debug.Trace("[SeverActions_Currency] OnCollectPaymentChoice: invalid amount " + afAmount + " - ignoring")
        return
    endif

    _ApplyCollectPaymentChoice(akCollector, Game.GetPlayer(), aiAmount, asChoice, akCollector.GetDisplayName())
EndEvent

; =============================================================================
; ACTION: ExtortGold - NPC forcibly takes gold through intimidation/threats
; Use for: robbery, mugging, demanding tribute, protection money, coercion
; =============================================================================

Bool Function ExtortGold_IsEligible(Actor akExtorter, Actor akVictim, Int aiAmount)
    if !akExtorter || !akVictim || aiAmount <= 0 || !Gold001
        return False
    endif
    if akExtorter == akVictim
        return False
    endif
    if akExtorter.IsDead() || akVictim.IsDead()
        return False
    endif

    return (akVictim.GetItemCount(Gold001) > 0)
EndFunction

Function ExtortGold_Execute(Actor akExtorter, Actor akVictim, Int aiAmount)
    if !akExtorter || !akVictim || !Gold001
        return
    endif
    
    Debug.Trace("[SeverActions_Currency] ExtortGold: " + akExtorter.GetDisplayName() + " extorting " + aiAmount + " gold from " + akVictim.GetDisplayName())
    
    PlayThreatenAnimation(akExtorter)
    PlayTakeAnimation(akExtorter)
    Int moved = TransferGold(akVictim, akExtorter, aiAmount, False)
    
    if moved > 0
        if moved < aiAmount
            SkyrimNetApi.RegisterEvent("gold_extorted", akExtorter.GetDisplayName() + " extorted " + moved + " gold from " + akVictim.GetDisplayName() + " (all they had)", akExtorter, akVictim)
        else
            SkyrimNetApi.RegisterEvent("gold_extorted", akExtorter.GetDisplayName() + " extorted " + moved + " gold from " + akVictim.GetDisplayName(), akExtorter, akVictim)
        endif
        _LogToLedger(akVictim, akExtorter, moved, "extort_gold")
    else
        SkyrimNetApi.RegisterEvent("extortion_failed", akVictim.GetDisplayName() + " has no gold to take", akExtorter, akVictim)
    endif
EndFunction

; =============================================================================
; ACTIONS: BuyItem / SellItem - one atomic item-for-gold action, so the gold and
; the goods can't be split across two LLM calls (GiveGold + GiveItem).
; BuyItem: the SPEAKER buys. SellItem: the SPEAKER sells. The item text may list
; several items, each with a count and a recipient ("2 Mead, Ale for Rin"; the
; ItemList_* natives plan it): the buyer pays the one agreed total, then the
; seller hands each recipient their lines.
; Deliberately never touches SeverActions_Debt: a purchase is not settling a tab.
; =============================================================================

; Transaction helpers, moved from SeverActions_Loot (which keeps safe-exit stubs). Nothing
; here calls ResolveItemForTransaction, GetTransactionAvailableQty or TransferItemForTransaction
; any more: they stay for a frame an older save resumes inside the old _DoItemTransaction (F7).

Form Function ResolveItemForTransaction(Actor akSeller, String itemName)
    {Returns the Form for itemName in akSeller's personal inventory, else their merchant
     chest, else None. No side effects.}
    If !akSeller || itemName == ""
        Return None
    EndIf
    Form itemForm = SeverActionsNative.FindItemByName(akSeller, itemName)
    If itemForm && akSeller.GetItemCount(itemForm) > 0
        Return itemForm
    EndIf
    ; The vendor chest, or None (never the actor itself).
    ObjectReference merchantChest = SeverActionsNative.GetMerchantContainer(akSeller)
    If merchantChest
        itemForm = SeverActionsNative.FindItemInContainer(merchantChest, itemName)
        If itemForm && merchantChest.GetItemCount(itemForm) > 0
            Return itemForm
        EndIf
    EndIf
    Return None
EndFunction

Int Function GetTransactionAvailableQty(Actor akSeller, Form akItemForm)
    {The larger of akSeller's personal count and merchant chest count of akItemForm.}
    If !akSeller || !akItemForm
        Return 0
    EndIf
    Int personal = akSeller.GetItemCount(akItemForm)
    Int chest = 0
    ObjectReference merchantChest = SeverActionsNative.GetMerchantContainer(akSeller)
    If merchantChest
        chest = merchantChest.GetItemCount(akItemForm)
    EndIf
    If personal >= chest
        Return personal
    EndIf
    Return chest
EndFunction

Int Function TransferItemForTransaction(Actor akSeller, Actor akBuyer, Form akItemForm, Int aiCount = 1)
    {Walks the seller to the buyer and plays IdleGive (_WalkAndOffer: a player seller is not
     walked), then hands over up to aiCount of akItemForm (_MoveFromStock). Returns the count
     moved; the caller owns the gold half and the event.}
    If !akSeller || !akBuyer || !akItemForm || aiCount < 1
        Return 0
    EndIf
    If !_WalkAndOffer(akSeller, akBuyer)
        Return 0
    EndIf
    Int transferred = _MoveFromStock(akSeller, akBuyer, akItemForm, aiCount)
    _EndOffer(akSeller)
    Return transferred
EndFunction

Bool Function _WalkAndOffer(Actor akSeller, Actor akTo)
    {Walks akSeller to akTo and plays IdleGive; False when they never got there. The player is
     never walked (no package moves them): their hand-over is immediate.}
    If akSeller == Game.GetPlayer()
        Return True
    EndIf
    Bool shopSale = akTo == Game.GetPlayer() && SeverActionsNative.GetMerchantContainer(akSeller) != None
    If shopSale
        If !SeverActionsNativeExt2.Review_HandoffAllowed(akSeller)
            SeverActions_WalkLib.WalkForSale(akSeller, akTo)
            If !SeverActionsNativeExt2.Review_HandoffAllowed(akSeller)
                Return False
            EndIf
        EndIf
    ElseIf !SeverActions_WalkLib.WalkToReference(akSeller, akTo)
        Return False
    EndIf
    ; Skyrim.esm IdleForceDefaultState, by FormID rather than an ESP-filled property (FID-FORM).
    Idle reset = Game.GetForm(0x00086840) as Idle
    If IdleGive
        If reset
            akSeller.PlayIdle(reset)
            Utility.Wait(0.2)
        EndIf
        akSeller.PlayIdle(IdleGive)
        Utility.Wait(2.0)
    EndIf
    ; The buyer may have moved during the animation. Keep the normal refund path.
    If shopSale && !SeverActionsNativeExt2.Review_HandoffAllowed(akSeller)
        _EndOffer(akSeller)
        Return False
    EndIf
    Return True
EndFunction

Function _EndOffer(Actor akSeller)
    {Ends _WalkAndOffer's idle.}
    If akSeller == Game.GetPlayer()
        Return
    EndIf
    Idle reset = Game.GetForm(0x00086840) as Idle
    If reset
        akSeller.PlayIdle(reset)
    EndIf
EndFunction

Int Function _MoveFromStock(Actor akSeller, Actor akTo, Form akItemForm, Int aiCount)
    {Hands akTo up to aiCount of akItemForm from akSeller's pack and merchant chest
     (ItemList_HandOver: the player's plain copies first); returns the count that moved.}
    Return SeverActionsNativeExt2.ItemList_HandOver(akSeller, akTo, akItemForm, aiCount, True)
EndFunction

Bool Function BuyItem_IsEligible(Actor akBuyer, Actor akSeller, String asItemName, Int aiQuantity, Int aiTotalGold)
    Return _Transaction_IsEligible(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold)
EndFunction

Function BuyMeal_Execute(Actor akBuyer, Actor akSeller)
    ; A request has no trusted item or price. Let Survival quote real stock from this seller.
    If akBuyer && akSeller && akSeller != Game.GetPlayer() && akBuyer != Game.GetPlayer()
        _BeginItemTransaction(akSeller, akBuyer, "", 1, 0, 0, 3)
    EndIf
EndFunction

Event OnMealVisit(String eventName, String strArg, Float numArg, Form sender)
    ; Separate event stack so walking and dialogue never block another follower's needs tick.
    Int ticket = strArg as Int
    Utility.Wait(0.5) ; Start in game time after the Wait menu has closed.
    Form[] order = SeverActionsNativeExt2.Survival_VisitForms(ticket)
    If !order || order.Length != 3 || order[0] != sender
        Return
    EndIf
    Actor buyer = order[0] as Actor
    Actor seller = order[1] as Actor
    Form food = order[2]
    If !SeverActions_WalkLib.Approach(buyer, seller, 25.0, 101, True)
        SeverActionsNativeExt2.Survival_EndMeal(ticket, "approach failed or occupied")
        Return
    EndIf
    ; One exit for every held walk, including a refused quote, reload or failed payment.
    _DiscussMeal(ticket, buyer, seller, food)
    SeverActions_WalkLib.ReleaseApproach(buyer, seller)
    SeverActionsNativeExt2.Survival_EndMeal(ticket, "conversation ended")
EndEvent

Function _DiscussMeal(Int ticket, Actor buyer, Actor seller, Form food)
    Int price = SeverActionsNativeExt2.Survival_BeginMeal(ticket)
    If price <= 0
        Return
    EndIf
    buyer.SetLookAt(seller)
    String dish = food.GetName()
    ; The topic appears verbatim after "speak about" in SkyrimNet and in event history.
    String buyerName = buyer.GetDisplayName()
    String sellerName = seller.GetDisplayName()
    String mealTopic = SeverActionsNativeExt2.Survival_MealText("order", dish, buyerName, sellerName, price)
    String json = SeverActionsNativeExt2.Native_BuildGMDialogueEventJson(buyerName, sellerName, mealTopic, "")
    SkyrimNetApi.RegisterEvent("gamemaster_dialogue", json, buyer, seller)
    Int status = 0
    While status >= 0
        Utility.Wait(1.5)
        If SeverActionsNativeExt2.Travel_GetPhaseByActor(buyer) == 1
            SeverActionsNativeExt2.Survival_EndMeal(ticket, "journey started")
            status = -1
        Else
            status = SeverActionsNativeExt2.Survival_PollMeal(ticket)
        EndIf
        If status == 1
            ; Same execution path as BuyItem_Execute with the visit ticket bound to this stack.
            _BeginItemTransaction(seller, buyer, dish, 1, price, ticket)
            status = -1
        ElseIf status == 3
            ; A short drift is recoverable. Keep the linked merchant, and never teleport.
            buyer.EvaluatePackage()
            buyer.SetLookAt(seller)
        ElseIf status == 2
            mealTopic = SeverActionsNativeExt2.Survival_MealText("reply", dish, buyerName, sellerName, price)
            json = SeverActionsNativeExt2.Native_BuildGMDialogueEventJson(sellerName, buyerName, mealTopic, "")
            SkyrimNetApi.RegisterEvent("gamemaster_dialogue", json, seller, buyer)
        EndIf
    EndWhile
    buyer.ClearLookAt()
EndFunction

Function BuyItem_Execute(Actor akBuyer, Actor akSeller, String asItemName, Int aiQuantity, Int aiTotalGold)
    If akBuyer == Game.GetPlayer() && !SeverActionsNativeExt2.Review_ClaimSale(akSeller)
        Return
    EndIf
    _BeginItemTransaction(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold, 0, 1)
EndFunction

Bool Function SellItem_IsEligible(Actor akSeller, Actor akBuyer, String asItemName, Int aiQuantity, Int aiTotalGold)
    Return _Transaction_IsEligible(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold)
EndFunction

Function SettleAgreement(Actor akNPC)
    ; The model supplies only the speaker. Native checks the paired player turn.
    AcceptAgreement(akNPC, "settle", "none", "here", "none", "0", "0", "0", "0")
EndFunction

Function LedgerAssignment(Actor speaker, Int ticket) Global
    SeverActions_Currency owner = (Game.GetFormFromFile(0x000D62, "SeverActions.esp") as Quest) as SeverActions_Currency
    If owner && speaker && ticket > 0
        owner.AcceptAgreement(speaker, "ledger", "none", "here", "none", "0", "0", "0", ticket as String)
    EndIf
EndFunction

Function ReviewTransaction(Actor speaker, Int ticket) Global
    SeverActions_Currency owner = (Game.GetFormFromFile(0x000D62, "SeverActions.esp") as Quest) as SeverActions_Currency
    If !owner || !speaker || SeverActionsNativeExt.Native_SceneBound_IsBound(speaker)
        Return
    EndIf
    String[] fields = SeverActionsNativeExt2.Review_Take(speaker, ticket)
    If !fields || fields.Length != 10
        Return
    EndIf
    If fields[0] == "sale"
        owner._BeginItemTransaction(speaker, Game.GetPlayer(), fields[3], fields[7] as Int, fields[4] as Int, 0, 2)
    ElseIf fields[0] == "travel" || fields[0] == "hire" || fields[0] == "attendant" || fields[0] == "companion" || fields[0] == "escort"
        ; Review_Take slot 3 carries the travel objective (sale item for Currency).
        owner.AcceptAgreement(speaker, "accept", fields[0], fields[1], fields[2], fields[6], fields[5], fields[4], fields[8], fields[9], fields[3])
    ElseIf fields[0] == "settle"
        ; This ticket can be consumed once. No model-supplied amounts.
        owner.AcceptAgreement(speaker, "settle", "none", "here", "none", "0", "0", "0", fields[8])
    ElseIf fields[0] == "return"
        SeverActions_ModuleBase.CallBool("travel", "agreementReturn", speaker, None, fields[7] + "|" + fields[1])
    ElseIf fields[0] == "stay"
        Int handle = SeverActionsNativeExt2.Travel_JourneyGetInt(speaker, "handle", 0)
        If handle > 0 && handle == (fields[7] as Int) && SeverActionsNativeExt2.Travel_GetPhaseByActor(speaker) == 2
            SeverActionsNativeExt2.Travel_ArmWait(handle, Utility.GetCurrentGameTime() + 1.0, false, SeverActionsNativeExt2.Travel_GetPlaceLabelByActor(speaker))
        EndIf
    EndIf
EndFunction

Function AcceptAgreement(Actor akNPC, String mode, String service, String place, String job, String weekly, String upfront, String total, String reference, String payKind = "auto", String objective = "", String principal = "")
    ; Keep principal separate. Native checks the player name for an escort
    ; and binds the exact nearby principal for an attendant.
    If !akNPC || akNPC == Game.GetPlayer()
        Debug.Trace("[SeverActions] Agreement rejected: missing worker or self")
        Return
    EndIf
    If akNPC.IsDead() || SeverActionsNativeExt.Native_SceneBound_IsBound(akNPC)
        Debug.Trace("[SeverActions] Agreement rejected: unavailable worker " + akNPC.GetFormID())
        SkyrimNetApi.RegisterShortLivedEvent("deal_" + akNPC.GetFormID(), "agreement_failed", "Worker unavailable. No agreement signed or payment made. Wait until available.", "", 30000, akNPC, Game.GetPlayer())
        Return
    EndIf
    String[] deal = SeverActionsNativeExt2.Agreement_Prepare(akNPC, mode, service, place, job, weekly, upfront, total, reference, payKind, objective, principal)
    Actor player = Game.GetPlayer()
    String who = akNPC.GetDisplayName()
    If !deal || deal.Length < 1
        SkyrimNetApi.RegisterShortLivedEvent("deal_" + akNPC.GetFormID(), "agreement_rejected", who + ": agreement unavailable or already handled. No new payment or service.", "", 30000, akNPC, player)
        Return
    EndIf
    If deal[0] == "unpaid" && deal.Length == 2
        ShowSettlementFailure(akNPC, deal[1] as Int, who)
        Return
    EndIf
    If deal[0] == "return" && deal.Length == 3
        SeverActions_ModuleBase.CallBool("travel", "agreementReturn", akNPC, None, deal[2] + "|" + deal[1])
        Return
    EndIf
    If deal[0] == "duplicate"
        Return
    EndIf
    If deal[0] == "rejected" && deal.Length == 2
        ; Native feedback feeds sever_pending_agreement and can be cleared
        ; on success. A second timed event could outlive the signed deal.
        Debug.Notification(who + ": " + deal[1])
        Return
    ElseIf deal[0] == "cancel"
        SkyrimNetApi.RegisterShortLivedEvent("deal_" + akNPC.GetFormID(), "agreement_cancelled", who + ": offer withdrawn. No payment or service.", "", 30000, akNPC, player)
        Return
    EndIf
    If deal[0] != "accept" || deal.Length < 6
        Return
    EndIf
    Int token = deal[1] as Int
    Int amount = deal[5] as Int
    Actor principalActor = None
    If deal.Length == 8
        If deal[3] == "attendant"
            principalActor = Game.GetFormEx(deal[6] as Int) as Actor
        EndIf
        If !SeverActions_ModuleBase.CallBool("followers", deal[3], akNPC, principalActor, deal[7], 0.0)
            SeverActionsNativeExt2.Agreement_Finish(akNPC, token, False, "unavailable")
            Debug.Notification(who + " cannot start that service. No gold taken.")
            Return
        EndIf
    EndIf
    ; Keep one stack and token for both UIs. Only an unavailable card can
    ; open the fallback. Losing focus, Escape and timeout all decline.
    String answer = SeverActionsNativeExt2.Magelight_AgreementPrompt(akNPC, token, True)
    While answer == "pending"
        Utility.WaitMenuMode(0.2)
        answer = SeverActionsNativeExt2.Magelight_AgreementPrompt(akNPC, token, False)
    EndWhile
    If answer == "fallback"
        If deal[3] != "settle"
            If SeverActionsNativeExt2.Native_IsSkyMessageInstalled()
                answer = SeverActions_SkyMessageLib.Show(who + "\n" + deal[2], "Sign & keep copy", "Sign", "Decline")
            EndIf
        ElseIf deal[4] != ""
            If SeverActionsNativeExt2.Native_IsSkyMessageInstalled()
                answer = SeverActions_SkyMessageLib.Show(who + "\n" + deal[2], "Pay", "Pay and return", "Later")
            EndIf
        Else
            If SeverActionsNativeExt2.Native_IsSkyMessageInstalled()
                answer = SeverActions_SkyMessageLib.Show(who + "\n" + deal[2], "Pay", "Later")
            EndIf
        EndIf
        If answer == "fallback"
            Debug.Notification("No agreement window available. No gold taken.")
        EndIf
        If deal[3] == "settle" && answer == "Pay"
            answer = "Sign"
        EndIf
    EndIf
    Bool busy = deal[3] == "travel" && SeverActions_ModuleBase.CallBool("travel", "agreementBusy", akNPC)
    If busy && SeverActionsNativeExt2.Travel_GetPhaseByActor(akNPC) == 2
        busy = !SeverActionsNativeExt2.Agreement_ReplaceWait(akNPC, SeverActionsNativeExt2.Travel_JourneyGetInt(akNPC, "handle", 0))
    EndIf
    Bool sendHome = answer == "Pay and return" && deal[3] == "settle" && deal.Length == 7 && deal[4] != ""
    If (answer != "Sign & keep copy" && answer != "Sign" && !sendHome) || SeverActionsNativeExt.Native_SceneBound_IsBound(akNPC) || busy
        String stopReason = "declined"
        If busy || SeverActionsNativeExt.Native_SceneBound_IsBound(akNPC)
            stopReason = "unavailable"
        ElseIf answer == "fallback"
            stopReason = "no-window"
        EndIf
        SeverActionsNativeExt2.Agreement_Finish(akNPC, token, False, stopReason)
        If busy && (answer == "Sign" || answer == "Sign & keep copy" || sendHome)
            Debug.Notification(who + " is busy with something else. No gold was taken.")
        EndIf
        If deal[3] != "settle"
            SkyrimNetApi.RegisterShortLivedEvent("deal_" + akNPC.GetFormID(), "agreement_cancelled", who + ": agreement did not go ahead. No payment was made.", "", 30000, akNPC, player)
        EndIf
        Return
    EndIf
    If !SeverActionsNativeExt2.Agreement_Start(akNPC, token)
        If deal[3] == "settle"
            ShowSettlementFailure(akNPC, token, who)
        Else
            Debug.Notification("Agreement could not start. Check gold and eligibility.")
        EndIf
        SkyrimNetApi.RegisterShortLivedEvent("deal_" + akNPC.GetFormID(), "agreement_failed", who + ": the agreement failed. Do not assume payment or departure.", "", 30000, akNPC, player)
        Return
    EndIf
    String outcome = who + " was hired. "
    If deal[3] == "settle"
        outcome = who + " received the final balance. Paid in full. "
    ElseIf deal[3] == "travel"
        Bool started = SeverActions_ModuleBase.CallBool("travel", "agreementTravel", akNPC, None, deal[4])
        If !SeverActionsNativeExt2.Agreement_Finish(akNPC, token, started)
            Debug.Notification("Agreement result could not be verified. Check gold before saving.")
            Return
        EndIf
        If !started
            SkyrimNetApi.RegisterEvent("agreement_failed", who + " could not set out. The advance was returned.", akNPC, player)
            Return
        EndIf
        outcome = who + " set off. "
    ElseIf deal.Length == 8
        ; Recheck inside the provider after the modal. Never open a second
        ; tag-along dialog. A failed start goes through native rollback.
        Bool joined = SeverActions_ModuleBase.CallBool("followers", deal[3], akNPC, principalActor, deal[7], 1.0)
        If !SeverActionsNativeExt2.Agreement_Finish(akNPC, token, joined)
            Debug.Notification("Could not verify service payment. Check gold before saving.")
            Return
        EndIf
        If !joined
            Debug.Notification(who + " could not start. Your fee was returned.")
            SkyrimNetApi.RegisterEvent("agreement_failed", who + " could not start the service. The fee was returned.", akNPC, player)
            Return
        EndIf
        outcome = who + " started the agreed " + deal[3] + " service. "
    EndIf
    If amount > 0
        ; The native transaction already moved and verified the gold. Only
        ; play the configured currency cue after successful service startup.
        ; Send only a cue, never a second transfer.
        akNPC.SendModEvent("SeverActions_AgreementGoldCue")
        String reason = deal[3] + " signing payment"
        If deal[3] == "settle"
            reason = "Final assignment payment"
            Debug.Notification("Paid " + who + " " + amount + " gold. Assignment paid in full.")
        Else
            Debug.Notification("Paid " + who + " " + amount + " gold on signing.")
        EndIf
        SeverActionsNativeExt.Native_Ledger_RecordEvent(amount, True, "collect_payment", akNPC, "", reason, 0)
    EndIf
    If answer == "Sign & keep copy"
        If !SeverActionsNativeExt2.Agreement_Copy(akNPC, token)
            Debug.Notification("Agreement started. Paper copy unavailable.")
        EndIf
    EndIf
    If deal[3] == "settle"
        SkyrimNetApi.RegisterEvent("agreement_started", who + " received the final " + amount + " gold from " + player.GetDisplayName() + ". Assignment paid in full. Nothing remains due.", akNPC, player)
    Else
        SkyrimNetApi.RegisterEvent("agreement_started", outcome + "Received " + amount + " gold from " + player.GetDisplayName() + ". Confirmed terms: " + deal[2], akNPC, player)
    EndIf
    If sendHome
        SeverActions_ModuleBase.CallBool("travel", "agreementReturn", akNPC, None, deal[6] + "|" + deal[4])
    EndIf
EndFunction

Function ShowSettlementFailure(Actor akNPC, Int token, String who)
    String reason = SeverActionsNativeExt2.Agreement_Failure(akNPC, token)
    If reason != ""
        ; A failure notice cannot authorize a second payment. The ledger
        ; creates a fresh confirmation after the player fixes the problem.
        String answer = SeverActionsNativeExt2.Magelight_AgreementPrompt(akNPC, -token, True)
        While answer == "pending"
            Utility.WaitMenuMode(0.2)
            answer = SeverActionsNativeExt2.Magelight_AgreementPrompt(akNPC, -token, False)
        EndWhile
        If answer == "fallback"
            If SeverActionsNativeExt2.Native_IsSkyMessageInstalled()
                SeverActions_SkyMessageLib.Show(who + "\n" + reason, "Close")
            Else
                Debug.Notification(reason)
            EndIf
        EndIf
    Else
        Debug.Notification("Signature expired or already handled. Check Assignments before retrying.")
    EndIf
EndFunction

Function SellItem_Execute(Actor akSeller, Actor akBuyer, String asItemName, Int aiQuantity, Int aiTotalGold)
    If akBuyer == Game.GetPlayer() && !SeverActionsNativeExt2.Review_ClaimSale(akSeller)
        Return
    EndIf
    _BeginItemTransaction(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold, 0, 2)
EndFunction

; =============================================================================
; Trade confirmation: when the PLAYER is a party, a non-pausing Magelight prompt shows what
; changes hands (Accept / Refuse / Refuse silently); its timer REFUSES, never auto-moving the
; player's gold or goods. NPC-to-NPC trades commit directly. The PendingTrade* slot belongs to
; the one open card; the SkyMessage fallback resolves its own trade from locals.
; =============================================================================

Actor PendingTradeSeller
Actor PendingTradeBuyer
; PendingTradeItem and PendingTradeQty are no longer written; they stay declared for older saves.
String PendingTradeItem
Int PendingTradeQty
Int PendingTradeGold
; The plan the open card shows (ItemList_Plan).
String PendingTradePlan

Function _ClearTradeSlot()
    PendingTradeSeller = None
    PendingTradeBuyer = None
    PendingTradeGold = 0
    PendingTradePlan = ""
EndFunction

Function _BeginItemTransaction(Actor akSeller, Actor akBuyer, String asItemName, Int aiQuantity, Int aiTotalGold, Int mealTicket = 0, Int origin = 0)
    ; Resolve the reserved shop order before generic NPC trades, which use personal packs.
    If mealTicket != 0 || (akBuyer && akSeller && akBuyer != Game.GetPlayer() && akSeller != Game.GetPlayer())
        Int meal = SeverActionsNativeExt2.Survival_MealTrade(akBuyer, akSeller, asItemName, aiQuantity, aiTotalGold, mealTicket, origin)
        If meal == 3
            SkyrimNetApi.RegisterEvent("item_purchase_failed", akBuyer.GetDisplayName() + " could not arrange a meal with " + akSeller.GetDisplayName() + ". No purchase was made.", akSeller, akBuyer)
        ElseIf meal == 2
            If UseGiveAnimation && IdleGive
                akSeller.PlayIdle(IdleGive)
            EndIf
            String purchase = SeverActionsNativeExt2.Survival_MealText("bought", asItemName, akBuyer.GetDisplayName(), akSeller.GetDisplayName(), aiTotalGold)
            SkyrimNetApi.RegisterEvent("item_purchased", purchase, akSeller, akBuyer)
        EndIf
        If origin == 3 || mealTicket != 0 || meal != 0
            Return
        EndIf
    EndIf
    ; The LLM sometimes names the speaker as both parties: fail with a correction it can act
    ; on, not the generic failure event.
    If akSeller && akBuyer && akSeller == akBuyer
        SkyrimNetApi.RegisterEvent("item_purchase_failed", \
            akBuyer.GetDisplayName() + " cannot trade with themselves - the buyer and the seller must be two different people (was the other party meant to be " + Game.GetPlayer().GetDisplayName() + "?)", \
            akSeller, akBuyer)
        Return
    EndIf
    ; A list gives each entry's count in its text: a model that leaves the action's own count
    ; at 0 still means one of a one-entry list.
    If aiQuantity < 1
        aiQuantity = 1
    EndIf

    Actor player = Game.GetPlayer()
    If akSeller != player && akBuyer != player
        _DoItemTransaction(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold)
        Return
    EndIf

    ; The buyer's gold and every entry's stock are checked before the card: a failure names
    ; what is missing, so the model can retry instead of the player refusing a dead offer.
    If !_TradeEligibleOrReport(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold)
        If akBuyer == player
            SeverActionsNativeExt2.Review_ReleaseSale(akSeller)   ; a corrected retry must not be dropped
        EndIf
        Return
    EndIf
    String plan = _PlanTrade(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold)
    If plan == ""
        If akBuyer == player
            SeverActionsNativeExt2.Review_ReleaseSale(akSeller)
        EndIf
        Return
    EndIf

    ; OnTradeChoice's only registration, made lazily here (SKSE dedups a repeat).
    RegisterForModEvent("SeverActions_TradeChoice", "OnTradeChoice")

    Bool playerBuys = (akBuyer == player)
    Actor counterparty = akSeller
    If !playerBuys
        counterparty = akBuyer
    EndIf
    String counterpartyName = counterparty.GetDisplayName()

    If SeverActionsNativeExt.Magelight_IsTradePromptAvailable() && \
       !SeverActionsNativeExt.Magelight_IsTradePromptOpen()
        ; The slot is written only for the card: a second trade while it is open takes the
        ; fallback below and never overwrites it.
        PendingTradeSeller = akSeller
        PendingTradeBuyer = akBuyer
        PendingTradeGold = aiTotalGold
        PendingTradePlan = plan
        If SeverActionsNativeExt2.Magelight_OpenTradePromptBasket(counterparty, aiTotalGold, counterpartyName, plan, playerBuys, 20000)
            ; Choice arrives asynchronously via OnTradeChoice.
            Return
        EndIf
        _ClearTradeSlot()
    EndIf

    ; Fallback: the SkyMessage modal (no SkyMessage = a silent refusal).
    String goods = SeverActionsNativeExt2.Json_GetString(plan, "/summary")
    String promptText
    If playerBuys
        promptText = counterpartyName + " offers " + goods + " for " + aiTotalGold + " gold. Buy?"
    Else
        promptText = counterpartyName + " offers " + aiTotalGold + " gold for your " + goods + ". Sell?"
    EndIf
    String result = ""
    If SeverActionsNativeExt2.Native_IsSkyMessageInstalled()
        result = SeverActions_SkyMessageLib.Show(promptText, "Yes", "No", "No (Silent)")
    EndIf
    String choice = "denySilent"
    If result == "Yes"
        choice = "accept"
    ElseIf result == "No"
        choice = "deny"
    EndIf
    _ResolveTradePlan(choice, akSeller, akBuyer, plan, aiTotalGold)
EndFunction

Event OnTradeChoice(String asEventName, String asChoice, Float afAmount, Form akSender)
    ; The card's own counterparty and gold must match the slot, or the answer is for a trade
    ; the slot no longer holds (dropped, keeping the slot for its own card).
    Actor counterparty = PendingTradeSeller
    If PendingTradeSeller == Game.GetPlayer()
        counterparty = PendingTradeBuyer
    EndIf
    If !counterparty || (akSender as Actor) != counterparty || (afAmount as Int) != PendingTradeGold
        Debug.Trace("[SeverActions_Currency] Trade choice '" + asChoice + "' does not match the pending trade - dropped")
        Return
    EndIf
    _ApplyTradeChoice(asChoice)
EndEvent

Function _ApplyTradeChoice(String asChoice)
    {The open card's answer: takes the PendingTrade* slot and resolves it.}
    Actor tSeller = PendingTradeSeller
    Actor tBuyer = PendingTradeBuyer
    Int tGold = PendingTradeGold
    String tPlan = PendingTradePlan
    ; Clear FIRST so a re-entrant prompt can't double-commit the same trade.
    _ClearTradeSlot()
    If tPlan == ""
        Debug.Trace("[SeverActions_Currency] Trade choice '" + asChoice + "' for a slot with no plan - dropped")
        Return
    EndIf
    _ResolveTradePlan(asChoice, tSeller, tBuyer, tPlan, tGold)
EndFunction

Function _ResolveTrade(String asChoice, Actor tSeller, Actor tBuyer, String tItem, Int tQty, Int tGold)
    {Commits, refuses aloud or refuses silently one player trade without a plan: kept for a frame
     an older save resumes in _BeginItemTransaction's SkyMessage fallback (F7).}
    If !tSeller || !tBuyer
        Return
    EndIf
    If asChoice == "accept"
        _DoItemTransaction(tSeller, tBuyer, tItem, tQty, tGold)
    ElseIf asChoice == "deny"
        _NarrateDecline(tSeller, tBuyer, tItem)
    EndIf
EndFunction

Function _ResolveTradePlan(String asChoice, Actor tSeller, Actor tBuyer, String asPlan, Int tGold)
    {Commits, refuses aloud or refuses silently (denySilent, dismiss: nothing happens) one
     planned player trade.}
    If !tSeller || !tBuyer
        Return
    EndIf
    String goods = SeverActionsNativeExt2.Json_GetString(asPlan, "/summary")

    If asChoice == "accept"
        ; The card stood open: the buyer's gold and the seller's stock may have changed since.
        If !_TradeEligibleOrReport(tSeller, tBuyer, goods, 1, tGold)
            Return
        EndIf
        String gone = SeverActionsNativeExt2.ItemList_Shortfall(tSeller, asPlan)
        If gone != ""
            SkyrimNetApi.RegisterEvent("item_purchase_failed", \
                tSeller.GetDisplayName() + " no longer has everything " + tBuyer.GetDisplayName() + " agreed to buy: " + gone + ". Nothing changed hands.", \
                tSeller, tBuyer)
            Return
        EndIf
        _CommitTrade(tSeller, tBuyer, asPlan, tGold)
    ElseIf asChoice == "deny"
        _NarrateDecline(tSeller, tBuyer, goods)
    EndIf
EndFunction

Function _NarrateDecline(Actor tSeller, Actor tBuyer, String asGoods)
    {Narrates the player's refusal so the other party reacts.}
    Actor player = Game.GetPlayer()
    Actor counterparty = tSeller
    If tSeller == player
        counterparty = tBuyer
    EndIf
    SkyrimNetApi.DirectNarration(player.GetDisplayName() + " declined the trade of " + asGoods + " with " + counterparty.GetDisplayName(), counterparty)
EndFunction

Bool Function _Transaction_IsEligible(Actor akSeller, Actor akBuyer, String asItemName, Int aiQuantity, Int aiTotalGold)
    {Shared eligibility — same checks regardless of which side is the speaker.}
    If !akSeller || !akBuyer || asItemName == "" || aiQuantity < 1 || aiTotalGold < 0
        Return False
    EndIf
    If akSeller == akBuyer
        Return False
    EndIf
    If akSeller.IsDead() || akBuyer.IsDead()
        Return False
    EndIf
    If !Gold001
        Return False
    EndIf
    ; The player buyer always pays real coin (conjuring would make the purchase free). An NPC
    ; buyer may come up short when allowConjuredGold is on: _CommitTrade mints the shortfall.
    If akBuyer == Game.GetPlayer() || !SeverActionsNativeExt2.Settings_GetBool("allowConjuredGold")
        If akBuyer.GetItemCount(Gold001) < aiTotalGold
            Return False
        EndIf
    EndIf
    Return True
EndFunction

Bool Function _TradeEligibleOrReport(Actor akSeller, Actor akBuyer, String asItemName, Int aiQuantity, Int aiTotalGold)
    {_Transaction_IsEligible, firing item_purchase_failed with the reason when it fails.}
    If _Transaction_IsEligible(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold)
        Return True
    EndIf
    ; No actor to name in an event: just log.
    If !akSeller || !akBuyer
        Debug.Trace("[SeverActions_Currency] Trade: missing actor - skipping")
        Return False
    EndIf
    String why = " - the deal could not be struck"
    If Gold001 && (akBuyer == Game.GetPlayer() || !SeverActionsNativeExt2.Settings_GetBool("allowConjuredGold")) && akBuyer.GetItemCount(Gold001) < aiTotalGold
        why = " - " + akBuyer.GetDisplayName() + " does not have " + aiTotalGold + " gold"
    EndIf
    SkyrimNetApi.RegisterEvent("item_purchase_failed", \
        akBuyer.GetDisplayName() + " could not complete the purchase of " + asItemName + " from " + akSeller.GetDisplayName() + why, \
        akSeller, akBuyer)
    Return False
EndFunction

String Function _PlanTrade(Actor akSeller, Actor akBuyer, String asItemName, Int aiQuantity, Int aiTotalGold)
    {The ItemList plan for a trade, or "" after firing one item_purchase_failed naming what the
     seller lacks and the closest names they do carry, so the model can retry with names that
     resolve (on a localized game it often passes the English one).}
    String plan = SeverActionsNativeExt2.ItemList_Plan(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold, True, False)
    If SeverActionsNativeExt2.Json_GetInt(plan, "/ok") == 1
        Return plan
    EndIf
    String missing = SeverActionsNativeExt2.Json_GetString(plan, "/missing")
    If missing == ""
        missing = "no item was named"
    EndIf
    SkyrimNetApi.RegisterEvent("item_purchase_failed", \
        akSeller.GetDisplayName() + " cannot sell " + akBuyer.GetDisplayName() + " everything asked for: " + missing + ". Nothing changed hands.", \
        akSeller, akBuyer)
    Return ""
EndFunction

Function _DoItemTransaction(Actor akSeller, Actor akBuyer, String asItemName, Int aiQuantity, Int aiTotalGold)
    {An item-for-gold trade with no card (NPC-to-NPC): checks the gold, plans the list, then
     commits. A failure fires item_purchase_failed with a reason.}
    If !_TradeEligibleOrReport(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold)
        Return
    EndIf
    String plan = _PlanTrade(akSeller, akBuyer, asItemName, aiQuantity, aiTotalGold)
    If plan == ""
        Return
    EndIf
    _CommitTrade(akSeller, akBuyer, plan, aiTotalGold)
EndFunction

Function _CommitTrade(Actor akSeller, Actor akBuyer, String asPlan, Int aiTotalGold)
    {Moves the agreed gold once, then the seller hands each recipient their lines
     (_HandOverLines). A line short at the hand-over refunds what it did not deliver of its
     share (the plan's, by item value). One item_purchased event naming everything and who got
     it, and one ledger row.}
    String goods = SeverActionsNativeExt2.Json_GetString(asPlan, "/summary")

    ; Gold first: the item half walks and animates (up to ~15 s a recipient), where a save, crash
    ; or unload would orphan a gold-last payment; a failed item half refunds instead. An NPC buyer
    ; pays every real coin first and only the shortfall is minted (TransferGold's conjure path
    ; would not debit them at all); the player always pays in full.
    Bool conjureOK = (akBuyer != Game.GetPlayer()) && SeverActionsNativeExt2.Settings_GetBool("allowConjuredGold")
    Int paid = TransferGold(akBuyer, akSeller, aiTotalGold, False)
    ; The minted part never becomes the buyer's: a refund destroys it first and returns only real coin.
    Int minted = 0
    If paid < aiTotalGold && conjureOK
        minted = aiTotalGold - paid
        akSeller.AddItem(Gold001, minted, False)
        Debug.Trace("[SeverActions_Currency] Trade: conjured " + minted + "g shortfall for " + akBuyer.GetDisplayName())
        paid = aiTotalGold
    EndIf
    If paid != aiTotalGold
        ; Eligibility checked the gold, so a short transfer means a race: hand back what moved and
        ; stop before the item half.
        String shortNote = " - the gold never changed hands"
        If paid > 0
            TransferGold(akSeller, akBuyer, paid, False)
            shortNote = " - only " + paid + " of the " + aiTotalGold + " gold changed hands, and it was handed back"
        EndIf
        SkyrimNetApi.RegisterEvent("item_purchase_failed", \
            akBuyer.GetDisplayName() + " could not finish paying " + akSeller.GetDisplayName() + " for " + goods + shortNote, \
            akSeller, akBuyer)
        Return
    EndIf

    Actor[] takers = SeverActionsNativeExt2.ItemList_Recipients(asPlan)
    Int count = takers.Length
    Int[] wanted = Utility.CreateIntArray(count)
    Int i = 0
    While i < count
        wanted[i] = SeverActionsNativeExt2.Json_GetInt(asPlan, "/lines/" + i + "/n")
        ; Someone who died or went away since the plan takes nothing: the buyer, who paid, does.
        If !takers[i] || takers[i].IsDead()
            takers[i] = akBuyer
        EndIf
        i += 1
    EndWhile
    Int[] moved = _HandOverLines(akSeller, SeverActionsNativeExt2.ItemList_Items(asPlan), takers, wanted)

    ; What each line delivered, and what a short line hands back of its share.
    String[] got = Utility.CreateStringArray(count)
    String[] lost = Utility.CreateStringArray(count)
    Int refund = 0
    Int movedAny = 0
    i = 0
    While i < count
        String line = "/lines/" + i
        Int share = SeverActionsNativeExt2.Json_GetInt(asPlan, line + "/share")
        String itemName = SeverActionsNativeExt2.Json_GetString(asPlan, line + "/name")
        String forWho = ""
        If takers[i] != akBuyer
            forWho = " (for " + SeverActionsNativeExt2.Json_GetString(asPlan, line + "/toName") + ")"
        EndIf
        If moved[i] > 0
            got[i] = SeverActions_ModuleBase.CountLabel(moved[i], itemName) + forWho
            movedAny += moved[i]
        EndIf
        If moved[i] < wanted[i]
            lost[i] = SeverActions_ModuleBase.CountLabel(wanted[i] - moved[i], itemName) + forWho
            refund += share - (((share as Float) * (moved[i] as Float) / (wanted[i] as Float)) as Int)
        EndIf
        i += 1
    EndWhile

    If movedAny == 0
        ; Refund it all; the seller holds at least aiTotalGold (just paid).
        If minted > 0
            akSeller.RemoveItem(Gold001, minted, True)
        EndIf
        TransferGold(akSeller, akBuyer, aiTotalGold - minted, False)
        SkyrimNetApi.RegisterEvent("item_purchase_failed", \
            akSeller.GetDisplayName() + " could not hand over " + goods + " to " + akBuyer.GetDisplayName() + " - " + (aiTotalGold - minted) + " gold refunded", \
            akSeller, akBuyer)
        Return
    EndIf

    Int chargedGold = aiTotalGold
    If refund > 0
        ; Minted coin is cancelled first; the rest goes back as real coin.
        Int burn = refund
        If burn > minted
            burn = minted
        EndIf
        If burn > 0
            akSeller.RemoveItem(Gold001, burn, True)
        EndIf
        If refund > burn
            TransferGold(akSeller, akBuyer, refund - burn, False)
        EndIf
        chargedGold = aiTotalGold - refund
    EndIf

    String itemLabel = SeverActions_ModuleBase.JoinLabels(got)
    String eventMsg = akBuyer.GetDisplayName() + " bought " + itemLabel + " from " + akSeller.GetDisplayName() + " for " + chargedGold + " gold"
    If refund > 0 && count > 1
        eventMsg += "; " + SeverActions_ModuleBase.JoinLabels(lost) + " could not be handed over, so " + refund + " of the agreed " + aiTotalGold + " gold went back"
    EndIf
    SkyrimNetApi.RegisterEvent("item_purchased", eventMsg, akSeller, akBuyer)

    ; Ledger source by the player's side (NPC-to-NPC logs nothing); the item label is the
    ; row's reason, shown in the recent-transactions view.
    Actor player = Game.GetPlayer()
    String src = "buy_item"   ; the player buys (or NPC-to-NPC, which logs nothing)
    If akSeller == player
        src = "sell_item"
    EndIf
    _LogToLedger(akBuyer, akSeller, chargedGold, src, itemLabel)
EndFunction

Int[] Function _HandOverLines(Actor akSeller, Form[] akItems, Actor[] akTakers, Int[] aiWanted)
    {The seller walks to each taker in the order the list first names them and hands over their
     lines; returns what each line moved (0 for a taker never reached).}
    Int count = akItems.Length
    Int[] moved = Utility.CreateIntArray(count)
    ; Cleared by hand: some SKSE builds ignore CreateBoolArray's fill (SeverActions_Loot._GiveItem).
    Bool[] served = Utility.CreateBoolArray(count)
    Int i = 0
    While i < count
        served[i] = False
        i += 1
    EndWhile
    i = 0
    While i < count
        If !served[i]
            Actor taker = akTakers[i]
            Bool reached = _WalkAndOffer(akSeller, taker)
            Int j = i
            While j < count
                If !served[j] && akTakers[j] == taker
                    served[j] = True
                    If reached
                        moved[j] = _MoveFromStock(akSeller, taker, akItems[j], aiWanted[j])
                    EndIf
                EndIf
                j += 1
            EndWhile
            If reached
                _EndOffer(akSeller)
            EndIf
        EndIf
        i += 1
    EndWhile
    Return moved
EndFunction

; =============================================================================
; ENTERPRISES - safe-exit stubs: the retainer economy's 24 LLM entry points moved to
; SeverActions_Enterprises (P9-02). Each name stays (F7): a save's suspended frame
; resumes the saved bytecode and must find something here that exits.
; =============================================================================

Bool Function HireRetainer(Actor akActor, String job, String arrangement)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function SwearCampToPlayer(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function RecruitLeaderlessCamp(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function ReleaseCampFromService(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function RenounceCampOath(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function MusterCamp(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function SendCampHome(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function CollectFromRetainer(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function HireSteward(Actor akActor, Int aiWeeklyWage = 100)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function DismissSteward(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function CollectFromSteward(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function PayArrears(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function DismissRetainer(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function GrantLoan(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function RefuseLoan(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function ForgiveLoan(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function ReassureRetainer(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function GrantTaxRelief(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function RaiseHoldTaxes(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function CollectAuthorizedTaxes(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function PressTheDemand(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function BrushOffRetainer(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function NegotiateTerms(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

Bool Function GrantRetainerRaise(Actor akActor)
    {Safe-exit stub: the body moved to SeverActions_Enterprises (P9-02, plan B21).}
    ; M-I-STUB 3.9.14-beta25 (P9-02): moved to SeverActions_Enterprises
    Return False
EndFunction

; ============================================================================
; M-V VERB DISPATCHER (DR10)
; ============================================================================
; The economy's UI verbs (Native/data/verb_table.json) arrive as SeverActions_Verb_Economy
; with the Actions page's 8 pipe fields. This is the ONE script defining OnVerb_Economy (a
; shared callback name runs on every script of the form, F4); Maintenance registers it (DR16).
Event OnVerb_Economy(String eventName, String strArg, Float numArg, Form sender)
    String actionId = SeverActions_ModuleBase.VerbField(strArg, 0)
    String targetName = SeverActions_ModuleBase.VerbField(strArg, 1)
    String target2Name = SeverActions_ModuleBase.VerbField(strArg, 2)
    String strParam = SeverActions_ModuleBase.VerbField(strArg, 3)
    Int intParam = SeverActions_ModuleBase.VerbField(strArg, 4) as Int
    String str2Param = SeverActions_ModuleBase.VerbField(strArg, 5)
    Int targetFid = SeverActions_ModuleBase.VerbField(strArg, 6) as Int
    Int target2Fid = SeverActions_ModuleBase.VerbField(strArg, 7) as Int
    Debug.Trace("[SeverActions_Currency] OnVerb_Economy: " + actionId + " target=" + targetName + " target2=" + target2Name \
        + " str=" + strParam + " int=" + intParam + " str2=" + str2Param + " fid=" + targetFid + " fid2=" + target2Fid)

    ; Exact identity first (the picker's sender, then the encoded FormID), the fuzzy name
    ; last; names are then re-canonicalized to display names.
    Actor target = SeverActions_ModuleBase.VerbActor(sender, targetFid, targetName)
    If !target
        Debug.Trace("[SeverActions_Currency] OnVerb_Economy: could not resolve target '" + targetName + "' for " + actionId)
        Return
    EndIf
    targetName = target.GetDisplayName()
    Actor target2 = SeverActions_ModuleBase.VerbActor(None, target2Fid, target2Name)
    If target2
        target2Name = target2.GetDisplayName()
    ElseIf target2Name != ""
        Debug.Trace("[SeverActions_Currency] OnVerb_Economy: target2 name '" + target2Name + "' did not resolve to an actor (action=" + actionId + ")")
    EndIf

    ; -- Currency (own code) --
    If actionId == "giveGold"
        ; The picker always supplies target2 as an Actor; there is no name fallback.
        If target2
            GiveGold_Execute(target, target2, intParam)
        EndIf

    ElseIf actionId == "collectPayment"
        ; target = Collector, target2 = Payer (matches YAML: akCollector, akPayer);
        ; no payer chosen = collect from the player
        If target2
            CollectPayment_Execute(target, target2, intParam)
        Else
            CollectPayment_Execute(target, Game.GetPlayer(), intParam)
        EndIf

    ElseIf actionId == "extortGold"
        ; target = Extorter, target2 = Victim (matches YAML: akExtorter, akVictim);
        ; no victim chosen = extort the player
        If target2
            ExtortGold_Execute(target, target2, intParam)
        Else
            ExtortGold_Execute(target, Game.GetPlayer(), intParam)
        EndIf

    ; -- Trade (buy/sell). str2Param ('detail') carries the total gold as text
    ;    (the single int slot already holds quantity). --
    ElseIf actionId == "sellItem"
        If target2
            SellItem_Execute(target, target2, strParam, intParam, str2Param as Int)
        EndIf

    ElseIf actionId == "buyItem"
        If target2
            BuyItem_Execute(target, target2, strParam, intParam, str2Param as Int)
        EndIf

    ; -- Crafting (sibling script). strParam = the thing made; target2 = optional
    ;    recipient; intParam = count (the page seeds 1). --
    ElseIf actionId == "cookMeal"
        SeverActions_Crafting craftCook = (Self as Quest) as SeverActions_Crafting
        If craftCook
            craftCook.CookMeal_Internal(target, strParam, target2, intParam)
        EndIf

    ElseIf actionId == "brewPotion"
        SeverActions_Crafting craftBrew = (Self as Quest) as SeverActions_Crafting
        If craftBrew
            craftBrew.BrewPotion_Internal(target, strParam, target2, intParam)
        EndIf

    ElseIf actionId == "craftItem"
        SeverActions_Crafting craftMake = (Self as Quest) as SeverActions_Crafting
        If craftMake
            craftMake.CraftItem_Internal(target, strParam, target2, intParam)
        EndIf

    ElseIf actionId == "commissionItem"
        ; str2Param ('detail') = ETA text; quotedTotal 0 = the smith quotes it.
        SeverActions_Crafting craftOrder = (Self as Quest) as SeverActions_Crafting
        If craftOrder
            craftOrder.CommissionItem_Internal(target, strParam, str2Param, intParam, 0)
        EndIf

    ElseIf actionId == "collectCommission"
        SeverActions_Crafting craftCollect = (Self as Quest) as SeverActions_Crafting
        If craftCollect
            craftCollect.CollectCommission_Internal(target)
        EndIf

    ; -- Debt (sibling script) --
    ElseIf actionId == "createDebt"
        ; target = creditor, target2 = debtor, intParam = amount, strParam = reason
        SeverActions_Debt debtCreate = (Self as Quest) as SeverActions_Debt
        If debtCreate && target2
            String reason = strParam
            If reason == ""
                reason = "debt"
            EndIf
            debtCreate.CreateDebt_Execute(target, target, target2, intParam, reason, 0, 0)
        EndIf

    ElseIf actionId == "addToDebt"
        ; target = creditor, target2 = debtor, intParam = amount
        SeverActions_Debt debtAdd = (Self as Quest) as SeverActions_Debt
        If debtAdd && target2
            debtAdd.AddToDebt_Execute(target, target2, intParam, "additional charges")
        EndIf

    ElseIf actionId == "forgiveDebt"
        ; target = creditor, target2 = debtor
        SeverActions_Debt debtForgive = (Self as Quest) as SeverActions_Debt
        If debtForgive && target2
            debtForgive.ForgiveDebt_Execute(target, target2)
        EndIf

    ElseIf actionId == "createRecurringDebt"
        ; target = creditor (also the speaker), target2 = debtor, intParam = amount per
        ; cycle, strParam = reason, str2Param = interval in days as text (default 7)
        SeverActions_Debt debtRecur = (Self as Quest) as SeverActions_Debt
        If debtRecur && target2
            String rdReason = strParam
            If rdReason == ""
                rdReason = "recurring debt"
            EndIf
            Int rdInterval = str2Param as Int
            If rdInterval <= 0
                rdInterval = 7
            EndIf
            debtRecur.CreateRecurringDebt_Execute(target, target, target2, intParam, rdReason, rdInterval, 0)
        EndIf

    Else
        Debug.Trace("[SeverActions_Currency] OnVerb_Economy: unknown actionId '" + actionId + "' (not a row this dispatcher carries)")
    EndIf

    ; Refresh again now the forwarded call has returned: the DLL's refresh one frame after
    ; routing runs before most verbs have changed their stores.
    SeverActionsNative.Magelight_RefreshPage("world")
    SeverActionsNative.Magelight_RefreshPage("enterprises")
EndEvent
