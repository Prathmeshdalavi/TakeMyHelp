import { contactMode } from './mode';
import { createRateLimiter } from './rate-limit';
import { enquirySchema, fieldErrors } from './schema';

export const MAX_BODY_BYTES = 10_000;
export const MIN_FILL_MS = 3_000;

const defaultLimiter = createRateLimiter({ perKey: 5, total: 100, windowMs: 10 * 60_000 });

const reply = (status: number, body: Record<string, unknown>) =>
  Response.json(body, { status, headers: { 'Cache-Control': 'no-store' } });

function sameOrigin(request: Request): boolean {
  const origin = request.headers.get('origin');
  const host = request.headers.get('host');
  if (!origin || !host) return false;
  try {
    return new URL(origin).host === host;
  } catch {
    return false;
  }
}

/** Reads the body but stops as soon as it passes the cap, whatever Content-Length claims. */
async function readCapped(request: Request): Promise<string | null> {
  if (!request.body) return '';
  const reader = request.body.getReader();
  const decoder = new TextDecoder();
  let size = 0;
  let text = '';
  for (;;) {
    const { done, value } = await reader.read();
    if (done) return text + decoder.decode();
    size += value.byteLength;
    if (size > MAX_BODY_BYTES) {
      await reader.cancel();
      return null;
    }
    text += decoder.decode(value, { stream: true });
  }
}

/** Nothing here stores, logs or forwards an enquiry. */
export async function handleContact(
  request: Request,
  env: Record<string, string | undefined> = process.env,
  allow = defaultLimiter,
): Promise<Response> {
  // Checked first: while the form is off the body is never read.
  if (contactMode(env) === 'off') return reply(503, { error: 'Contact form is not available yet.' });

  if (!sameOrigin(request)) return reply(403, { error: 'Request not allowed.' });
  if (!request.headers.get('content-type')?.startsWith('application/json')) {
    return reply(415, { error: 'Unsupported request.' });
  }
  const client = request.headers.get('x-forwarded-for')?.split(',')[0]?.trim() || 'unknown';
  if (!allow(client)) return reply(429, { error: 'Too many attempts. Please try again later.' });

  const raw = await readCapped(request);
  if (raw === null) return reply(413, { error: 'Message is too large.' });

  let data: unknown;
  try {
    data = JSON.parse(raw);
  } catch {
    return reply(400, { error: 'Unsupported request.' });
  }
  if (typeof data !== 'object' || data === null) return reply(400, { error: 'Unsupported request.' });

  // Spam checks: a hidden field people never see, and a form filled faster than a person can.
  const { website, elapsedMs } = data as { website?: unknown; elapsedMs?: unknown };
  if (website !== '') return reply(400, { error: 'Request not allowed.' });
  if (typeof elapsedMs !== 'number' || !(elapsedMs >= MIN_FILL_MS)) {
    return reply(400, { error: 'Please wait a few seconds and try again.' });
  }

  const parsed = enquirySchema.safeParse(data);
  if (!parsed.success) {
    return reply(422, { error: 'Please check the highlighted fields.', fields: fieldErrors(parsed.error) });
  }

  return reply(200, { status: 'test', notice: 'Test mode: message not sent.' });
}
