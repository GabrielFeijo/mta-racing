--[[
    ============================================================================
      MTA UNDERGROUND RACING - ARQUIVO CENTRAL DE CONFIGURAÇÕES (config.lua)
    ============================================================================
      Todas as regras, valores, limites, permissões, economia, radar policial,
      NPC e visuais estão centralizados aqui. Os 10 traçados iniciais ficam em
      shared/starter-circuits.lua.

      Após alterar qualquer valor, salve este arquivo e execute no console:
        restart mta_racing
    ============================================================================
]]

Config = {
    -- Identificação geral do resource
    General = {
        chatTag = "#D9482F[MTA RACING]#ECE8DC ",
    },

    -- Comandos de chat
    Commands = {
        panel = "corridas",             -- Abre/fecha o painel principal React
        builder = "criarpista",         -- Inicia diretamente o construtor 3D de circuitos
        claimPayout = "resgatarcorrida",-- Resgata prêmios ou estornos pendentes
    },

    -- Teclas de atalho padrão
    Keys = {
        panel = "F7",                   -- Abre/fecha o painel
        npcInteract = "e",              -- Interagir com o NPC clandestino
        builderAddCp = "k",             -- Track Builder: marcar checkpoint
        builderAddGrid = "l",           -- Track Builder: marcar vaga no grid de largada
        builderUndo = "u",              -- Track Builder: desfazer último ponto
        builderToggleMode = "m",        -- Track Builder: alternar Sprint / Circuito
        builderFinish = "p",            -- Track Builder: concluir e enviar ao painel
        builderCancel = "backspace",    -- Track Builder: cancelar criação
    },

    -- Item obrigatório para correr (ID 372 cadastrado no resource de itens)
    Ticket = {
        itemId = 372,                   -- ID do item ("Chip de Racha Clandestino")
        requiredAmount = 1,             -- Quantidade de chips exigida para abrir/entrar na corrida
        consumeOnStart = true,          -- Se true, consome o chip apenas na largada (nunca no lobby)
        giveAmount = 1,                 -- Quantidade entregue por compra no NPC
        priceClean = 5000,              -- Preço unitário no NPC clandestino (em dinheiro limpo)
        npcBuyCooldownMs = 3000,        -- Intervalo mínimo entre compras no NPC (ms)
    },

    -- Moedas, taxas e sistema de apostas paralelas
    Currency = {
        dirtyItemId = 230,              -- ID do dinheiro sujo no resource de itens ("Blocos de dinheiro")
        defaultEntryCurrency = "clean",   -- Padrão da entrada: "clean" | "dirty"
        defaultPayoutCurrency = "dirty",  -- Padrão da premiação: "dirty" | "clean"
        defaultEntryFee = 10000,        -- Valor padrão sugerido no Track Studio
        minEntryFee = 1000,             -- Taxa mínima de inscrição por corredor
        maxEntryFee = 2500000,          -- Taxa máxima de inscrição por corredor
        cleanHouseFeePercent = 10,      -- Taxa de retenção quando prêmio é pago em dinheiro limpo (%)
        sideBetHouseFeePercent = 8,     -- Taxa do pote nas apostas paralelas vencedoras (%)
        minSideBet = 500,               -- Aposta paralela mínima
        maxSideBet = 1000000,           -- Aposta paralela máxima
        maxBetsPerPlayerPerRun = 3,     -- Máximo de apostas por jogador na mesma sala
        sideBetPayoutMatchesEntryCurrency = true, -- Se true, paga apostas vencedoras na mesma moeda apostada
        allowBettingDuringCountdown = false, -- Se true, aceita apostas também na contagem regressiva
        allowParticipantBetting = false,     -- Se false, pilotos inscritos na sala não podem apostar nela
        refundSideBetsIfNoWinnerBet = true,  -- Estorna apostas paralelas se ninguém apostou no vencedor
    },

    -- Regras de corrida, grid e validação dos circuitos
    Race = {
        -- >>> CONTROLE DE JOGADORES MÍNIMOS <<<
        minPlayers = 1,                 -- Mínimo de pilotos para dar largada (1 = permite testar sozinho; em produção use 2+)
        useGlobalMinPlayers = true,     -- Se true, aplica Config.Race.minPlayers em TODAS as pistas
        allowSoloCurrencyConversion = false, -- Se false, corridas com 1 piloto pagam na mesma moeda da entrada
        syncStarterCircuitsOnStart = true,   -- Atualiza/insere as pistas oficiais no MySQL ao iniciar

        defaultMinPlayers = 1,          -- Padrão sugerido para novas pistas / testes solo
        defaultMaxPlayers = 8,          -- Máximo de vagas padrão
        minCircuitPlayers = 1,          -- Limite mínimo permitido no Track Studio
        maxCircuitPlayers = 16,         -- Limite máximo permitido no Track Studio

        defaultLaps = 1,                -- Voltas padrão no modo circuito
        minLaps = 1,
        maxLaps = 10,

        defaultTimeLimitSec = 180,      -- Tempo limite padrão (segundos)
        minTimeLimitSec = 45,
        maxTimeLimitSec = 900,

        countdownSec = 5,               -- Contagem regressiva no grid (segundos)
        lobbyAutoCancelSec = 600,       -- Tempo máximo de sala aberta sem largar (segundos)
        abandonGraceSec = 10,           -- Tempo para retornar ao veículo se sair no meio da corrida (segundos)
        ejectGraceSec = 15,             -- Tempo para retornar após ejeção sem cinto/moto
        seatbeltElementData = "veh:seatbelt", -- ElementData usada pelo sistema de cinto
        seatbeltKeyLabel = "X",         -- Rótulo da tecla exibida na HUD para o cinto
        seatbeltVehicleTypes = {        -- Tipos de veículo que possuem cinto de segurança
            Automobile = true,
            Plane = true,
            Helicopter = true,
            Boat = true,
            Train = true,
            ["Monster Truck"] = true,
        },
        freezeOnCountdown = true,       -- Trava veículos no grid durante a contagem regressiva

        checkpointRadius = 8.5,         -- Raio padrão dos checkpoints
        minCheckpointRadius = 4,
        maxCheckpointRadius = 20,
        checkpointHitPadding = 2.0,     -- Folga adicional (m) nas bordas para toques tangenciais
        checkpointUseVehicleBounds = true, -- Soma alcance do chassi/para-choque na detecção
        checkpointMaxHeightDiff = 14.0,    -- Diferença máxima de altura (Z) aceita
        checkpointRetryIntervalMs = 150,   -- Reenvia confirmação caso haja latência ao cruzar
        checkpointTolerance = 8.0,         -- Tolerância base fixa no servidor (m)
        serverSyncWindowSec = 0.45,        -- Compensação dinâmica (vel_m/s * janela) para absorver ping
        serverTrackIntervalMs = 150,       -- Amostragem de trajetória & top speed no servidor (ms)
        maxServerValidationRadius = 55.0,  -- Teto máximo anti-cheat na validação do servidor (m)
        minCheckpointIntervalMs = 350,     -- Intervalo mínimo (ms) entre checkpoints consecutivos
        minCheckpointsSprint = 3,       -- Mínimo de checkpoints no modo Sprint
        minCheckpointsCircuit = 4,      -- Mínimo de checkpoints no modo Circuito
        maxCheckpointsPerCircuit = 80,  -- Limite máximo de checkpoints por circuito
        maxGridSlotsPerCircuit = 16,    -- Limite máximo de vagas de grid por circuito

        minCircuitNameLength = 3,
        maxCircuitNameLength = 80,
        maxDescriptionLength = 250,

        minHealthToJoin = 350,          -- Saúde mínima do veículo (0..1000) para abrir/entrar na corrida
        requireDriverSeat = true,       -- Exige estar no banco do motorista (assento 0)
        requireIntactTiresToJoin = true,-- Bloqueia inscrição/largada com pneu furado
        blockPoliceFromJoining = true,  -- Bloqueia policiais em serviço de participar/apostar/comprar chip

        speedUnitFactor = 187.5,        -- Conversão velocidade MTA -> km/h
        gridSpacingSide = 3.5,          -- Espaçamento lateral automático se faltar vaga no grid
        gridSpacingRow = 6.5,           -- Espaçamento longitudinal automático entre fileiras
        gridSpawnHeightOffset = 0.4,    -- Elevação Z ao posicionar no grid

        -- Divisão de premiação por tamanho do pódio finalizado
        podiumSplits = {
            [1] = { 1.00 },
            [2] = { 0.70, 0.30 },
            [3] = { 0.60, 0.25, 0.15 },
        },
    },

    -- Aparência exclusiva de checkpoints 3D, pórticos, prévia, blips e sons
    WorldVisuals = {
        nextCheckpointBlipColor = { 236, 232, 220, 175 },
        drawDistance = 420.0,           -- Alcance de renderização dos markers 3D exclusivos (m)
        gatePylonHeight = 1.85,         -- Altura dos balizadores laterais track-day nos CPs comuns (m)
        finishPylonHeight = 2.35,       -- Altura dos balizadores na Linha de Chegada (m)
        showFinishOverheadArch = false, -- Banner aéreo suspenso (false = apenas faixa pintada no asfalto)
        showNextPreview = true,         -- Prévia translúcida no chão do próximo CP (+1)
        nextPreviewAlpha = 95,          -- Transparência da prévia CP+1 (0..255)
        useGateShader = true,           -- Shader leve nos pilares sem escrita de profundidade (fallback automático)
        vendorSealRadius = 1.45,        -- Raio do selo pintado do NPC Clandestino
        checkpointBlipIcon = 0,
        finishBlipIcon = 53,
        blipVisibleDistance = 6000,
        checkpointHitSound = 43,
        countdownTickSound = 44,
        countdownGoSound = 45,
    },

    -- Permissão e visual do construtor 3D de pistas (Track Studio)
    Builder = {
        aclGroups = { "Admin", "Console", "RaceAdmin" },
        minAdminLevel = 5,              -- Nível mínimo em elementData "acc:admin"
        checkpointMarkerColor = { 236, 232, 220, 140 },
        lineColorSprint = { 236, 232, 220, 200 },
        lineColorLoop = { 200, 164, 85, 200 },
        lineWidth = 4,
        addCpSound = 43,
        addGridSound = 42,
        undoSound = 41,
    },

    -- Alerta policial e rastreamento por pulsos estilo radar no GPS
    Police = {
        enabled = true,
        alertDelayMs = 4500,            -- Atraso após a largada para disparar alerta 190/GPS
        radarPulseIntervalMs = 2800,    -- Intervalo dos pulsos de atualização da posição dos corredores
        radarPingDisplayMs = 1800,      -- Tempo do aviso "SINAL DE RADAR" na HUD do corredor
        blipIcon = 18,
        blipSize = 2,
        blipColor = { 217, 72, 47, 255 },
        blipVisibleDistance = 6000,
        triggerNotifyPm = true,         -- Dispara evento do resource notify_pm se ativo
        checkAdminDuty = true,          -- Usa exports[admin]:isPlayerDuty se ativo — desative caso seu servidor use isso apenas para serviço administrativo
        extraPoliceFactions = {
            [1] = true,                 -- DRVV / Trânsito (char:dutyfaction)
        },
        policeAclGroups = { "Police", "Policial", "PRF" },
    },

    -- NPC clandestino vendedor do Chip de Racha (dinheiro limpo)
    NpcVendor = {
        enabled = true,
        skinId = 29,
        x = 2636.0,
        y = -2014.5,
        z = 13.55,
        rot = 0,
        interior = 0,
        dimension = 0,
        interactRadius = 3.2,
        labelDrawDistance = 14,
        markerSize = 1.3,
        markerColor = { 217, 72, 47, 110 },
        showMapBlip = false,
        blipIcon = 55,
        blipDistance = 250,
        title = "Contato Clandestino",
    },

    -- Dimensões da UI CEF React e HUD
    UI = {
        maxPanelWidth = 1280,
        maxPanelHeight = 760,
        widthRatio = 0.90,
        heightRatio = 0.88,
        panelUrl = "http://mta/local/frontend/dist/index.html",
        hudCriticalTimeSec = 20,        -- Tempo restante (s) em que o cronômetro fica vermelho
        hudShowEngineHealth = true,     -- Exibe saúde do motor na HUD
        hudShowSeatbelt = true,         -- Exibe status do cinto de segurança (veh:seatbelt) na HUD
    },

    -- Limites das consultas exibidas no painel
    Database = {
        recentRunsLimit = 20,
        recentPlacementsLimit = 25,
        topRacersLimit = 15,
        trackRecordsLimit = 20,
    },

    -- Limites de frequência para eventos vindos do cliente (ms)
    RateLimits = {
        requestSnapshot = 500,
        requestRunDetails = 400,
        raceAction = 600,
        placeBet = 500,
        circuitAdmin = 1000,
    },

    -- Integrações com outros resources do servidor
    Integrations = {
        useInfobox = true,              -- spc_infobox (ou resource configurado abaixo)
        useCarshopNames = true,         -- carshop:getVehicleRealName
        useAnalytics = true,            -- mta_analytics_resource
        useDiscordLogs = true,          -- spc_discordlogs
        discordChannelId = 9,
        resources = {
            mysql = "spc_mysql",
            items = "spc_items",
            infobox = "spc_infobox",
            admin = "spc_admin",
            carshop = "spc_carshop",
            discordLogs = "spc_discordlogs",
            notifyPm = "notify_pm",
        },
    },

    -- Veículos elegíveis (exclui caminhões pesados, aeronaves, barcos e viaturas comuns)
    AllowedVehicleTypes = {
        Automobile = true,
        Bike = true,
    },
    BlockedVehicleModels = {
        [403] = true, [406] = true, [407] = true, [408] = true, [414] = true,
        [416] = true, [427] = true, [431] = true, [432] = true, [433] = true,
        [437] = true, [443] = true, [455] = true, [456] = true, [490] = true,
        [498] = true, [499] = true, [514] = true, [515] = true, [524] = true,
        [525] = true, [528] = true, [544] = true, [573] = true, [578] = true,
        [596] = true, [597] = true, [598] = true, [599] = true, [601] = true,
    },

    -- Preenchido por shared/starter-circuits.lua
    StarterCircuits = {},
}
