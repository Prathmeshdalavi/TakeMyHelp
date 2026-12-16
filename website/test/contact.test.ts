import { describe, expect, it } from 'vitest';
import { handleContact, MAX_BODY_BYTES } from '../src/lib/contact/handle';
import { contactMode } from '../src/lib/contact/mode';
import { createRateLimiter } from '../src/lib/contact/rate-limit';
import { enquirySchema } from '../src/lib/contact/schema';

const local = { CONTACT_DELIVERY: 'local', NODE_ENV: 'development' };
const enquiry = {
  type: 'customer',
  name: 'Test Person',
  email: 'test@example.com',
  subject: 'A question',
  message: 'This is a test enquiry.',
  consent: true,
};
const valid = { ...enquiry, website: '', elapsedMs: 5000 };

function post(body: unknown, headers: Record<string, string> = {}) {
  return new Request('http://localhost:3100/api/contact', {
    method: 'POST',
    headers: {
      host: 'localhost:3100',
      origin: 'http://localhost:3100',
      'content-type': 'application/json',
      ...headers,
    },
    body: typeof body === 'string' ? body : JSON.stringify(body),
  });
}

const allowAll = () => true;
const send = (body: unknown, headers?: Record<string, string>) => handleContact(post(body, headers), local, allowAll);

describe('delivery mode', () => {
  it('is off unless explicitly local outside production', () => {
    expect(contactMode({})).toBe('off');
    expect(contactMode({ CONTACT_DELIVERY: 'email' })).toBe('off');
    expect(contactMode({ CONTACT_DELIVERY: 'LOCAL' })).toBe('off');
    expect(contactMode({ CONTACT_DELIVERY: 'local', NODE_ENV: 'production' })).toBe('off');
    expect(contactMode(local)).toBe('local');
  });

  it.each([{}, { CONTACT_DELIVERY: 'email' }, { CONTACT_DELIVERY: 'local', NODE_ENV: 'production' }])(
    'refuses without reading the body when off (%o)',
    async (env) => {
      const request = post(valid);
      const response = await handleContact(request, env, allowAll);
      expect(response.status).toBe(503);
      expect(await response.json()).toEqual({ error: 'Contact form is not available yet.' });
      expect(request.bodyUsed).toBe(false);
    },
  );
});

describe('local mode', () => {
  it.each(['customer', 'partner'])('accepts a %s enquiry but never claims it was sent', async (type) => {
    const response = await send({ ...valid, type });
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ status: 'test', notice: 'Test mode: message not sent.' });
  });

  it('reports each invalid field', async () => {
    const response = await send({ ...valid, type: 'other', email: 'nope', message: 'short', consent: false });
    expect(response.status).toBe(422);
    expect(Object.keys((await response.json()).fields).sort()).toEqual(['consent', 'email', 'message', 'type']);
  });

  it.each(['name', 'subject'])('refuses a line break in %s', (field) => {
    expect(enquirySchema.safeParse({ ...enquiry, [field]: 'Hello\r\nBcc: someone@example.com' }).success).toBe(false);
  });

  it('keeps line breaks in the message', () => {
    expect(enquirySchema.parse({ ...enquiry, message: 'First line\nSecond line' }).message).toContain('\n');
  });
});

describe('spam and abuse checks', () => {
  it('refuses a filled honeypot', async () => {
    expect((await send({ ...valid, website: 'http://spam.example' })).status).toBe(400);
  });

  it.each([100, -1, undefined, '9000'])('refuses a fill time of %s', async (elapsedMs) => {
    expect((await send({ ...valid, elapsedMs })).status).toBe(400);
  });

  it('refuses another or a missing origin', async () => {
    expect((await send(valid, { origin: 'https://evil.example' })).status).toBe(403);
    expect((await send(valid, { origin: '' })).status).toBe(403);
  });

  it('refuses a non-JSON content type', async () => {
    expect((await send(valid, { 'content-type': 'text/plain' })).status).toBe(415);
  });

  it.each(['{', 'null', '5'])('refuses the body %s', async (body) => {
    expect((await send(body)).status).toBe(400);
  });

  it('refuses a body over the cap', async () => {
    expect((await send({ ...valid, message: 'a'.repeat(MAX_BODY_BYTES) })).status).toBe(413);
  });

  it('limits repeated attempts and resets after the window', async () => {
    const allow = createRateLimiter({ perKey: 2, total: 3, windowMs: 1000 });
    expect([allow('a', 5000), allow('a', 5001), allow('a', 5002)]).toEqual([true, true, false]);
    expect([allow('b', 5003), allow('c', 5004)]).toEqual([true, false]);
    expect(allow('a', 6000)).toBe(true);
    const response = await handleContact(post(valid), local, () => false);
    expect(response.status).toBe(429);
  });
});
