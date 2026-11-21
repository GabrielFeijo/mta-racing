MtaRaceBetting = {}

local activeBets = {}

local function findPlayerByCharId(charId)
    for _, player in ipairs(getElementsByType("player")) do
        if tonumber(getElementData(player, "char:id")) == tonumber(charId) then
            return player
        end
    end
    return nil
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
    local isValidPhase = run and (run.status == "lobby" or (Config.Currency.allowBettingDuringCountdown and run.status == "countdown"))
    if not isValidPhase then
        return false, "As apostas só são aceitas enquanto a sala está aberta."
    end
    if Config.Race.blockPoliceFromJoining and MtaRaceIntegrations.isPoliceOnDuty(player) then
        return false, "Policiais em serviço não podem apostar em rachas ilegais."
    end

    local amount = math.floor(tonumber(rawAmount) or 0)
    if amount < MtaRaceConfig.Currency.minSideBet or amount > MtaRaceConfig.Currency.maxSideBet then
        return false, string.format(
            "Valor de aposta deve ficar entre R$ %d e R$ %d.",
            MtaRaceConfig.Currency.minSideBet, MtaRaceConfig.Currency.maxSideBet
        )
    end

    local targetParticipant = nil
    for _, pData in ipairs(run.participants) do
        if pData.charId == tonumber(targetCharId) then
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

    local bettorCharId = tonumber(getElementData(player, "char:id")) or 0
    local bettorName = MtaRaceUtils.stripColorCodes(getPlayerName(player))

    activeBets[run.id] = activeBets[run.id] or {}
    local entry = {
        dbId = nil,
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
        if ok and insertId then
            entry.dbId = insertId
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
        local recipient = isElement(bet.bettor) and bet.bettor or findPlayerByCharId(bet.bettorCharId)
        if recipient then
            MtaRaceIntegrations.creditMoney(recipient, bet.amount, bet.currency, "Estorno de aposta corrida #" .. runId)
            MtaRaceIntegrations.notify(recipient, "Sua aposta de R$ " .. bet.amount .. " foi estornada.", "info")
        end
        if bet.dbId then
            MtaRaceDB.exec("UPDATE mta_race_bets SET status = 'refunded', payout = ? WHERE id = ?", bet.amount, bet.dbId)
        end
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
        else
            activeBets[runId] = nil
        end
        return
    end

    local houseFee = math.floor(totalPool * (MtaRaceConfig.Currency.sideBetHouseFeePercent / 100))
    local netPool = math.max(0, totalPool - houseFee)

    for _, bet in ipairs(list) do
        if bet.targetCharId == winnerCharId then
            local payout = math.floor((bet.amount / winningStake) * netPool)
            local recipient = isElement(bet.bettor) and bet.bettor or findPlayerByCharId(bet.bettorCharId)
            if recipient and payout > 0 then
                MtaRaceIntegrations.creditMoney(recipient, payout, payoutCurrency, "Prêmio de aposta corrida #" .. runId)
                MtaRaceIntegrations.notify(recipient, "Você ganhou R$ " .. payout .. " na aposta!", "success")
            end
            if bet.dbId then
                MtaRaceDB.exec("UPDATE mta_race_bets SET status = 'won', payout = ? WHERE id = ?", payout, bet.dbId)
            end
        else
            if bet.dbId then
                MtaRaceDB.exec("UPDATE mta_race_bets SET status = 'lost', payout = 0 WHERE id = ?", bet.dbId)
            end
        end
    end

    activeBets[runId] = nil
end
