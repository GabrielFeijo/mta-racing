MtaRaceBetting = {}

local activeBets = {}

local function persistBetResolution(bet, status, payout)
    local safePayout = math.max(0, math.floor(tonumber(payout) or 0))
    if bet.dbId then
        MtaRaceDB.exec("UPDATE mta_race_bets SET status = ?, payout = ? WHERE id = ?", status, safePayout, bet.dbId)
        return
    end
    bet.pendingStatus = status
    bet.pendingPayout = safePayout
end

local function isPlayerInRun(run, player, charId)
    for _, pData in ipairs(run.participants) do
        if pData.player == player or (charId > 0 and pData.charId == charId) then
            return true
        end
    end
    return false
end

function MtaRaceBetting.hasPlayerBetOnRun(runId, player, charId)
    local list = activeBets[runId]
    if not list then
        return false
    end
    for _, bet in ipairs(list) do
        if bet.bettor == player or (charId and charId > 0 and bet.bettorCharId == charId) then
            return true
        end
    end
    return false
end

function MtaRaceBetting.refundBetsOnTarget(runId, targetCharId, notifyReason)
    local list = activeBets[runId]
    local targetId = tonumber(targetCharId)
    if not list or not MtaRaceUtils.isFiniteNumber(targetId) or targetId <= 0 then
        return 0
    end

    local refundedCount = 0
    for i = #list, 1, -1 do
        local bet = list[i]
        if bet.targetCharId == targetId then
            table.remove(list, i)
            MtaRacePayoutQueue.creditOrQueue(
                bet.bettor,
                bet.bettorCharId,
                bet.amount,
                bet.currency,
                "Estorno aposta piloto ausente corrida #" .. runId,
                notifyReason or string.format("Sua aposta de R$ %d foi estornada pois %s saiu da corrida.", bet.amount, bet.targetName)
            )
            persistBetResolution(bet, "refunded", bet.amount)
            refundedCount = refundedCount + 1
        end
    end

    if #list == 0 then
        activeBets[runId] = nil
    end
    return refundedCount
end

function MtaRaceBetting.getRunBetsSummary(runId)
    local list = activeBets[runId] or {}
    local summary = {}
    for _, bet in ipairs(list) do
        table.insert(summary, {
            bettorName = bet.bettorName,
            targetCharId = bet.targetCharId,
            targetName = bet.targetName,
            amount = bet.amount,
            currency = bet.currency,
        })
    end
    return summary
end

function MtaRaceBetting.placeBet(player, run, targetCharId, rawAmount)
    if not isElement(player) or not getElementData(player, "loggedin") then
        return false, "Jogador não autenticado."
    end

    local currencyCfg = Config.Currency
    local isValidPhase = run and (run.status == "lobby" or (currencyCfg.allowBettingDuringCountdown and run.status == "countdown"))
    if not isValidPhase then
        return false, "As apostas só são aceitas enquanto a sala está aberta."
    end
    if Config.Race.blockPoliceFromJoining and MtaRaceIntegrations.isPoliceOnDuty(player) then
        return false, "Policiais em serviço não podem apostar em rachas ilegais."
    end

    local bettorCharId = MtaRaceIntegrations.getPlayerCharId(player)
    if bettorCharId <= 0 then
        return false, "Personagem inválido para registrar aposta."
    end
    if not currencyCfg.allowParticipantBetting and isPlayerInRun(run, player, bettorCharId) then
        return false, "Corredores inscritos nesta sala não podem fazer apostas paralelas."
    end

    local maxBets = tonumber(currencyCfg.maxBetsPerPlayerPerRun) or 3
    if maxBets > 0 and activeBets[run.id] then
        local existingCount = 0
        for _, bet in ipairs(activeBets[run.id]) do
            if bet.bettorCharId == bettorCharId then
                existingCount = existingCount + 1
            end
        end
        if existingCount >= maxBets then
            return false, string.format("Limite de %d aposta(s) por corrida atingido.", maxBets)
        end
    end

    local numAmount = tonumber(rawAmount)
    if not MtaRaceUtils.isFiniteNumber(numAmount) then
        return false, "Valor de aposta inválido."
    end
    local amount = math.floor(numAmount)
    if amount < currencyCfg.minSideBet or amount > currencyCfg.maxSideBet then
        return false, string.format(
            "Valor de aposta deve ficar entre R$ %d e R$ %d.",
            currencyCfg.minSideBet, currencyCfg.maxSideBet
        )
    end

    local targetIdNum = tonumber(targetCharId)
    if not MtaRaceUtils.isFiniteNumber(targetIdNum) then
        return false, "Piloto escolhido não está inscrito nesta sala."
    end

    local targetParticipant = nil
    for _, pData in ipairs(run.participants) do
        if pData.charId == targetIdNum then
            targetParticipant = pData
            break
        end
    end
    if not targetParticipant then
        return false, "Piloto escolhido não está inscrito nesta sala."
    end

    local currency = run.entryCurrency
    if MtaRaceIntegrations.getBalance(player, currency) < amount then
        return false, currency == "dirty" and "Blocos de dinheiro insuficientes." or "Dinheiro limpo insuficiente."
    end

    if not MtaRaceIntegrations.debitMoney(player, amount, currency, "Aposta em corrida #" .. run.id) then
        return false, "Não foi possível debitar o valor da aposta."
    end

    local bettorName = MtaRaceUtils.stripColorCodes(getPlayerName(player))
    activeBets[run.id] = activeBets[run.id] or {}
    local entry = {
        dbId = nil,
        pendingStatus = nil,
        pendingPayout = nil,
        bettor = player,
        bettorCharId = bettorCharId,
        bettorName = bettorName,
        targetCharId = targetParticipant.charId,
        targetName = targetParticipant.name,
        amount = amount,
        currency = currency,
    }
    table.insert(activeBets[run.id], entry)

    MtaRaceDB.insertAsync(function(ok, insertId)
        if not ok or not insertId then
            return
        end
        entry.dbId = insertId
        if entry.pendingStatus then
            persistBetResolution(entry, entry.pendingStatus, entry.pendingPayout)
            entry.pendingStatus = nil
            entry.pendingPayout = nil
        end
    end, [[
        INSERT INTO mta_race_bets
        (run_id, bettor_char_id, bettor_name, target_char_id, target_name, amount, currency, payout, status)
        VALUES (?, ?, ?, ?, ?, ?, ?, 0, 'pending')
    ]], run.id, bettorCharId, bettorName, targetParticipant.charId, targetParticipant.name, amount, currency)

    return true, entry
