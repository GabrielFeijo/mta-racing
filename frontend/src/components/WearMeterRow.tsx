import { Meter } from '@/components/ui';

interface WearMeterRowProps {
  label: string;
  value: number;
}

export function WearMeterRow({ label, value }: WearMeterRowProps) {
  return <Meter label={label} value={value} />;
}
