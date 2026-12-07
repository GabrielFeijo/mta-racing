# Design System — "Garage Night"

Visual language derived from the OBD Chip 372 item: matte graphite plastic, aged paper label, sticker red, and brass connector pins.

## Core Principles
1. **Single accent.** `signal` (`#D9482F`) marks primary actions, live state, and alerts only.
2. **Brass for value.** `brass` (`#C8A455`) is reserved for race positions, records, and money.
3. **No visual noise.** No gradients, glow, neon, `clip-path`, carbon textures, or hazard stripes. Depth comes strictly from `1px` borders and surface stepping (`bg0` → `bg3`).
4. **Monospace numbers.** Timers, money, speeds, and counts use `JetBrains Mono` with `tabular-nums`.
5. **Sentence case.** No shouted uppercase tracking and no decorative numbering prefixes.
6. **Calm density.** `4px` spacing scale, `2px` radius on controls, `4px` radius on cards.

## Tokens
Single source of truth: [`design/tokens.json`](design/tokens.json). After any edit, run from the resource root:

```bash
node design/build-tokens.mjs
```

Generates `frontend/src/styles/tokens.css`, `client/theme.lua`, and copies fonts to `frontend/public/fonts`. **Do not edit generated files manually.**

| Token | Hex | Usage |
|---|---|---|
| `bg0` / `bg1` / `bg2` / `bg3` | `#0F1012` `#16171A` `#1E2024` `#26282D` | Canvas, card, control, hover |
| `line` / `line-strong` | `#2C2E33` `#3D4046` | 1px borders |
| `ink` / `ink-dim` / `ink-faint` | `#ECE8DC` `#A29F94` `#6B695F` | Primary, secondary, muted text |
| `signal` / `signal-deep` | `#D9482F` `#8E2F20` | Primary accent / alerts |
| `brass` | `#C8A455` | Value / standings / records |
| `ok` / `warn` | `#7FA37A` `#D49B3F` | Semantic status |

## Typography
| Role | Font | Scope |
|---|---|---|
| UI | Inter Tight | Dashboard UI and HUD captions |
| Numeric | JetBrains Mono | Timers, money, tables |
| Display | Barlow Condensed (500/600) | Brand mark and large HUD counters |

Font files live in `assets/fonts/` (OFL licenses included). CEF loads them relatively from `frontend/dist/fonts/`; MTA loads the `.ttf` files via `dxCreateFont` in `client/fonts.lua`.

## Components & HUD
- **Dashboard primitives**: `frontend/src/components/ui/index.ts` (`Button`, `Card`, `Stat`, `Tag`, `Table`, `Tabs`, `Toast`, `EmptyState`, `Meter`, `Select`).
- **HUD (`client/race-hud.lua` + `client/ui-kit.lua`)**: countdown at top-center, active race telemetry at bottom-center; bottom-right stays clear for `mta_speedometer`.
- **Markers (`assets/markers/*.svg`)**: worn matte-white asphalt markings (`#F1EFE8`); vendor seal styled after the chip paper label.

## Build & Deploy
```bash
cd frontend && npm run build   # outputs dist/ (app.js, app.css, chip-372.svg, fonts/)
```
Then run `refresh` and `restart mta_racing` in the MTA server console.
