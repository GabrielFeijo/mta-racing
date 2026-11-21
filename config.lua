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
        gatePylonHeight = 1.85,       -- Altura dos balizadores laterais track-day nos CPs comuns (m)
        finishPylonHeight = 2.35,     -- Altura dos balizadores na Linha de Chegada (m)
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
            name = "High Stakes: El Corona -> Orla Santa Maria",
            description = "Arrancada clássica saindo de El Corona por Verdant Bluffs e Verona Beach até a avenida costeira de Santa Maria.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 180,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 10000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 1909.62, y = -1932.25, z = 13.53, radius = 9.0 },
                { x = 1871.62, y = -1932.25, z = 13.41, radius = 9.0 },
                { x = 1821.50, y = -1922.25, z = 13.52, radius = 9.0 },
                { x = 1821.50, y = -1832.38, z = 13.53, radius = 9.0 },
                { x = 1718.12, y = -1812.25, z = 13.40, radius = 9.0 },
                { x = 1659.50, y = -1872.12, z = 13.53, radius = 9.0 },
                { x = 1389.13, y = -1872.12, z = 13.53, radius = 9.0 },
                { x = 1312.38, y = -1852.13, z = 13.53, radius = 9.0 },
                { x = 1312.38, y = -1619.63, z = 13.53, radius = 9.0 },
                { x = 1314.00, y = -1551.37, z = 13.53, radius = 9.0 },
                { x = 1357.50, y = -1405.50, z = 13.40, radius = 9.0 },
                { x = 1297.37, y = -1572.13, z = 13.53, radius = 9.0 },
                { x = 1149.88, y = -1572.00, z = 13.90, radius = 9.0 },
                { x = 1149.87, y = -1712.12, z = 13.90, radius = 9.0 },
                { x = 1037.38, y = -1712.25, z = 13.53, radius = 9.0 },
                { x = 1023.12, y = -1814.37, z = 14.03, radius = 9.0 },
                { x = 765.50, y = -1782.37, z = 12.90, radius = 9.0 },
                { x = 578.87, y = -1737.12, z = 13.15, radius = 9.0 },
                { x = 292.87, y = -1708.12, z = 7.03, radius = 9.0 },
                { x = 201.88, y = -1642.11, z = 13.91, radius = 9.0 },
                { x = 179.25, y = -1614.12, z = 14.38, radius = 10.0 },
            },
            startGrid = {
                { x = 1936.12, y = -1933.80, z = 13.53, rot = 90.0 },
                { x = 1936.12, y = -1930.70, z = 13.53, rot = 90.0 },
                { x = 1942.62, y = -1933.80, z = 13.53, rot = 90.0 },
                { x = 1942.62, y = -1930.70, z = 13.53, rot = 90.0 },
                { x = 1949.12, y = -1933.80, z = 13.53, rot = 90.0 },
                { x = 1949.12, y = -1930.70, z = 13.53, rot = 90.0 },
                { x = 1955.62, y = -1933.80, z = 13.53, rot = 90.0 },
                { x = 1955.62, y = -1930.70, z = 13.53, rot = 90.0 },
            },
        },
        {
            name = "Little Loop: Idlewood & East Los Santos",
            description = "Circuito urbano veloz pelas avenidas largas de Idlewood, Alhambra, East Los Santos e Ganton.",
            mode = "circuit",
            laps = 2,
            timeLimitSec = 240,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 10000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 1922.62, y = -1932.25, z = 13.53, radius = 9.0 },
                { x = 1960.62, y = -1932.25, z = 13.53, radius = 9.0 },
                { x = 2051.00, y = -1932.00, z = 13.53, radius = 9.0 },
                { x = 2081.50, y = -1894.38, z = 13.53, radius = 9.0 },
                { x = 2218.50, y = -1894.37, z = 13.53, radius = 9.0 },
                { x = 2219.62, y = -1691.62, z = 13.78, radius = 9.0 },
                { x = 2197.00, y = -1642.75, z = 15.40, radius = 9.0 },
                { x = 2212.38, y = -1384.25, z = 23.90, radius = 9.0 },
                { x = 2270.75, y = -1384.12, z = 23.90, radius = 9.0 },
                { x = 2271.12, y = -1147.00, z = 26.77, radius = 9.0 },
                { x = 2069.25, y = -1089.38, z = 24.90, radius = 9.0 },
                { x = 2056.75, y = -1135.75, z = 23.77, radius = 9.0 },
                { x = 1866.75, y = -1135.75, z = 23.78, radius = 9.0 },
                { x = 1849.25, y = -1180.75, z = 23.77, radius = 9.0 },
                { x = 1849.25, y = -1383.75, z = 13.53, radius = 9.0 },
                { x = 1849.00, y = -1489.63, z = 13.40, radius = 9.0 },
                { x = 1821.50, y = -1583.63, z = 13.40, radius = 9.0 },
                { x = 1821.50, y = -1802.25, z = 13.53, radius = 9.0 },
                { x = 1821.62, y = -1867.50, z = 13.40, radius = 9.0 },
                { x = 1830.62, y = -1932.25, z = 13.50, radius = 9.0 },
                { x = 1864.62, y = -1932.25, z = 13.40, radius = 10.0 },
            },
            startGrid = {
                { x = 1898.12, y = -1930.70, z = 13.53, rot = 270.0 },
                { x = 1898.12, y = -1933.80, z = 13.53, rot = 270.0 },
                { x = 1891.62, y = -1930.70, z = 13.53, rot = 270.0 },
                { x = 1891.62, y = -1933.80, z = 13.53, rot = 270.0 },
                { x = 1885.12, y = -1930.70, z = 13.51, rot = 270.0 },
                { x = 1885.12, y = -1933.80, z = 13.51, rot = 270.0 },
                { x = 1878.62, y = -1930.70, z = 13.46, rot = 270.0 },
                { x = 1878.62, y = -1933.80, z = 13.46, rot = 270.0 },
            },
        },
        {
            name = "City Circuit: Market & Rodeo Boulevard",
            description = "Circuito técnico pelas avenidas comerciais de Market, Marina, Rodeo e Verona Beach.",
            mode = "circuit",
            laps = 2,
            timeLimitSec = 300,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 12000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 941.38, y = -1572.25, z = 13.53, radius = 9.0 },
                { x = 903.38, y = -1572.25, z = 13.53, radius = 9.0 },
                { x = 837.50, y = -1613.62, z = 13.53, radius = 9.0 },
                { x = 771.50, y = -1586.50, z = 13.53, radius = 9.0 },
                { x = 584.50, y = -1586.63, z = 16.15, radius = 9.0 },
                { x = 447.75, y = -1588.00, z = 25.40, radius = 9.0 },
                { x = 374.63, y = -1586.75, z = 31.27, radius = 9.0 },
                { x = 241.13, y = -1569.13, z = 33.15, radius = 9.0 },
                { x = 291.25, y = -1493.38, z = 32.77, radius = 9.0 },
                { x = 245.13, y = -1492.75, z = 24.03, radius = 9.0 },
                { x = 199.75, y = -1524.12, z = 14.02, radius = 9.0 },
                { x = 206.38, y = -1468.12, z = 12.90, radius = 9.0 },
                { x = 259.25, y = -1419.87, z = 13.65, radius = 9.0 },
                { x = 475.12, y = -1293.88, z = 15.40, radius = 9.0 },
                { x = 249.63, y = -1438.75, z = 13.53, radius = 9.0 },
                { x = 146.13, y = -1556.37, z = 10.52, radius = 9.0 },
                { x = 180.50, y = -1515.00, z = 12.53, radius = 9.0 },
                { x = 245.12, y = -1492.75, z = 24.02, radius = 9.0 },
                { x = 291.25, y = -1493.37, z = 32.78, radius = 9.0 },
                { x = 507.37, y = -1343.63, z = 16.03, radius = 9.0 },
                { x = 797.38, y = -1321.62, z = 13.28, radius = 9.0 },
                { x = 797.38, y = -1144.13, z = 23.77, radius = 9.0 },
                { x = 942.50, y = -1144.75, z = 23.77, radius = 9.0 },
                { x = 942.50, y = -1220.75, z = 16.77, radius = 9.0 },
                { x = 1058.50, y = -1220.63, z = 17.15, radius = 9.0 },
                { x = 1058.50, y = -1280.62, z = 13.90, radius = 9.0 },
                { x = 1342.50, y = -1280.75, z = 13.65, radius = 9.0 },
                { x = 1342.50, y = -1405.50, z = 13.40, radius = 9.0 },
                { x = 1058.13, y = -1395.38, z = 13.65, radius = 9.0 },
                { x = 1033.37, y = -1572.25, z = 13.53, radius = 9.0 },
                { x = 999.37, y = -1572.25, z = 13.53, radius = 10.0 },
            },
            startGrid = {
                { x = 965.88, y = -1573.80, z = 13.53, rot = 90.0 },
                { x = 965.88, y = -1570.70, z = 13.53, rot = 90.0 },
                { x = 972.38, y = -1573.80, z = 13.53, rot = 90.0 },
                { x = 972.38, y = -1570.70, z = 13.53, rot = 90.0 },
                { x = 978.88, y = -1573.80, z = 13.53, rot = 90.0 },
                { x = 978.88, y = -1570.70, z = 13.53, rot = 90.0 },
                { x = 985.38, y = -1573.80, z = 13.53, rot = 90.0 },
                { x = 985.38, y = -1570.70, z = 13.53, rot = 90.0 },
            },
        },
        {
            name = "Vinewood Boulevard -> Orla Marina (Sprint)",
            description = "Travessia de alta velocidade cortando o corredor de Vinewood e Temple até a descida costeira de Marina.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 200,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 12000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 1849.25, y = -1269.62, z = 13.53, radius = 9.0 },
                { x = 1849.25, y = -1231.62, z = 16.72, radius = 9.0 },
                { x = 1828.50, y = -1180.87, z = 23.77, radius = 9.0 },
                { x = 1734.87, y = -1160.75, z = 23.77, radius = 9.0 },
                { x = 1444.75, y = -1160.75, z = 23.77, radius = 9.0 },
                { x = 1369.75, y = -1140.88, z = 23.77, radius = 9.0 },
                { x = 1312.63, y = -1145.00, z = 23.78, radius = 9.0 },
                { x = 1193.25, y = -1145.50, z = 23.77, radius = 9.0 },
                { x = 1132.50, y = -1144.87, z = 23.77, radius = 9.0 },
                { x = 852.50, y = -1144.88, z = 23.77, radius = 9.0 },
                { x = 797.38, y = -1144.12, z = 23.77, radius = 9.0 },
                { x = 773.87, y = -1055.63, z = 24.52, radius = 9.0 },
                { x = 630.63, y = -1214.63, z = 18.15, radius = 9.0 },
                { x = 638.37, y = -1279.62, z = 16.40, radius = 9.0 },
                { x = 627.25, y = -1586.75, z = 15.65, radius = 9.0 },
                { x = 415.88, y = -1588.00, z = 26.40, radius = 9.0 },
                { x = 295.25, y = -1582.50, z = 32.78, radius = 9.0 },
                { x = 241.13, y = -1569.12, z = 33.15, radius = 9.0 },
                { x = 279.00, y = -1481.88, z = 31.53, radius = 9.0 },
                { x = 176.38, y = -1512.25, z = 12.40, radius = 9.0 },
                { x = 239.12, y = -1434.13, z = 13.40, radius = 9.0 },
                { x = 475.13, y = -1293.88, z = 15.40, radius = 9.0 },
                { x = 222.38, y = -1464.62, z = 13.15, radius = 9.0 },
                { x = 153.63, y = -1562.75, z = 11.40, radius = 9.0 },
                { x = 196.19, y = -1611.41, z = 14.53, radius = 9.0 },
                { x = 218.89, y = -1639.35, z = 13.46, radius = 10.0 },
            },
            startGrid = {
                { x = 1847.70, y = -1296.12, z = 13.53, rot = 0.0 },
                { x = 1850.80, y = -1296.12, z = 13.53, rot = 0.0 },
                { x = 1847.70, y = -1302.62, z = 13.53, rot = 0.0 },
                { x = 1850.80, y = -1302.62, z = 13.53, rot = 0.0 },
                { x = 1847.70, y = -1309.12, z = 13.53, rot = 0.0 },
                { x = 1850.80, y = -1309.12, z = 13.53, rot = 0.0 },
                { x = 1847.70, y = -1315.62, z = 13.53, rot = 0.0 },
                { x = 1850.80, y = -1315.62, z = 13.53, rot = 0.0 },
            },
        },
        {
            name = "Fuga das Docas: Willowfield -> Palomino Creek",
            description = "Rota clandestina partindo da zona portuária de Willowfield pelas vias industriais até Palomino Creek.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 260,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 15000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 2644.00, y = -1932.25, z = 13.53, radius = 9.0 },
                { x = 2606.00, y = -1932.19, z = 13.53, radius = 9.0 },
                { x = 2431.63, y = -1932.37, z = 13.53, radius = 9.0 },
                { x = 2413.75, y = -1972.25, z = 13.53, radius = 9.0 },
                { x = 2213.63, y = -1972.25, z = 13.53, radius = 9.0 },
                { x = 2230.00, y = -1651.62, z = 15.40, radius = 9.0 },
                { x = 2204.87, y = -1612.38, z = 17.77, radius = 9.0 },
                { x = 2212.38, y = -1384.25, z = 23.90, radius = 9.0 },
                { x = 2270.75, y = -1384.12, z = 23.90, radius = 9.0 },
                { x = 2271.12, y = -1147.00, z = 26.77, radius = 9.0 },
                { x = 2069.25, y = -1089.38, z = 24.90, radius = 9.0 },
                { x = 2056.75, y = -1135.75, z = 23.77, radius = 9.0 },
                { x = 1866.75, y = -1135.75, z = 23.77, radius = 9.0 },
                { x = 1880.75, y = -1046.00, z = 23.77, radius = 9.0 },
                { x = 1982.00, y = -1053.00, z = 24.40, radius = 9.0 },
                { x = 2047.00, y = -977.88, z = 44.15, radius = 9.0 },
                { x = 2165.00, y = -1005.00, z = 62.90, radius = 9.0 },
                { x = 2216.25, y = -1124.37, z = 25.77, radius = 9.0 },
                { x = 2033.00, y = -1030.87, z = 35.65, radius = 9.0 },
                { x = 1749.12, y = -1039.75, z = 43.40, radius = 9.0 },
                { x = 1652.87, y = -942.37, z = 34.40, radius = 9.0 },
                { x = 1646.12, y = -831.13, z = 58.53, radius = 9.0 },
                { x = 1504.50, y = -935.00, z = 37.90, radius = 9.0 },
                { x = 1364.00, y = -943.50, z = 34.15, radius = 9.0 },
                { x = 1258.00, y = -926.13, z = 42.65, radius = 9.0 },
                { x = 1160.25, y = -942.62, z = 42.90, radius = 9.0 },
                { x = 1162.62, y = -733.25, z = 61.15, radius = 9.0 },
                { x = 1244.75, y = -514.38, z = 29.40, radius = 9.0 },
                { x = 1260.00, y = -386.50, z = 2.65, radius = 9.0 },
                { x = 1461.00, y = -314.12, z = 1.27, radius = 9.0 },
                { x = 1775.00, y = -347.00, z = 47.02, radius = 9.0 },
                { x = 1833.12, y = -342.50, z = 43.90, radius = 9.0 },
                { x = 1871.12, y = -286.87, z = 37.65, radius = 9.0 },
                { x = 1904.50, y = 43.50, z = 34.65, radius = 9.0 },
                { x = 2235.75, y = 41.62, z = 26.40, radius = 9.0 },
                { x = 2271.75, y = 41.62, z = 26.40, radius = 10.0 },
            },
            startGrid = {
                { x = 2670.50, y = -1933.80, z = 13.53, rot = 90.0 },
                { x = 2670.50, y = -1930.70, z = 13.53, rot = 90.0 },
                { x = 2677.00, y = -1933.80, z = 13.53, rot = 90.0 },
                { x = 2677.00, y = -1930.70, z = 13.53, rot = 90.0 },
                { x = 2683.50, y = -1933.80, z = 13.53, rot = 90.0 },
                { x = 2683.50, y = -1930.70, z = 13.53, rot = 90.0 },
                { x = 2690.00, y = -1933.80, z = 13.53, rot = 90.0 },
                { x = 2690.00, y = -1930.70, z = 13.53, rot = 90.0 },
            },
        },
        {
            name = "Badlands Touge: Palomino & Montgomery",
            description = "Circuito rodoviário pelo interior de Red County contornando Palomino Creek e as retas de Montgomery.",
            mode = "circuit",
            laps = 2,
            timeLimitSec = 280,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 14000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 2209.75, y = 41.62, z = 26.40, radius = 9.0 },
                { x = 2247.75, y = 41.62, z = 26.40, radius = 9.0 },
                { x = 2293.50, y = 22.75, z = 26.40, radius = 9.0 },
                { x = 2309.00, y = -28.37, z = 26.40, radius = 9.0 },
                { x = 2457.75, y = -27.50, z = 26.40, radius = 9.0 },
                { x = 2463.63, y = 41.62, z = 26.40, radius = 9.0 },
                { x = 2533.62, y = 41.62, z = 26.40, radius = 9.0 },
                { x = 2527.63, y = 110.75, z = 26.40, radius = 9.0 },
                { x = 2466.75, y = 108.62, z = 26.40, radius = 9.0 },
                { x = 2463.62, y = 41.62, z = 26.40, radius = 9.0 },
                { x = 2393.75, y = 41.63, z = 26.40, radius = 9.0 },
                { x = 2343.63, y = 91.62, z = 26.40, radius = 9.0 },
                { x = 2343.75, y = 282.87, z = 26.40, radius = 9.0 },
                { x = 2467.37, y = 303.25, z = 31.53, radius = 9.0 },
                { x = 2366.50, y = 314.87, z = 32.77, radius = 9.0 },
                { x = 2127.25, y = 310.25, z = 33.90, radius = 9.0 },
                { x = 1956.75, y = 290.88, z = 33.15, radius = 9.0 },
                { x = 1780.38, y = 256.63, z = 19.28, radius = 9.0 },
                { x = 1579.75, y = 294.38, z = 20.15, radius = 9.0 },
                { x = 1588.87, y = 222.25, z = 29.52, radius = 9.0 },
                { x = 1637.50, y = 247.62, z = 30.15, radius = 9.0 },
                { x = 1662.75, y = 329.25, z = 30.27, radius = 9.0 },
                { x = 1628.87, y = 376.50, z = 29.52, radius = 9.0 },
                { x = 1597.63, y = 328.00, z = 21.15, radius = 9.0 },
                { x = 1698.12, y = 287.75, z = 19.03, radius = 9.0 },
                { x = 1898.62, y = 298.37, z = 30.02, radius = 9.0 },
                { x = 1972.50, y = 39.87, z = 32.40, radius = 9.0 },
                { x = 2117.75, y = 41.62, z = 26.40, radius = 9.0 },
                { x = 2151.75, y = 41.62, z = 26.40, radius = 10.0 },
            },
            startGrid = {
                { x = 2185.25, y = 43.17, z = 26.40, rot = 270.0 },
                { x = 2185.25, y = 40.08, z = 26.40, rot = 270.0 },
                { x = 2178.75, y = 43.17, z = 26.40, rot = 270.0 },
                { x = 2178.75, y = 40.08, z = 26.40, rot = 270.0 },
                { x = 2172.25, y = 43.17, z = 26.40, rot = 270.0 },
                { x = 2172.25, y = 40.08, z = 26.40, rot = 270.0 },
                { x = 2165.75, y = 43.17, z = 26.40, rot = 270.0 },
                { x = 2165.75, y = 40.08, z = 26.40, rot = 270.0 },
            },
        },
        {
            name = "San Fierro Hills: Queens & Chinatown",
            description = "Circuito clássico pelas ladeiras dos bondes de San Fierro, Queens, King's e Chinatown.",
            mode = "circuit",
            laps = 2,
            timeLimitSec = 260,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 15000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = -2100.12, y = 731.12, z = 69.40, radius = 9.0 },
                { x = -2138.12, y = 731.12, z = 69.40, radius = 9.0 },
                { x = -2261.12, y = 731.25, z = 49.40, radius = 9.0 },
                { x = -2261.00, y = 808.25, z = 49.40, radius = 9.0 },
                { x = -2526.62, y = 808.25, z = 49.90, radius = 9.0 },
                { x = -2526.62, y = 565.75, z = 14.53, radius = 9.0 },
                { x = -2529.00, y = 486.63, z = 14.53, radius = 9.0 },
                { x = -2606.62, y = 468.25, z = 14.53, radius = 9.0 },
                { x = -2606.62, y = 348.38, z = 4.28, radius = 9.0 },
                { x = -2539.13, y = 312.62, z = 19.40, radius = 9.0 },
                { x = -2580.75, y = 228.25, z = 9.53, radius = 9.0 },
                { x = -2561.75, y = 175.38, z = 4.78, radius = 9.0 },
                { x = -2604.00, y = 157.62, z = 4.28, radius = 9.0 },
                { x = -2604.00, y = 39.50, z = 4.28, radius = 9.0 },
                { x = -2421.13, y = 39.62, z = 35.15, radius = 9.0 },
                { x = -2421.12, y = -70.12, z = 35.15, radius = 9.0 },
                { x = -2361.75, y = -70.25, z = 35.15, radius = 9.0 },
                { x = -2167.13, y = -70.12, z = 35.15, radius = 9.0 },
                { x = -2155.50, y = 112.37, z = 35.15, radius = 9.0 },
                { x = -2006.50, y = 108.37, z = 27.65, radius = 9.0 },
                { x = -2003.63, y = 298.37, z = 34.65, radius = 9.0 },
                { x = -2003.13, y = 565.88, z = 35.15, radius = 9.0 },
                { x = -2008.13, y = 731.12, z = 45.53, radius = 9.0 },
                { x = -2042.13, y = 731.12, z = 54.66, radius = 10.0 },
            },
            startGrid = {
                { x = -2075.62, y = 729.58, z = 68.53, rot = 90.0 },
                { x = -2075.62, y = 732.67, z = 68.53, rot = 90.0 },
                { x = -2069.12, y = 729.58, z = 65.88, rot = 90.0 },
                { x = -2069.12, y = 732.67, z = 65.88, rot = 90.0 },
                { x = -2062.62, y = 729.58, z = 63.18, rot = 90.0 },
                { x = -2062.62, y = 732.67, z = 63.18, rot = 90.0 },
                { x = -2056.12, y = 729.58, z = 60.48, rot = 90.0 },
                { x = -2056.12, y = 732.67, z = 60.48, rot = 90.0 },
            },
        },
        {
            name = "San Fierro Fastlane: Doherty -> Gant Bridge",
            description = "Sprint veloz saindo do distrito industrial de Doherty pelo corredor leste de San Fierro até Battery Point.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 180,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 15000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = -1799.12, y = -234.13, z = 18.25, radius = 9.0 },
                { x = -1799.12, y = -196.13, z = 14.64, radius = 9.0 },
                { x = -1799.25, y = -26.62, z = 15.03, radius = 9.0 },
                { x = -1809.75, y = 163.12, z = 15.03, radius = 9.0 },
                { x = -1806.87, y = 235.88, z = 15.03, radius = 9.0 },
                { x = -1765.88, y = 288.37, z = 8.28, radius = 9.0 },
                { x = -1596.25, y = 456.63, z = 7.15, radius = 9.0 },
                { x = -1559.88, y = 516.37, z = 7.15, radius = 9.0 },
                { x = -1559.12, y = 725.75, z = 7.15, radius = 9.0 },
                { x = -1536.12, y = 782.63, z = 7.15, radius = 9.0 },
                { x = -1529.25, y = 854.25, z = 7.15, radius = 9.0 },
                { x = -1558.88, y = 886.88, z = 7.15, radius = 9.0 },
                { x = -1601.12, y = 1016.00, z = 7.15, radius = 9.0 },
                { x = -1613.88, y = 1194.13, z = 7.15, radius = 9.0 },
                { x = -1810.00, y = 1360.37, z = 7.15, radius = 9.0 },
                { x = -1926.50, y = 1289.75, z = 7.15, radius = 9.0 },
                { x = -2077.75, y = 1271.12, z = 11.65, radius = 9.0 },
                { x = -2249.88, y = 1267.87, z = 41.40, radius = 9.0 },
                { x = -2261.00, y = 1176.25, z = 55.65, radius = 9.0 },
                { x = -2434.75, y = 1186.50, z = 35.15, radius = 9.0 },
                { x = -2455.38, y = 1275.88, z = 25.59, radius = 9.0 },
                { x = -2455.47, y = 1311.87, z = 15.85, radius = 10.0 },
            },
            startGrid = {
                { x = -1800.60, y = -260.61, z = 19.71, rot = 359.3 },
                { x = -1797.50, y = -260.65, z = 19.71, rot = 359.3 },
                { x = -1800.67, y = -267.12, z = 20.43, rot = 0.0 },
                { x = -1797.58, y = -267.12, z = 20.43, rot = 0.0 },
                { x = -1800.67, y = -273.62, z = 21.57, rot = 0.0 },
                { x = -1797.58, y = -273.62, z = 21.57, rot = 0.0 },
                { x = -1800.67, y = -280.12, z = 22.72, rot = 0.0 },
                { x = -1797.58, y = -280.12, z = 22.72, rot = 0.0 },
            },
        },
        {
            name = "Rota 69: Bone County -> Las Payasadas",
            description = "Travessia desértica de alta velocidade saindo de Fort Carson pelos cânions de Bone County até Las Payasadas.",
            mode = "sprint",
            laps = 1,
            timeLimitSec = 260,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 18000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = -85.93, y = 1449.87, z = 10.22, radius = 9.0 },
                { x = -95.93, y = 1486.52, z = 11.48, radius = 9.0 },
                { x = -112.25, y = 1803.38, z = 20.52, radius = 9.0 },
                { x = -172.25, y = 2010.00, z = 15.15, radius = 9.0 },
                { x = -148.50, y = 2058.00, z = 17.28, radius = 9.0 },
                { x = -12.87, y = 2066.75, z = 17.53, radius = 9.0 },
                { x = -15.25, y = 2010.00, z = 17.27, radius = 9.0 },
                { x = -64.63, y = 1954.50, z = 17.27, radius = 9.0 },
                { x = -27.88, y = 1651.63, z = 17.27, radius = 9.0 },
                { x = 254.25, y = 1646.38, z = 17.27, radius = 9.0 },
                { x = 314.75, y = 1677.87, z = 17.27, radius = 9.0 },
                { x = 319.37, y = 1748.00, z = 17.27, radius = 9.0 },
                { x = 369.75, y = 1795.12, z = 17.27, radius = 9.0 },
                { x = 370.50, y = 1854.63, z = 17.27, radius = 9.0 },
                { x = 424.12, y = 1899.00, z = 17.27, radius = 9.0 },
                { x = 422.50, y = 2082.50, z = 17.27, radius = 9.0 },
                { x = 369.62, y = 2133.00, z = 17.27, radius = 9.0 },
                { x = 42.00, y = 2132.50, z = 17.27, radius = 9.0 },
                { x = -12.88, y = 2066.75, z = 17.53, radius = 9.0 },
                { x = -171.00, y = 2029.50, z = 15.15, radius = 9.0 },
                { x = -112.25, y = 1803.37, z = 20.53, radius = 9.0 },
                { x = -112.62, y = 1586.62, z = 18.27, radius = 9.0 },
                { x = -73.00, y = 1260.38, z = 12.15, radius = 9.0 },
                { x = 185.63, y = 1142.75, z = 14.78, radius = 9.0 },
                { x = 302.62, y = 1266.75, z = 14.40, radius = 9.0 },
                { x = 393.00, y = 1565.88, z = 17.40, radius = 9.0 },
                { x = 535.87, y = 1683.13, z = 11.40, radius = 9.0 },
                { x = 603.12, y = 1875.25, z = 18.77, radius = 9.0 },
                { x = 591.12, y = 2182.88, z = 38.15, radius = 9.0 },
                { x = 478.75, y = 2373.62, z = 29.28, radius = 9.0 },
                { x = 463.00, y = 2547.75, z = 17.90, radius = 9.0 },
                { x = 173.11, y = 2560.62, z = 16.40, radius = 9.0 },
                { x = 137.12, y = 2560.20, z = 16.40, radius = 10.0 },
            },
            startGrid = {
                { x = -80.84, y = 1423.81, z = 9.93, rot = 14.4 },
                { x = -77.84, y = 1424.58, z = 9.93, rot = 14.4 },
                { x = -79.23, y = 1417.52, z = 9.86, rot = 14.4 },
                { x = -76.22, y = 1418.29, z = 9.86, rot = 14.4 },
                { x = -77.61, y = 1411.22, z = 9.79, rot = 14.4 },
                { x = -74.61, y = 1411.99, z = 9.79, rot = 14.4 },
                { x = -75.99, y = 1404.93, z = 9.72, rot = 14.4 },
                { x = -72.99, y = 1405.70, z = 9.72, rot = 14.4 },
            },
        },
        {
            name = "Las Venturas Ringroad & The Strip",
            description = "Circuito noturno pela mão direita da avenida dos cassinos (The Strip), Roca Escalante e Old Venturas Strip.",
            mode = "circuit",
            laps = 2,
            timeLimitSec = 300,
            minPlayers = 1,
            maxPlayers = 8,
            entryFee = 20000,
            entryCurrency = "clean",
            payoutCurrency = "dirty",
            checkpoints = {
                { x = 2478.88, y = 1073.12, z = 10.78, radius = 9.0 },
                { x = 2440.88, y = 1073.12, z = 10.78, radius = 9.0 },
                { x = 2384.38, y = 1001.63, z = 10.90, radius = 9.0 },
                { x = 2341.13, y = 973.88, z = 10.78, radius = 9.0 },
                { x = 2066.38, y = 973.12, z = 10.53, radius = 9.0 },
                { x = 2066.62, y = 1110.75, z = 10.78, radius = 9.0 },
                { x = 2066.25, y = 1217.63, z = 10.78, radius = 9.0 },
                { x = 2066.62, y = 1311.50, z = 10.78, radius = 9.0 },
                { x = 2066.25, y = 1387.13, z = 10.78, radius = 9.0 },
                { x = 2066.38, y = 1703.00, z = 10.78, radius = 9.0 },
                { x = 2146.37, y = 1863.12, z = 10.78, radius = 9.0 },
                { x = 2146.50, y = 2143.12, z = 10.78, radius = 9.0 },
                { x = 2350.25, y = 2143.25, z = 10.78, radius = 9.0 },
                { x = 2350.13, y = 2233.12, z = 10.78, radius = 9.0 },
                { x = 2527.25, y = 2233.12, z = 10.78, radius = 9.0 },
                { x = 2527.25, y = 2113.13, z = 10.78, radius = 9.0 },
                { x = 2637.25, y = 2113.00, z = 10.78, radius = 9.0 },
                { x = 2708.38, y = 1975.12, z = 6.78, radius = 9.0 },
                { x = 2708.87, y = 1722.25, z = 6.90, radius = 9.0 },
                { x = 2708.38, y = 1614.50, z = 6.78, radius = 9.0 },
                { x = 2637.25, y = 1473.12, z = 10.78, radius = 9.0 },
                { x = 2607.25, y = 1501.00, z = 10.78, radius = 9.0 },
                { x = 2601.00, y = 1612.25, z = 10.78, radius = 9.0 },
                { x = 2507.25, y = 1613.00, z = 10.78, radius = 9.0 },
                { x = 2483.00, y = 1561.38, z = 10.78, radius = 9.0 },
                { x = 2566.63, y = 1493.50, z = 10.78, radius = 9.0 },
                { x = 2527.25, y = 1373.12, z = 10.78, radius = 9.0 },
                { x = 2527.25, y = 1193.12, z = 10.78, radius = 9.0 },
                { x = 2574.62, y = 1169.25, z = 10.78, radius = 9.0 },
                { x = 2570.87, y = 1073.12, z = 10.78, radius = 9.0 },
                { x = 2536.87, y = 1073.12, z = 10.78, radius = 10.0 },
            },
            startGrid = {
                { x = 2503.38, y = 1071.58, z = 10.78, rot = 90.0 },
                { x = 2503.38, y = 1074.67, z = 10.78, rot = 90.0 },
                { x = 2509.88, y = 1071.58, z = 10.78, rot = 90.0 },
                { x = 2509.88, y = 1074.67, z = 10.78, rot = 90.0 },
                { x = 2516.38, y = 1071.58, z = 10.78, rot = 90.0 },
                { x = 2516.38, y = 1074.67, z = 10.78, rot = 90.0 },
                { x = 2522.88, y = 1071.58, z = 10.78, rot = 90.0 },
                { x = 2522.88, y = 1074.67, z = 10.78, rot = 90.0 },
            },
        },
    },
}

-- Aliases internos para compatibilidade limpa com os módulos compartilhados
Config.ResourceName = Config.General.resourceName
Config.ChatTag = Config.General.chatTag
Config.BuilderAuth = Config.Builder
MtaRaceConfig = Config
