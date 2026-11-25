import type { CheckpointPoint, CircuitMode, GridPoint } from '@/types/racing';

interface TrackMapPreviewProps {
  checkpoints: CheckpointPoint[];
  startGrid?: GridPoint[];
  mode: CircuitMode;
  heightClass?: string;
}

const COLOR_SIGNAL = 'rgb(var(--c-signal))';
const COLOR_TRACK = 'rgb(var(--c-ink-dim))';
const COLOR_FAINT = 'rgb(var(--c-ink-faint))';
const COLOR_BG = 'rgb(var(--c-bg1))';

export function TrackMapPreview({
  checkpoints,
  startGrid = [],
  mode,
  heightClass = 'h-44',
}: TrackMapPreviewProps) {
  if (!checkpoints || checkpoints.length === 0) {
    return (
      <div
        className={`${heightClass} flex items-center justify-center rounded-sm border border-line bg-bg1 text-2xs text-ink-faint`}
      >
        Nenhum ponto mapeado
      </div>
    );
  }

  const allPoints = [...checkpoints, ...startGrid];
  let minX = Infinity;
  let maxX = -Infinity;
  let minY = Infinity;
  let maxY = -Infinity;

  for (const pt of allPoints) {
    if (pt.x < minX) minX = pt.x;
    if (pt.x > maxX) maxX = pt.x;
    if (pt.y < minY) minY = pt.y;
    if (pt.y > maxY) maxY = pt.y;
  }

  const spanX = Math.max(20, maxX - minX);
  const spanY = Math.max(20, maxY - minY);
  const width = 340;
  const height = 186;
  const pad = 24;

  const scale = Math.min((width - pad * 2) / spanX, (height - pad * 2) / spanY);
  const offsetX = (width - spanX * scale) / 2;
  const offsetY = (height - spanY * scale) / 2;

  const project = (pt: { x: number; y: number }) => ({
    x: offsetX + (pt.x - minX) * scale,
    y: height - (offsetY + (pt.y - minY) * scale),
  });

  const projectedCps = checkpoints.map(project);
  const polyPoints = projectedCps.map((p) => `${p.x.toFixed(1)},${p.y.toFixed(1)}`).join(' ');
  const firstPt = projectedCps[0];
  const lastPt = projectedCps[projectedCps.length - 1];

  return (
    <div className={`${heightClass} relative overflow-hidden rounded-sm border border-line bg-bg1`}>
      <svg viewBox={`0 0 ${width} ${height}`} className="h-full w-full">
        {mode === 'circuit' && projectedCps.length >= 2 && (
          <line
            x1={lastPt.x}
            y1={lastPt.y}
            x2={firstPt.x}
            y2={firstPt.y}
            stroke={COLOR_TRACK}
            strokeWidth="1"
            strokeDasharray="3 3"
            strokeOpacity="0.6"
          />
        )}

        <polyline
          fill="none"
          stroke={COLOR_TRACK}
          strokeWidth="1.25"
          strokeLinecap="round"
          strokeLinejoin="round"
          points={polyPoints}
        />

        {startGrid.map((slot, idx) => {
          const p = project(slot);
          const svgDeg = -(slot.rot ?? 0);
          return (
            <g key={`grid-${idx}`} transform={`translate(${p.x.toFixed(1)}, ${p.y.toFixed(1)}) rotate(${svgDeg.toFixed(1)})`}>
              <rect x="-2.5" y="-4" width="5" height="8" fill={COLOR_BG} stroke={COLOR_SIGNAL} strokeWidth="1" />
            </g>
          );
        })}

        {projectedCps.map((pt, idx) => {
          const isStart = idx === 0;
          const isEnd = idx === projectedCps.length - 1 && mode === 'sprint';
          if (isStart) {
            return <circle key={idx} cx={pt.x} cy={pt.y} r={4} fill={COLOR_SIGNAL} stroke={COLOR_BG} strokeWidth="1.5" />;
          }
          if (isEnd) {
            return <circle key={idx} cx={pt.x} cy={pt.y} r={3.5} fill={COLOR_BG} stroke={COLOR_TRACK} strokeWidth="1.5" />;
          }
          return <circle key={idx} cx={pt.x} cy={pt.y} r={1.8} fill={COLOR_FAINT} />;
        })}
      </svg>

      <div className="pointer-events-none absolute bottom-1.5 left-2 flex items-center gap-3 text-2xs text-ink-dim">
        <span className="flex items-center gap-1">
          <span className="h-1.5 w-1.5 rounded-full bg-signal" /> Largada
        </span>
        <span>{checkpoints.length} checkpoints</span>
        {startGrid.length > 0 && <span>Grid {startGrid.length}</span>}
      </div>
      <div className="pointer-events-none absolute right-2 top-1.5 text-2xs text-ink-faint">
        {mode === 'circuit' ? 'Circuito' : 'Arrancada'}
      </div>
    </div>
  );
}
