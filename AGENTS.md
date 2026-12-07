# AGENTS.md — Agentic Guide for `mta_racing`

Operational rules and design system constraints for coding agents working in this MTA:SA resource.

## 3-Layer Architecture

| Layer | Paths | Runtime | Responsibility |
| :--- | :--- | :--- | :--- |
| **Server & Rules** | `server/`, `shared/`, `config.lua` | Lua (MTA Server/Shared) | MySQL persistence (`mysql`), offline payout queue, lobbies, side bets, anti-tunneling checkpoint validation, police radar, NPC vendor |
| **HUD & 3D World** | `client/`, `assets/` | Lua DX + HLSL + SVG | Race/countdown HUD, surface raycast sampler, road-painted asphalt markers, 3D Track Builder, and CEF bridge |
| **CEF Dashboard** | `frontend/` | React 18 + Vite + Tailwind (offline Chromium) | Management panel loaded at `http://mta/local/frontend/dist/index.html` |

---

## Naming Convention (`kebab-case`)

All source files across `frontend/src/`, `server/`, `client/`, `shared/`, `assets/markers/`, and `assets/shaders/` follow strict `kebab-case` (`nome-do-arquivo.ext`).

---

## "Garage Night" Design System (Mandatory)

Visual specification lives in [`DESIGN.md`](DESIGN.md) and the single source of truth for tokens is [`design/tokens.json`](design/tokens.json).

### Token Pipeline

1. Edit **only** `design/tokens.json` when changing colors, radii, fonts, or HUD baseline metrics.
2. Run from the resource root:
   ```bash
   node design/build-tokens.mjs
   ```
3. This script generates/syncs:
   - `frontend/src/styles/tokens.css` (RGB space-separated triplets for Tailwind alpha support)
   - `client/theme.lua` (`MtaRaceTheme.color` and `MtaRaceTheme.rgba`)
   - `frontend/public/fonts/*.ttf` (copied from `assets/fonts/*.ttf`)
4. **Never hand-edit `frontend/src/styles/tokens.css` or `client/theme.lua`.**

### Strict Visual Rules

- **Allowed color tokens**: only `bg0`–`bg3`, `line`, `line-strong`, `ink`, `ink-dim`, `ink-faint`, `signal` (`#D9482F`), `signal-deep`, `brass` (`#C8A455`), `ok` (`#7FA37A`), and `warn` (`#D49B3F`).
- **Single accent rule**: `signal` is reserved strictly for primary actions, live state, and alerts. `brass` is reserved for positions, records, and money values.
- **Forbidden**: gradients, neon/glow shadows, `clip-path`/chamfered corners, carbon-fiber or hazard-stripe CSS textures, shouted uppercase with wide tracking, decorative numeric prefixes (`01–05`), and generic Tailwind palette classes (`slate-*`, `amber-*`, `cyan-*`, `emerald-*`, `purple-*`, `red-[0-9]`).
- **Typography**: `Inter Tight` for UI copy, `JetBrains Mono` with `tabular-nums` for timers/money/tables, and `Barlow Condensed` only for brand display title and large HUD counters.

---

## Layer-Specific Conventions

### Frontend (`frontend/src/`)
- Compose UI strictly with primitives from [`frontend/src/components/ui/index.ts`](frontend/src/components/ui/index.ts) (`Button`, `Card`, `Stat`, `Tag`, `Table`, `Tabs`, `Toast`, `EmptyState`, `Meter`, `Select`).
- Keep currency and status metadata centralized in [`frontend/src/lib/formatters.ts`](frontend/src/lib/formatters.ts).
- Keep the CEF bridge (`frontend/src/lib/mta-bridge.ts`) separated from offline preview mock data (`frontend/src/lib/dev-mock-snapshot.ts`).
- Chip 372 icon single source: `frontend/src/assets/chip-372.svg` (rendered via `frontend/src/components/chip-372-icon.tsx`).
- **Offline CEF fonts**: `@font-face` uses relative `./fonts/*.ttf` paths in [`frontend/index.html`](frontend/index.html) so fonts resolve cleanly at `http://mta/local/frontend/dist/index.html`. Never use root-relative `/fonts/` in CSS.
- **Standalone preview**: `npm run dev` and `npm run preview` automatically load `DEV_MOCK_SNAPSHOT` from `frontend/src/lib/dev-mock-snapshot.ts` when outside MTA.
- **Target viewport**: in-game panel caps at `1280×760` (`Config.UI`). Ensure zero horizontal overflow at `1280×760` and `1920×1080`.
- Always rebuild `frontend/dist/` with `cd frontend && npm run build` (keep `assets/app.js` and `assets/app.css` names intact). If Vite emits any new file into `dist/`, register it in [`meta.xml`](meta.xml).

### Client HUD & 3D Markers (`client/`)
- **Required load order in `meta.xml`**: `client/theme.lua` -> `client/ui-kit.lua` -> `client/fonts.lua` -> `client/surface-sampler.lua` -> `client/custom-markers.lua` -> remaining client scripts.
- **Reserved screen zone**: bottom-right (`~270px` from right edge) belongs to the external `mta_speedometer` resource. Active race HUD stays **bottom-center** (`bottomOffset = 56`); countdown stays **top-center** (`topOffsetRatio = 0.14`).
- **DX HUD (`client/race-hud.lua`)**: use `MtaRaceUi` (`client/ui-kit.lua`), `MtaRaceTheme`, and `MtaRaceFonts` (`monoMd`/`monoSm` for timers and meters). Animate with `easeOutCubic`/`fadeAlpha` and subtle `1px` text shadow; never use flashing `math.sin()` loops.
- **3D markers (`assets/markers/*.svg` + `client/custom-markers.lua` + `client/surface-sampler.lua`)**: realistic worn matte-white asphalt road paint (`#F1EFE8`) with low roadside delineators, zero neon halos or floating overhead arches by default. Preserve exact `viewBox` and pixel dimensions expected by `svgCreate` in `SVG_SOURCES`.

### Resource Manifest (`meta.xml`)
- Keep documentation and non-runtime assets (`README.md`, `AGENTS.md`, `DESIGN.md`, `docs/images/*`, `design/*`) **excluded** from `meta.xml` so MTA clients do not download them.
- Keep `frontend/dist/` tracked in Git (do not add it to `.gitignore`) so the resource works directly from a clean clone without requiring a build step on the game server.

---

## Verification Checklist

Before completing any change:

1. If `design/tokens.json` or `assets/fonts/` changed, run `node design/build-tokens.mjs`.
2. Run `cd frontend && npm run build` (`tsc && vite build` must exit `0`).
3. Verify zero legacy color/class regressions:
   ```bash
   grep -rnE "\b(amberRace|cyanTelemetry|obsidian|cockpit|cut-corner|slate-|emerald-|amber-|cyan-|purple-|red-[0-9]|FF6B00|00E5FF|255, ?107|229, ?255|FF4123)" frontend/src client shared config.lua server assets
   ```
4. Verify every `<script>` and `<file>` in `meta.xml` exists on disk and any newly emitted file in `frontend/dist/` is declared in `meta.xml`.
5. For frontend UI changes, visually verify via `npm run preview` + Playwright at `1280×760` (all fonts loaded, zero horizontal overflow).
