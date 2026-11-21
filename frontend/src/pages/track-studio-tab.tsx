import { Lock } from 'lucide-react';
import type { BuilderDraft, RacingSnapshot } from '@/types/racing';
import { CircuitCreatorForm } from '@/components/circuit-creator-form';
import { CircuitCatalogCard } from '@/components/circuit-catalog-card';

interface TrackStudioTabProps {
  snapshot: RacingSnapshot;
  externalDraft: BuilderDraft | null;
  saveSuccessSeq: number;
}

export function TrackStudioTab({ snapshot, externalDraft, saveSuccessSeq }: TrackStudioTabProps) {
  const authorized = snapshot.profile.canBuildCircuits;

  return (
    <div className="space-y-4">
      {authorized ? (
        <CircuitCreatorForm
          config={snapshot.config}
          externalDraft={externalDraft}
          resetSignal={saveSuccessSeq}
        />
      ) : (
        <div className="flex items-center gap-3 rounded-md border border-line bg-bg1 p-3 text-xs text-ink-dim">
          <Lock className="h-4 w-4 shrink-0 text-ink-faint" strokeWidth={1.75} />
          <span>
            A criação e edição de circuitos oficiais é restrita à Staff / organizadores autorizados. Abaixo estão todas as
            pistas cadastradas.
          </span>
        </div>
      )}

      <div className="grid grid-cols-1 gap-3 md:grid-cols-2">
        {snapshot.circuits.map((circuit) => (
          <CircuitCatalogCard key={circuit.id} circuit={circuit} authorized={authorized} />
        ))}
      </div>
    </div>
  );
}
