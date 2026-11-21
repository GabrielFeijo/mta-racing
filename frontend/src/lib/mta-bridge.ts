import type {
  ActionFeedback,
  BuilderDraft,
  RacingSnapshot,
  RunDetailsPayload,
} from '@/types/racing';
import { handleDevBrowserFallback } from '@/lib/dev-mock-snapshot';

declare global {
  interface Window {
    mta?: {
      triggerEvent: (eventName: string, ...args: unknown[]) => void;
    };
    mtaReceiveData?: (payload: MtaIncomingMessage) => void;
  }
}

type MtaIncomingMessage =
  | { type: 'snapshot'; data: RacingSnapshot }
  | { type: 'runDetails'; data: RunDetailsPayload | null }
  | { type: 'feedback'; data: ActionFeedback }
  | { type: 'builderDraft'; data: BuilderDraft };

type MessageListener = (msg: MtaIncomingMessage) => void;

const listeners = new Set<MessageListener>();
const queuedMessages: MtaIncomingMessage[] = [];

window.mtaReceiveData = (payload: MtaIncomingMessage) => {
  if (!payload || typeof payload !== 'object') return;
  if (listeners.size === 0) {
    queuedMessages.push(payload);
    return;
  }
  listeners.forEach((listener) => listener(payload));
};

function isInsideMtaCef(): boolean {
  return typeof window.mta?.triggerEvent === 'function';
}

export function subscribeMtaMessages(listener: MessageListener): () => void {
  listeners.add(listener);
  if (queuedMessages.length > 0) {
    const batch = queuedMessages.splice(0, queuedMessages.length);
    batch.forEach((msg) => listener(msg));
  }
  return () => {
    listeners.delete(listener);
  };
}

export function sendMtaAction(action: string, payload: Record<string, unknown> = {}): void {
  const message = { action, ...payload };
  if (isInsideMtaCef()) {
    window.mta!.triggerEvent('mta_racing:cefAction', JSON.stringify(message));
    return;
  }

  handleDevBrowserFallback(action, payload);
}
