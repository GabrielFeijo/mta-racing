import chipSrc from '@/assets/chip-372.svg';

interface Chip372IconProps {
  className?: string;
}

export function Chip372Icon({ className = 'h-8 w-8' }: Chip372IconProps) {
  return <img src={chipSrc} alt="Chip OBD 372" className={className} draggable={false} />;
}
