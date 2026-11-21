--[[
    ============================================================================
      MTA UNDERGROUND RACING - ARQUIVO CENTRAL DE CONFIGURAÇÕES (config.lua)
    ============================================================================
      Todas as regras, valores, limites, permissões, economia, radar policial,
      NPC, visuais e pistas iniciais estão centralizados aqui.

      Após alterar qualquer valor, salve este arquivo e execute no console:
        restart mta_racing
    ============================================================================
]]

Config = {
    -- Identificação geral do resource
    General = {
        resourceName = "mta_racing",
        chatTag = "#D9482F[MTA RACING]#ECE8DC ",
    },

    -- Comandos de chat
    Commands = {
        panel = "corridas",         -- Abre/fecha o painel principal React
        builder = "criarpista",     -- Inicia diretamente o construtor 3D de circuitos
    },

    -- Teclas de atalho padrão
    Keys = {
        panel = "F7",               -- Abre/fecha o painel
        npcInteract = "e",          -- Interagir com o NPC clandestino
        builderAddCp = "e",         -- Track Builder: marcar checkpoint
        builderAddGrid = "g",       -- Track Builder: marcar vaga no grid de largada
        builderUndo = "z",          -- Track Builder: desfazer último ponto
        builderToggleMode = "x",    -- Track Builder: alternar Sprint / Circuito
        builderFinish = "f",        -- Track Builder: concluir e enviar ao painel
        builderCancel = "backspace",-- Track Builder: cancelar criação
    },

    -- Item obrigatório para correr (ID 372 cadastrado em spc_items)
    Ticket = {
        itemId = 372,               -- ID do item em spc_items ("Chip de Racha Clandestino")
        requiredAmount = 1,         -- Quantidade de chips exigida para abrir/entrar na corrida
        consumeOnStart = true,      -- Se true, consome o chip apenas na largada (nunca no lobby)
        giveAmount = 1,             -- Quantidade entregue por compra no NPC
        priceClean = 5000,          -- Preço unitário no NPC clandestino (em dinheiro limpo)
        npcBuyCooldownMs = 3000,    -- Intervalo mínimo entre compras no NPC (ms)
    },

    -- Moedas, taxas e sistema de apostas paralelas
    Currency = {
        dirtyItemId = 230,          -- ID do dinheiro sujo em spc_items ("Blocos de dinheiro")
        defaultEntryCurrency = "clean",   -- Padrão da entrada: "clean" | "dirty"
        defaultPayoutCurrency = "dirty",  -- Padrão da premiação: "dirty" | "clean"
        defaultEntryFee = 10000,    -- Valor padrão sugerido no Track Studio
        minEntryFee = 1000,         -- Taxa mínima de inscrição por corredor
        maxEntryFee = 2500000,      -- Taxa máxima de inscrição por corredor
        cleanHouseFeePercent = 10,  -- Taxa de retenção quando prêmio é pago em dinheiro limpo (%)
        sideBetHouseFeePercent = 8, -- Taxa do pote nas apostas paralelas vencedoras (%)
        minSideBet = 500,           -- Aposta paralela mínima
        maxSideBet = 1000000,       -- Aposta paralela máxima
        allowBettingDuringCountdown = false, -- Se true, aceita apostas também na contagem regressiva
        refundSideBetsIfNoWinnerBet = true,  -- Estorna apostas paralelas se ninguém apostou no vencedor
    },

    -- Regras de corrida, grid e validação dos circuitos
    Race = {
        -- >>> CONTROLE DE JOGADORES MÍNIMOS <<<
        minPlayers = 1,             -- Mínimo de pilotos para dar largada (1 = permite testar sozinho; em produção use 2+)
        useGlobalMinPlayers = true, -- Se true, aplica Config.Race.minPlayers em TODAS as pistas (inclusive já salvas no MySQL)
        syncStarterCircuitsOnStart = true, -- Atualiza/insere as pistas oficiais abaixo no MySQL ao iniciar (preserva pistas customizadas)

        defaultMinPlayers = 1,      -- Padrão sugerido para novas pistas / pistas iniciais
        defaultMaxPlayers = 8,      -- Máximo de vagas padrão
        minCircuitPlayers = 1,      -- Limite mínimo permitido no Track Studio
        maxCircuitPlayers = 16,     -- Limite máximo permitido no Track Studio

        defaultLaps = 1,            -- Voltas padrão no modo circuito
        minLaps = 1,
        maxLaps = 10,

        defaultTimeLimitSec = 180,  -- Tempo limite padrão (segundos)
        minTimeLimitSec = 45,
        maxTimeLimitSec = 900,

        countdownSec = 5,           -- Contagem regressiva no grid (segundos)
        lobbyAutoCancelSec = 600,   -- Tempo máximo de sala aberta sem largar (segundos)
        abandonGraceSec = 10,       -- Tempo para retornar ao veículo se sair no meio da corrida (segundos)
        ejectGraceSec = 15,         -- Tempo para retornar após ser ejetado em colisão sem cinto/moto (inclui ~5s da animação CRACK do spc_km)
        seatbeltElementData = "veh:ov", -- ElementData usada pelo sistema de cinto (spc_km)
        seatbeltVehicleTypes = {    -- Tipos de veículo que possuem cinto de segurança no spc_km
            Automobile = true,
            Plane = true,
            Helicopter = true,
            Boat = true,
            Train = true,
            ["Monster Truck"] = true,
        },
        freezeOnCountdown = true,   -- Trava veículos no grid durante a contagem regressiva

        checkpointRadius = 8.5,     -- Raio padrão dos checkpoints
        minCheckpointRadius = 4,
        maxCheckpointRadius = 20,
        checkpointHitPadding = 2.0, -- Folga adicional (m) nas bordas para toques tangenciais no marker
        checkpointUseVehicleBounds = true, -- Soma alcance do chassi/para-choque na detecção
        checkpointMaxHeightDiff = 14.0,    -- Diferença máxima de altura (Z) aceita (lombadas/saltos, ignora viadutos altos)
        checkpointRetryIntervalMs = 150,   -- Reenvia confirmação caso haja latência ao cruzar
        checkpointTolerance = 12.0,        -- Tolerância base fixa no servidor (m)
        serverSyncWindowSec = 0.65,        -- Compensação dinâmica (vel_m/s * janela) para absorver sync 300ms + ping
        serverTrackIntervalMs = 150,       -- Amostragem de trajetória & top speed no servidor (ms)
        maxServerValidationRadius = 90.0,  -- Teto máximo anti-cheat na validação do servidor (m)
        minCheckpointsSprint = 3,   -- Mínimo de checkpoints no modo Sprint
        minCheckpointsCircuit = 4,  -- Mínimo de checkpoints no modo Circuito

        minCircuitNameLength = 3,
        maxCircuitNameLength = 80,
        maxDescriptionLength = 250,

        minHealthToJoin = 350,      -- Saúde mínima do veículo (0..1000) para abrir/entrar na corrida
        requireDriverSeat = true,   -- Exige estar no banco do motorista (assento 0)
        requireIntactTiresToJoin = true, -- Bloqueia inscrição com pneu furado
        blockPoliceFromJoining = true,   -- Bloqueia policiais em serviço de participar/apostar/comprar chip

        speedUnitFactor = 187.5,    -- Conversão velocidade MTA -> km/h
        gridSpacingSide = 3.5,      -- Espaçamento lateral automático se faltar vaga no grid
        gridSpacingRow = 6.5,       -- Espaçamento longitudinal automático entre fileiras
        gridSpawnHeightOffset = 0.4,-- Elevação Z ao posicionar no grid

        -- Divisão de premiação por tamanho do pódio finalizado
        podiumSplits = {
            [1] = { 1.00 },
            [2] = { 0.70, 0.30 },
            [3] = { 0.60, 0.25, 0.15 },
        },
    },

    -- Aparência exclusiva de checkpoints 3D, pórticos, prévia, blips e sons
    WorldVisuals = {
        checkpointColor = { 217, 72, 47, 225 },
        finishColor = { 127, 163, 122, 235 },
        nextCheckpointBlipColor = { 236, 232, 220, 175 },
        drawDistance = 420.0,         -- Alcance de renderização dos markers 3D exclusivos (m)
        gatePylonHeight = 1.35,       -- Altura dos balizadores laterais discretos nos CPs comuns (m)
        finishPylonHeight = 1.65,     -- Altura dos balizadores na Linha de Chegada (m)
        showFinishOverheadArch = false,-- Banner aéreo suspenso (false = apenas faixa pintada no asfalto)
        showNextPreview = true,       -- Prévia translúcida no chão do próximo CP (+1) para antecipar curvas
        nextPreviewAlpha = 95,        -- Transparência da prévia CP+1 (0..255)
        useGateShader = true,         -- Shader leve animado nos pilares (fallback automático se indisponível)
        vendorSealRadius = 1.45,      -- Raio do selo holográfico do NPC Clandestino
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
        minAdminLevel = 5,          -- Nível mínimo em elementData "acc:admin"
        checkpointMarkerColor = { 236, 232, 220, 140 },
        gridMarkerColor = { 236, 232, 220, 140 },
        gridMarkerSize = 1.8,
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
        alertDelayMs = 4500,        -- Atraso após a largada para disparar alerta 190/GPS
        radarPulseIntervalMs = 2800,-- Intervalo dos pulsos de atualização da posição dos corredores
        radarPingDisplayMs = 1800,  -- Tempo do aviso "SINAL DE RADAR" na HUD do corredor
        blipIcon = 18,
        blipSize = 2,
        blipColor = { 217, 72, 47, 255 },
        blipVisibleDistance = 6000,
        triggerNotifyPm = true,     -- Dispara evento do resource notify_pm se ativo
        checkAdminDuty = true,      -- Usa exports.spc_admin:isPlayerDuty se ativo
        extraPoliceFactions = {
            [1] = true,             -- DRVV / Trânsito (char:dutyfaction)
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
        subtitle = "Chip de Racha (R$ 5.000 limpo)",
    },

    -- Dimensões da UI CEF React e HUD
    UI = {
        maxPanelWidth = 1280,
        maxPanelHeight = 760,
        widthRatio = 0.90,
        heightRatio = 0.88,
        panelUrl = "http://mta/local/frontend/dist/index.html",
        hudCriticalTimeSec = 20,    -- Tempo restante (s) em que o cronômetro fica vermelho
        hudShowEngineHealth = true, -- Exibe saúde do motor na HUD (não exibida no velocímetro padrão)
        hudShowSeatbelt = true,     -- Exibe status do cinto de segurança (veh:ov) na HUD durante a corrida
    },

    -- Limites das consultas exibidas no painel
    Database = {
        recentRunsLimit = 20,
        recentPlacementsLimit = 25,
        topRacersLimit = 15,
        trackRecordsLimit = 20,
    },

    -- Integrações com outros resources do servidor
    Integrations = {
        useInfobox = true,          -- spc_infobox
        useCarshopNames = true,     -- spc_carshop:getVehicleRealName
        useAnalytics = true,        -- mta-analytics-resource
        useDiscordLogs = true,      -- spc_discordlogs
        discordChannelId = 9,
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

    -- Circuitos iniciais sincronizados pelo banco (coordenadas reais das vias e pistas do servidor/GTA:SA)
    StarterCircuits = {
        {
            name = "Boulevard Centro LS (Circuito)",
            description = "Circuito urbano pelas avenidas largas do Hospital All Saints, Market, Marina, Commerce e Idlewood.",
            mode = "circuit",
            laps = 2,
            timeLimitSec = 300,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 10000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 1234.8, y = -1389.2, z = 13.4, radius = 9.0 },
                { x = 735.8,  y = -1411.8, z = 13.5, radius = 9.0 },
                { x = 645.3,  y = -1642.2, z = 15.1, radius = 9.0 },
                { x = 1095.4, y = -1706.2, z = 13.5, radius = 9.0 },
                { x = 1305.0, y = -1685.7, z = 13.5, radius = 9.0 },
                { x = 1619.4, y = -1866.5, z = 13.5, radius = 9.0 },
                { x = 1827.3, y = -1902.2, z = 13.5, radius = 9.0 },
                { x = 1924.7, y = -1455.3, z = 13.5, radius = 9.0 },
                { x = 1720.8, y = -1357.8, z = 13.5, radius = 9.0 },
                { x = 1460.8, y = -1352.9, z = 13.5, radius = 9.0 },
            },
            startGrid = {
                { x = 1365.0, y = -1382.5, z = 13.5, rot = 92 },
                { x = 1365.0, y = -1386.5, z = 13.5, rot = 92 },
                { x = 1373.0, y = -1382.5, z = 13.5, rot = 92 },
                { x = 1373.0, y = -1386.5, z = 13.5, rot = 92 },
            },
        },
        {
            name = "Orla Santa Maria -> LSIA (Sprint)",
            description = "Arrancada pela rodovia costeira oeste cruzando o píer de Santa Maria até o Aeroporto de LS.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 180,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 12000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = -90.3,  y = -1427.3, z = 12.5, radius = 9.0 },
                { x = 170.5,  y = -1510.7, z = 12.4, radius = 9.0 },
                { x = 377.2,  y = -1709.6, z = 7.6,  radius = 9.0 },
                { x = 408.8,  y = -1778.4, z = 5.6,  radius = 9.0 },
                { x = 604.2,  y = -1733.6, z = 13.7, radius = 9.0 },
                { x = 1035.6, y = -2067.5, z = 11.1, radius = 9.5 },
                { x = 1515.8, y = -2188.7, z = 13.5, radius = 9.5 },
                { x = 1740.9, y = -2161.0, z = 13.6, radius = 9.5 },
            },
            startGrid = {
                { x = -145.0, y = -1410.0, z = 4.2, rot = 255 },
                { x = -146.5, y = -1414.5, z = 4.2, rot = 255 },
                { x = -152.0, y = -1408.0, z = 4.2, rot = 255 },
                { x = -153.5, y = -1412.5, z = 4.2, rot = 255 },
            },
        },
        {
            name = "Arrancada LSIA 09L/27R",
            description = "Pista principal do Aeroporto de Los Santos: asfalto reto puro para testar velocidade final.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 90,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 15000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 1540.0, y = -2494.0, z = 13.6, radius = 9.5 },
                { x = 1720.0, y = -2494.0, z = 13.6, radius = 9.5 },
                { x = 1900.0, y = -2494.0, z = 13.6, radius = 9.5 },
                { x = 2070.0, y = -2494.0, z = 13.6, radius = 10.0 },
            },
            startGrid = {
                { x = 1412.0, y = -2491.5, z = 13.6, rot = 270 },
                { x = 1412.0, y = -2496.5, z = 13.6, rot = 270 },
                { x = 1404.0, y = -2491.5, z = 13.6, rot = 270 },
                { x = 1404.0, y = -2496.5, z = 13.6, rot = 270 },
            },
        },
        {
            name = "Serra de Mulholland (Vinewood Hills)",
            description = "Subida e descida sinuosa pelas curvas de Vinewood Hills acima do letreiro famoso.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 150,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 10000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 377.6,  y = -1217.0, z = 52.9,  radius = 9.0 },
                { x = 732.1,  y = -876.7,  z = 43.0,  radius = 9.0 },
                { x = 762.6,  y = -942.2,  z = 55.6,  radius = 9.0 },
                { x = 1086.4, y = -776.0,  z = 108.5, radius = 9.0 },
                { x = 1446.6, y = -866.6,  z = 53.2,  radius = 9.0 },
                { x = 1502.8, y = -929.5,  z = 37.9,  radius = 9.5 },
            },
            startGrid = {
                { x = 216.0, y = -1070.0, z = 62.2, rot = 228 },
                { x = 213.0, y = -1073.5, z = 62.2, rot = 228 },
                { x = 210.0, y = -1065.0, z = 62.2, rot = 228 },
                { x = 207.0, y = -1068.5, z = 62.2, rot = 228 },
            },
        },
        {
            name = "Rodovia Leste LS -> Palomino Creek",
            description = "Trecho de alta velocidade saindo da costa leste de LS pela autopista rumo ao interior.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 160,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 12000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 2832.9, y = -1140.9, z = 24.9, radius = 9.0 },
                { x = 2894.3, y = -1068.2, z = 11.1, radius = 9.0 },
                { x = 2829.2, y = -503.1,  z = 17.4, radius = 9.5 },
                { x = 2077.2, y = 46.9,    z = 27.5, radius = 9.5 },
                { x = 2213.1, y = 318.6,   z = 32.7, radius = 9.5 },
            },
            startGrid = {
                { x = 2728.0, y = -1467.0, z = 30.5, rot = 342 },
                { x = 2732.0, y = -1468.5, z = 30.5, rot = 342 },
                { x = 2725.5, y = -1474.0, z = 30.5, rot = 342 },
                { x = 2729.5, y = -1475.5, z = 30.5, rot = 342 },
            },
        },
        {
            name = "Las Venturas: The Strip Express",
            description = "Atravessando a avenida principal dos cassinos de LV em linha reta até o Emerald Isle.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 120,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 15000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 2056.0, y = 1220.0, z = 10.8, radius = 9.5 },
                { x = 2056.0, y = 1520.0, z = 10.8, radius = 9.5 },
                { x = 2075.0, y = 1745.0, z = 10.8, radius = 9.5 },
                { x = 2125.0, y = 1980.0, z = 10.8, radius = 9.5 },
                { x = 2125.0, y = 2320.0, z = 10.8, radius = 10.0 },
            },
            startGrid = {
                { x = 2053.5, y = 1005.0, z = 10.8, rot = 0 },
                { x = 2058.5, y = 1005.0, z = 10.8, rot = 0 },
                { x = 2053.5, y = 997.0,  z = 10.8, rot = 0 },
                { x = 2058.5, y = 997.0,  z = 10.8, rot = 0 },
            },
        },
        {
            name = "Deserto Verdant Meadows (Pista 09/27)",
            description = "Aeródromo abandonado em Bone County — arrancada clandestina fora do radar urbano.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 80,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 20000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 40.0,  y = 2503.5, z = 16.5, radius = 9.5 },
                { x = 180.0, y = 2503.5, z = 16.5, radius = 9.5 },
                { x = 310.0, y = 2503.5, z = 16.5, radius = 9.5 },
                { x = 425.0, y = 2503.5, z = 16.5, radius = 10.0 },
            },
            startGrid = {
                { x = -68.0, y = 2501.0, z = 16.5, rot = 270 },
                { x = -68.0, y = 2506.0, z = 16.5, rot = 270 },
                { x = -76.0, y = 2501.0, z = 16.5, rot = 270 },
                { x = -76.0, y = 2506.0, z = 16.5, rot = 270 },
            },
        },
        {
            name = "San Fierro: Easter Bay Runway (SASF)",
            description = "Arrancada clássica na pista sobre a baía de San Fierro (cabeceira 05 até 23).",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 90,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 15000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = -1510.0, y = -17.0,  z = 14.2, radius = 9.5 },
                { x = -1366.0, y = 127.0,  z = 14.2, radius = 9.5 },
                { x = -1220.0, y = 273.0,  z = 14.2, radius = 9.5 },
                { x = -1085.0, y = 408.0,  z = 14.2, radius = 10.0 },
            },
            startGrid = {
                { x = -1643.0, y = -154.0, z = 14.2, rot = 315 },
                { x = -1647.0, y = -150.0, z = 14.2, rot = 315 },
                { x = -1649.0, y = -160.0, z = 14.2, rot = 315 },
                { x = -1653.0, y = -156.0, z = 14.2, rot = 315 },
            },
        },
    },
}

-- Aliases internos para compatibilidade limpa com os módulos compartilhados
Config.ResourceName = Config.General.resourceName
Config.ChatTag = Config.General.chatTag
Config.BuilderAuth = Config.Builder
MtaRaceConfig = Config