end

function MtaRaceBetting.refundAll(runId)
    local list = activeBets[runId]
    if not list then
        return
    end

    for _, bet in ipairs(list) do
        MtaRacePayoutQueue.creditOrQueue(
            bet.bettor,
            bet.bettorCharId,
            bet.amount,
            bet.currency,
            "Estorno de aposta corrida #" .. runId,
            string.format("Sua aposta de R$ %d foi estornada.", bet.amount)
        )
        persistBetResolution(bet, "refunded", bet.amount)
    end

    activeBets[runId] = nil
end

function MtaRaceBetting.settleRunBets(runId, winnerCharId, payoutCurrency)
    local list = activeBets[runId]
    if not list or #list == 0 then
        activeBets[runId] = nil
        return
    end

    if not winnerCharId then
        MtaRaceBetting.refundAll(runId)
        return
    end

    local totalPool = 0
    local winningStake = 0
    local winners = {}

    for _, bet in ipairs(list) do
        totalPool = totalPool + bet.amount
        if bet.targetCharId == winnerCharId then
            winningStake = winningStake + bet.amount
            table.insert(winners, bet)
        end
    end

    if winningStake <= 0 or #winners == 0 then
        if Config.Currency.refundSideBetsIfNoWinnerBet then
            MtaRaceBetting.refundAll(runId)
            return
        end

        for _, bet in ipairs(list) do
            persistBetResolution(bet, "lost", 0)
        end
        activeBets[runId] = nil
        return
    end

    local houseFee = math.floor(totalPool * (Config.Currency.sideBetHouseFeePercent / 100))
    local netPool = math.max(0, totalPool - houseFee)
    local matchEntryCurrency = Config.Currency.sideBetPayoutMatchesEntryCurrency ~= false

    for _, bet in ipairs(list) do
        if bet.targetCharId == winnerCharId then
            local payout = math.floor((bet.amount / winningStake) * netPool)
            local payCurrency = matchEntryCurrency and bet.currency or payoutCurrency
            if payout > 0 then
                MtaRacePayoutQueue.creditOrQueue(
                    bet.bettor,
                    bet.bettorCharId,
                    payout,
                    payCurrency,
                    "Prêmio de aposta corrida #" .. runId,
                    string.format("Você ganhou R$ %d na aposta!", payout)
                )
            end
            persistBetResolution(bet, "won", payout)
        else
            persistBetResolution(bet, "lost", 0)
        end
    end

    activeBets[runId] = nil
end
