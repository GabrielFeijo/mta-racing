# 🏁 MTA Underground Racing

> Sistema de corridas ilegais clandestinas para **MTA:SA Roleplay**, com painel CEF em React + Vite, HUD DX minimalista, marcações pintadas no asfalto, apostas paralelas, alerta policial por radar e construtor 3D de circuitos.

[![MTA:SA](https://img.shields.io/badge/MTA%3ASA-%3E%3D1.5.9-1E2024?style=flat)](https://multitheftauto.com/)
[![Lua](https://img.shields.io/badge/Lua-Client_%26_Server-2C2D72?logo=lua&logoColor=white)](https://www.lua.org/)
[![React](https://img.shields.io/badge/React-18.2-61DAFB?logo=react&logoColor=black)](https://react.dev/)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.3-3178C6?logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![Vite](https://img.shields.io/badge/Vite-5.0-646CFF?logo=vite&logoColor=white)](https://vitejs.dev/)
[![Tailwind CSS](https://img.shields.io/badge/Tailwind_CSS-3.4-38B2AC?logo=tailwind-css&logoColor=white)](https://tailwindcss.com/)

---

## 📸 Preview e Demonstração em Vídeo

Assista à demonstração completa do sistema em ação no MTA:SA:

[![Demonstração MTA Underground Racing](https://img.youtube.com/vi/XUw2qCNByOo/maxresdefault.jpg)](https://youtu.be/XUw2qCNByOo)

> **[Clique aqui para assistir à demonstração completa no YouTube](https://youtu.be/XUw2qCNByOo)**

### Visão geral e telemetria ao vivo
![Visão geral do painel de corridas](docs/images/overview.png)

### Salas, mapa do traçado e apostas paralelas
![Salas abertas e apostas](docs/images/lobbies.png)

### Rankings, recordes e histórico de baterias
| Rankings e recordes por circuito | Detalhes completos da bateria |
| :---: | :---: |
| ![Rankings](docs/images/leaderboards.png) | ![Modal de detalhes](docs/images/modal.png) |

### Track Studio (construtor de circuitos)
![Track Studio](docs/images/studio.png)

---

## 🎯 Destaques

- **Inscrição clandestina por item**: exige o **Chip de Racha Clandestino** (`ID 372` no `spc_items`, configurável em `config.lua`), adquirido no contato NPC nas docas de Los Santos e consumido somente na largada.
- **Economia mista, apostas e resgate seguro**: inscrições, premiações de pódio e apostas paralelas configuráveis entre dinheiro limpo e blocos de dinheiro sujo (`ID 230`), com cálculo automático de taxas, fila de pagamento offline (`mta_race_pending_payouts`) e resgate automático ou via `/resgatarcorrida`.
- **Design System "Garage Night" compartilhado**: tokens únicos em [`design/tokens.json`](design/tokens.json) compilados simultaneamente para o painel React (CSS) e o HUD DX (`client/theme.lua`), com fontes embarcadas (`Inter Tight`, `JetBrains Mono`, `Barlow Condensed`). Veja [`DESIGN.md`](DESIGN.md).
- **HUD e marcadores no asfalto**: contagem regressiva no topo-central, telemetria compacta no inferior-central (respeitando a área do `mta_speedometer`), faixas SVG pintadas no asfalto sem halos neon (`assets/markers/`) e detecção anti-tunneling no cliente + servidor.
- **Radar policial (190)**: disparo automático de pulsos periódicos no GPS das forças policiais após a largada.
- **Track Studio 3D + 10 pistas oficiais**: criação visual de circuitos e arrancadas diretamente no mapa, além de 10 traçados iniciais sincronizados no MySQL (`shared/starter-circuits.lua`).

---

## ⌨️ Comandos e Atalhos

| Comando / Tecla | Contexto | Ação |
| :--- | :--- | :--- |
| `/corridas` ou `F7` | Geral | Abre ou fecha o painel CEF de corridas |
| `/resgatarcorrida` | Geral | Resgata prêmios ou estornos retidos (offline / mochila cheia) |
| `/criarpista` | Staff / autorizado | Inicia o construtor 3D de pistas no mapa |
| `E` | Contato clandestino | Compra o Chip de Racha (`#372`) |
| `K` / `L` / `U` | Track Builder 3D | Marca checkpoint (`K`), vaga de grid (`L`) ou desfaz ponto (`U`) |
| `M` / `P` / `Backspace` | Track Builder 3D | Alterna Sprint/Circuito (`M`), conclui para o painel (`P`) ou cancela (`Backspace`) |

---

## 📦 Estrutura do Projeto

```text
mta_racing/
├── assets/
│   ├── fonts/                 # Inter Tight, JetBrains Mono, Barlow Condensed (OFL)
│   ├── markers/               # SVGs de pista pintados no asfalto + selo do contato (kebab-case)
│   └── shaders/               # Shaders leves de decalque no asfalto e balizadores
├── client/
│   ├── theme.lua              # Tokens RGB gerados automaticamente (não editar à mão)
│   ├── ui-kit.lua             # Primitivos DX (escala, painel, label, medidor, easing)
│   ├── fonts.lua              # Carregamento de fontes locais com fallback seguro
│   ├── surface-sampler.lua    # Cache espacial de raycast e normal de superfície 3D
│   ├── custom-markers.lua     # Renderização 3D das faixas no asfalto e tags
│   ├── race-hud.lua           # HUD de contagem regressiva e corrida ativa
│   ├── race-world.lua         # Loop de corrida, blips e detecção anti-tunneling
│   ├── circuit-builder.lua    # Modo de captura 3D de checkpoints e grid
│   ├── npc-vendor.lua         # Prompt e interação com o contato clandestino
│   └── ui-bridge.lua          # Browser CEF e ponte bidirecional JS <-> Lua
├── server/
│   ├── database.lua           # Persistência MySQL (circuitos, runs, resultados, apostas, resgates)
│   ├── integrations.lua       # Ponte com resources externos do servidor
│   ├── payout-queue.lua       # Fila de créditos/estornos para jogadores offline ou mochila cheia
│   ├── police-alert.lua       # Alertas 190 e pulsos periódicos no GPS (diff incremental)
│   ├── circuits.lua           # Catálogo e sincronização dos circuitos iniciais
│   ├── betting.lua            # Registro, liquidação e estorno de apostas
│   ├── race-validation.lua    # Elegibilidade, ranking ao vivo e validação anti-tunneling
│   ├── race-grid.lua          # Posicionamento no grid, amostragem e tolerância de abandono
│   ├── race-manager.lua       # Máquina de estados das baterias
│   ├── snapshot-service.lua   # Cache de histórico e broadcast otimizado ao painel
│   ├── npc-vendor.lua         # Ped vendedor e venda atômica do Chip #372
│   └── main.lua               # Inicialização, binds, comandos e ações vindas do CEF
├── shared/
│   ├── starter-circuits.lua   # Catálogo oficial das 10 pistas iniciais
│   └── utils.lua              # Cálculo de trajeto, desgaste do veículo, cinto e exports
├── design/
│   ├── tokens.json            # Fonte única de cores, fontes e métricas do HUD
│   └── build-tokens.mjs       # Gerador de CSS + Lua + sincronização de fontes
├── frontend/                  # Aplicação React + Vite + Tailwind CSS (bundle em dist/)
├── docs/images/               # Capturas usadas neste README (fora do meta.xml)
├── config.lua                 # Configurações centrais do resource
├── meta.xml                   # Manifesto, scripts, assets e permissões ACL
├── DESIGN.md                  # Especificação visual do design system
└── AGENTS.md                  # Guia rápido para agentes de código neste repositório
```

---

## 🔌 Exports e Instalação

### Exports disponíveis ([`meta.xml`](meta.xml))

- `getVehicleRealStats(vehicle)` (`shared`)
- `isPlayerInIllegalRace(player)` (`shared`)
- `getPublicRaceSnapshot()` (`server`)

### Ativação no servidor MTA

1. Conceda permissão ACL para os direitos declarados em [`meta.xml`](meta.xml) (`dbQuery`, `dbExec`, `dbPoll`, `createBrowser`, `loadBrowserURL`, `executeBrowserJavascript`).
2. No console do servidor:

```text
refresh
start mta_racing
```

---

## 🛠️ Desenvolvimento e Build

Os arquivos servidos pelo CEF em `frontend/dist/` já vêm compilados no resource. Para editar tokens visuais ou a interface:

```bash
# 1. Regenera tokens CSS, client/theme.lua e copia fontes para frontend/public/fonts
node design/build-tokens.mjs

# 2. Preview local fora do MTA (usa dados mockados de dev-mock-snapshot.ts)
cd frontend
npm install
npm run dev

# 3. Gera o bundle de produção em frontend/dist/
npm run build
```

Depois do build, execute `refresh` e `restart mta_racing` no console do servidor MTA.

---

Desenvolvido por **Gabriel Feijó**.
