import { useState } from 'react';
import type { TopRacerRow } from '@/types/racing';
import { EmptyState } from '@/components/ui';

interface TopRacersChartProps {
  topRacers: TopRacerRow[];
}

const C_BRASS = 'rgb(var(--c-brass))';
const C_DIM = 'rgb(var(--c-ink-dim))';
const C_FAINT = 'rgb(var(--c-ink-faint))';
const C_LINE = 'rgb(var(--c-line))';
const C_INK = 'rgb(var(--c-ink))';

function computeYAxisTicks(maxVal: number): { topTick: number; ticks: number[] } {
  const safeMax = Math.max(1, Math.ceil(maxVal));
  const step = Math.max(1, Math.ceil(safeMax / 4));
  const topTick = step * 4;
  const ticks = [0, step, step * 2, step * 3, topTick];
  return { topTick, ticks };
}

export function TopRacersChart({ topRacers }: TopRacersChartProps) {
  const [hoveredIdx, setHoveredIdx] = useState<number | null>(null);

  const data = topRacers.slice(0, 6).map((r) => ({
    charId: r.char_id,
    name: r.player_name.length > 11 ? `${r.player_name.slice(0, 10)}…` : r.player_name,
    fullName: r.player_name,
    wins: Math.max(0, Number(r.wins) || 0),
    podiums: Math.max(0, Number(r.podiums) || 0),
  }));

  if (data.length === 0) {
    return (
      <div className="flex h-60 w-full items-center justify-center">
        <EmptyState title="Sem dados suficientes para o gráfico" />
      </div>
    );
  }

  const maxDataVal = data.reduce((acc, item) => Math.max(acc, item.wins, item.podiums), 1);
  const { topTick, ticks } = computeYAxisTicks(maxDataVal);

  const width = 440;
  const height = 224;
  const padLeft = 30;
  const padRight = 12;
  const padTop = 14;
  const padBottom = 30;
  const plotW = width - padLeft - padRight;
  const plotH = height - padTop - padBottom;
  const groupW = plotW / data.length;
  const barW = Math.min(18, Math.max(8, groupW * 0.26));
  const barGap = 4;

  const yFor = (value: number) => padTop + plotH - (value / topTick) * plotH;
  const hovered = hoveredIdx !== null ? data[hoveredIdx] : null;

  return (
    <div>
      <div className="relative h-60 w-full">
        <svg viewBox={`0 0 ${width} ${height}`} className="h-full w-full select-none" role="img" aria-label="Vitórias e pódios dos top 6 pilotos">
          {ticks.map((tick) => {
            const y = yFor(tick);
            return (
              <g key={tick}>
                <line x1={padLeft} y1={y} x2={width - padRight} y2={y} stroke={C_LINE} strokeWidth="1" />
                <text
                  x={padLeft - 6}
                  y={y + 3}
                  textAnchor="end"
                  fill={C_FAINT}
                  fontSize="10"
                  fontFamily="var(--font-mono)"
                >
                  {tick}
                </text>
              </g>
            );
          })}

          {data.map((item, idx) => {
            const groupCenterX = padLeft + groupW * (idx + 0.5);
            const winX = groupCenterX - barW - barGap / 2;
            const podX = groupCenterX + barGap / 2;
            const winY = yFor(item.wins);
            const podY = yFor(item.podiums);
            const baseY = padTop + plotH;
            const isHovered = hoveredIdx === idx;

            return (
              <g
                key={item.charId}
                onMouseEnter={() => setHoveredIdx(idx)}
                onMouseLeave={() => setHoveredIdx((curr) => (curr === idx ? null : curr))}
                className="cursor-default"
              >
                <rect
                  x={padLeft + groupW * idx + 2}
                  y={padTop}
                  width={Math.max(4, groupW - 4)}
                  height={plotH}
                  fill={isHovered ? 'rgba(255,255,255,0.03)' : 'transparent'}
                  rx="2"
                />
                <rect
                  x={winX}
                  y={winY}
                  width={barW}
                  height={Math.max(1, baseY - winY)}
                  fill={C_BRASS}
                  rx="1"
                />
                <rect
                  x={podX}
                  y={podY}
                  width={barW}
                  height={Math.max(1, baseY - podY)}
                  fill={C_DIM}
                  rx="1"
                />
                <text
                  x={groupCenterX}
                  y={baseY + 16}
                  textAnchor="middle"
                  fill={isHovered ? C_INK : C_DIM}
                  fontSize="10"
                >
                  {item.name}
                </text>
              </g>
            );
          })}
        </svg>

        {hovered && hoveredIdx !== null && (
          <div
            className="pointer-events-none absolute top-2 z-10 rounded-sm border border-line-strong bg-bg1 px-2.5 py-1.5 text-2xs text-ink"
            style={{
              left: hoveredIdx >= data.length / 2 ? '12px' : undefined,
              right: hoveredIdx < data.length / 2 ? '12px' : undefined,
            }}
          >
            <div className="font-medium text-ink">{hovered.fullName}</div>
            <div className="mt-0.5 flex items-center gap-3 font-mono tabular-nums">
              <span className="text-brass">Vitórias: {hovered.wins}</span>
              <span className="text-ink-dim">Pódios: {hovered.podiums}</span>
            </div>
          </div>
        )}
      </div>

      <div className="mt-2 flex items-center gap-4 text-2xs text-ink-dim">
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-sm bg-brass" /> Vitórias
        </span>
        <span className="flex items-center gap-1.5">
          <span className="h-2 w-2 rounded-sm bg-ink-dim" /> Pódios
        </span>
      </div>
    </div>
  );
}
