import { useEffect, useId, useLayoutEffect, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import { Check, ChevronDown } from 'lucide-react';
import { cn } from '@/lib/cn';

interface SelectOption<T extends string | number = string | number> {
  value: T;
  label: string;
  disabled?: boolean;
}

interface SelectProps<T extends string | number = string | number> {
  value: T | '';
  options: ReadonlyArray<SelectOption<T>>;
  onChange: (value: T) => void;
  placeholder?: string;
  disabled?: boolean;
  size?: 'sm' | 'md';
  align?: 'left' | 'right';
  className?: string;
}

interface MenuCoords {
  top?: number;
  bottom?: number;
  left?: number;
  right?: number;
  width?: number;
  minWidth?: number;
  maxWidth: number;
  maxHeight: number;
}

const VIEWPORT_PAD = 8;
const MENU_GAP = 4;
const MAX_MENU_HEIGHT = 240;

export function Select<T extends string | number = string | number>({
  value,
  options,
  onChange,
  placeholder = 'Selecionar…',
  disabled = false,
  size = 'md',
  align = 'left',
  className,
}: SelectProps<T>) {
  const [open, setOpen] = useState(false);
  const [coords, setCoords] = useState<MenuCoords | null>(null);
  const [highlightedIndex, setHighlightedIndex] = useState<number>(-1);
  const triggerRef = useRef<HTMLButtonElement | null>(null);
  const menuRef = useRef<HTMLDivElement | null>(null);
  const listboxId = useId();

  const selectedIndex = options.findIndex((opt) => opt.value === value);
  const selectedOption = selectedIndex >= 0 ? options[selectedIndex] : null;
  const isDisabled = disabled || options.length === 0;
  const optionsRef = useRef(options);
  const selectedIndexRef = useRef(selectedIndex);
  optionsRef.current = options;
  selectedIndexRef.current = selectedIndex;

  useEffect(() => {
    if (isDisabled && open) {
      setOpen(false);
    }
  }, [isDisabled, open]);

  useLayoutEffect(() => {
    if (!open || !triggerRef.current) {
      setCoords(null);
      return;
    }

    const rect = triggerRef.current.getBoundingClientRect();
    const viewportW = window.innerWidth;
    const viewportH = window.innerHeight;
    const spaceBelow = viewportH - rect.bottom - VIEWPORT_PAD - MENU_GAP;
    const spaceAbove = rect.top - VIEWPORT_PAD - MENU_GAP;
    const estimatedHeight = Math.min(MAX_MENU_HEIGHT, Math.max(40, options.length * 32 + 10));
    const openUpward = spaceBelow < estimatedHeight && spaceAbove > spaceBelow;

    const next: MenuCoords = {
      maxWidth: viewportW - VIEWPORT_PAD * 2,
      maxHeight: Math.max(88, Math.min(MAX_MENU_HEIGHT, openUpward ? spaceAbove : spaceBelow)),
    };

    if (openUpward) {
      next.bottom = viewportH - rect.top + MENU_GAP;
    } else {
      next.top = rect.bottom + MENU_GAP;
    }

    if (align === 'right') {
      next.right = Math.max(VIEWPORT_PAD, viewportW - rect.right);
      next.minWidth = Math.max(rect.width, 200);
      next.maxWidth = Math.min(340, viewportW - VIEWPORT_PAD * 2);
    } else {
      const width = Math.min(rect.width, viewportW - VIEWPORT_PAD * 2);
      next.width = width;
      next.left = Math.max(VIEWPORT_PAD, Math.min(rect.left, viewportW - width - VIEWPORT_PAD));
    }

    setCoords(next);
  }, [open, align, options.length]);

  useEffect(() => {
    if (!open) return;

    const currentOptions = optionsRef.current;
    const currentSelIdx = selectedIndexRef.current;
    const initialIdx =
      currentSelIdx >= 0 && !currentOptions[currentSelIdx]?.disabled
        ? currentSelIdx
        : currentOptions.findIndex((opt) => !opt.disabled);
    setHighlightedIndex(initialIdx);

    const handleMouseDown = (event: MouseEvent) => {
      const target = event.target as Node | null;
      if (!target) return;
      if (triggerRef.current?.contains(target) || menuRef.current?.contains(target)) {
        return;
      }
      setOpen(false);
    };

    const handleScroll = (event: Event) => {
      const target = event.target as Node | null;
      if (target && menuRef.current?.contains(target)) {
        return;
      }
      setOpen(false);
    };

    const handleClose = () => setOpen(false);

    document.addEventListener('mousedown', handleMouseDown, true);
    window.addEventListener('scroll', handleScroll, true);
    window.addEventListener('resize', handleClose);
    window.addEventListener('blur', handleClose);
    window.addEventListener('mta:escape', handleClose);

    return () => {
      document.removeEventListener('mousedown', handleMouseDown, true);
      window.removeEventListener('scroll', handleScroll, true);
      window.removeEventListener('resize', handleClose);
      window.removeEventListener('blur', handleClose);
      window.removeEventListener('mta:escape', handleClose);
    };
  }, [open]);

  const moveHighlight = (step: 1 | -1) => {
    if (options.length === 0) return;
    let idx = highlightedIndex;
    for (let i = 0; i < options.length; i += 1) {
      idx = (idx + step + options.length) % options.length;
      if (!options[idx]?.disabled) {
        setHighlightedIndex(idx);
        return;
      }
    }
  };

  const commitOption = (option: SelectOption<T>) => {
    if (option.disabled) return;
    onChange(option.value);
    setOpen(false);
  };

  const handleKeyDown = (event: React.KeyboardEvent<HTMLButtonElement>) => {
    if (isDisabled) return;

    if (event.key === 'Escape') {
      if (open) {
        event.preventDefault();
        event.stopPropagation();
        setOpen(false);
      }
      return;
    }

    if (event.key === 'Tab') {
      setOpen(false);
      return;
    }

    if (event.key === 'ArrowDown') {
      event.preventDefault();
      if (!open) {
        setOpen(true);
      } else {
        moveHighlight(1);
      }
      return;
    }

    if (event.key === 'ArrowUp') {
      event.preventDefault();
      if (!open) {
        setOpen(true);
      } else {
        moveHighlight(-1);
      }
      return;
    }

    if (event.key === 'Enter' || event.key === ' ') {
      event.preventDefault();
      if (!open) {
        setOpen(true);
      } else if (highlightedIndex >= 0 && options[highlightedIndex]) {
        commitOption(options[highlightedIndex]);
      }
    }
  };

  const triggerSizing =
    size === 'sm' ? 'h-7 px-2 text-xs gap-1.5' : 'h-8 px-2.5 text-[13px] gap-2';
  const itemSizing = size === 'sm' ? 'px-2.5 py-1.5 text-xs' : 'px-2.5 py-1.5 text-[13px]';

  return (
    <>
      <button
        ref={triggerRef}
        type="button"
        role="combobox"
        aria-expanded={open}
        aria-haspopup="listbox"
        aria-controls={open ? listboxId : undefined}
        disabled={isDisabled}
        onClick={() => {
          if (!isDisabled) {
            setOpen((prev) => !prev);
          }
        }}
        onKeyDown={handleKeyDown}
        className={cn(
          'inline-flex items-center justify-between rounded-sm border bg-bg2 text-left text-ink outline-none transition-colors',
          open
            ? 'border-line-strong bg-bg3'
            : 'border-line hover:border-line-strong hover:bg-bg3/50 focus-visible:border-line-strong',
          'disabled:cursor-not-allowed disabled:opacity-40',
          triggerSizing,
          className,
        )}
      >
        <span className={cn('min-w-0 flex-1 truncate', !selectedOption && 'text-ink-faint')}>
          {selectedOption ? selectedOption.label : placeholder}
        </span>
        <ChevronDown
          className={cn(
            'h-3.5 w-3.5 shrink-0 text-ink-dim transition-transform duration-150',
            open && 'rotate-180 text-ink',
          )}
          strokeWidth={1.75}
        />
      </button>

      {open &&
        coords &&
        createPortal(
          <div
            ref={menuRef}
            id={listboxId}
            role="listbox"
            style={{
              top: coords.top,
              bottom: coords.bottom,
              left: coords.left,
              right: coords.right,
              width: coords.width,
              minWidth: coords.minWidth,
              maxWidth: coords.maxWidth,
              maxHeight: coords.maxHeight,
            }}
            className="fixed z-50 overflow-y-auto rounded-sm border border-line-strong bg-bg1 py-1"
          >
            {options.map((opt, idx) => {
              const isSelected = opt.value === value;
              const isHighlighted = idx === highlightedIndex;
              return (
                <button
                  key={String(opt.value)}
                  type="button"
                  role="option"
                  aria-selected={isSelected}
                  disabled={opt.disabled}
                  onMouseDown={(e) => e.preventDefault()}
                  onMouseEnter={() => setHighlightedIndex(idx)}
                  onClick={() => commitOption(opt)}
                  className={cn(
                    'flex w-full items-center justify-between gap-2 text-left transition-colors',
                    itemSizing,
                    opt.disabled && 'cursor-not-allowed opacity-40',
                    isSelected
                      ? 'bg-bg3 font-medium text-ink'
                      : isHighlighted
                        ? 'bg-bg2 text-ink'
                        : 'text-ink-dim hover:bg-bg2 hover:text-ink',
                  )}
                >
                  <span className="min-w-0 flex-1 truncate">{opt.label}</span>
                  {isSelected && <Check className="h-3.5 w-3.5 shrink-0 text-signal" strokeWidth={2} />}
                </button>
              );
            })}
          </div>,
          document.body,
        )}
    </>
  );
}
