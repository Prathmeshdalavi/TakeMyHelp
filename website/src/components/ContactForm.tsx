'use client';

import Link from 'next/link';
import { type FormEvent, type ReactNode, useEffect, useRef, useState } from 'react';
import { enquirySchema, type EnquiryType, type FieldErrors, fieldErrors, PARTNER_SUBJECT } from '../lib/contact/schema';

type Status = { kind: 'idle' | 'busy' } | { kind: 'test' | 'error'; text: string };

const control =
  'mt-1 w-full rounded-lg border border-black/25 bg-white px-3 py-2.5 text-base aria-invalid:border-red-700';

export function ContactForm({ initialType }: { initialType: EnquiryType }) {
  const [type, setType] = useState<EnquiryType>(initialType);
  const [subject, setSubject] = useState(initialType === 'partner' ? PARTNER_SUBJECT : '');
  const [errors, setErrors] = useState<FieldErrors>({});
  const [status, setStatus] = useState<Status>({ kind: 'idle' });
  // Disabled until the script runs, so the browser never submits the form by itself.
  const [shownAt, setShownAt] = useState(0);
  const form = useRef<HTMLFormElement>(null);

  useEffect(() => setShownAt(Date.now()), []);
  useEffect(() => {
    form.current?.querySelector<HTMLElement>('[aria-invalid="true"]')?.focus();
  }, [errors]);

  function chooseType(next: EnquiryType) {
    setType(next);
    if (next === 'partner' && !subject) setSubject(PARTNER_SUBJECT);
    if (next === 'customer' && subject === PARTNER_SUBJECT) setSubject('');
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const data = new FormData(event.currentTarget);
    const values = {
      type,
      subject,
      name: data.get('name'),
      email: data.get('email'),
      message: data.get('message'),
      consent: data.get('consent') === 'on',
    };
    const parsed = enquirySchema.safeParse(values);
    if (!parsed.success) {
      setErrors(fieldErrors(parsed.error));
      setStatus({ kind: 'error', text: 'Please check the highlighted fields.' });
      return;
    }
    setErrors({});
    setStatus({ kind: 'busy' });
    try {
      const response = await fetch('/api/contact', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ ...parsed.data, website: data.get('website'), elapsedMs: Date.now() - shownAt }),
        signal: AbortSignal.timeout(15_000),
      });
      const body = await response.json();
      if (response.ok && body.status === 'test') {
        setStatus({ kind: 'test', text: body.notice });
      } else {
        setErrors(body.fields ?? {});
        setStatus({ kind: 'error', text: body.error ?? 'Something went wrong. Please try again.' });
      }
    } catch {
      setStatus({ kind: 'error', text: 'Could not reach the server. Check your connection and try again.' });
    }
  }

  const invalid = (name: keyof FieldErrors) => ({
    id: name,
    name,
    'aria-invalid': errors[name] ? true : undefined,
    'aria-describedby': errors[name] ? `${name}-error` : undefined,
  });

  return (
    <form ref={form} onSubmit={submit} method="post" noValidate className="mt-6 space-y-5">
      <p className="rounded-lg bg-charcoal px-4 py-2 text-sm font-medium text-white">
        Test mode: nothing you type here is sent or stored.
      </p>

      <fieldset>
        <legend className="font-medium">Enquiry type</legend>
        <div className="mt-2 flex flex-wrap gap-x-6 gap-y-2">
          {(['customer', 'partner'] as const).map((value) => (
            <label key={value} className="flex items-center gap-2 py-1">
              <input
                type="radio"
                name="type"
                value={value}
                checked={type === value}
                onChange={() => chooseType(value)}
                className="size-4 accent-brand-button"
              />
              {value === 'customer' ? 'Customer' : 'Partner Registration'}
            </label>
          ))}
        </div>
      </fieldset>

      <Field name="name" label="Name" error={errors.name}>
        <input {...invalid('name')} autoComplete="name" maxLength={80} className={control} />
      </Field>
      <Field name="email" label="Email" error={errors.email}>
        <input {...invalid('email')} type="email" autoComplete="email" maxLength={254} className={control} />
      </Field>
      <Field name="subject" label="Subject" error={errors.subject}>
        <input
          {...invalid('subject')}
          value={subject}
          onChange={(event) => setSubject(event.target.value)}
          maxLength={120}
          className={control}
        />
      </Field>
      <Field name="message" label="Message" error={errors.message}>
        <textarea {...invalid('message')} rows={5} maxLength={2000} className={control} />
      </Field>

      {/* Honeypot: hidden from people and screen readers, tempting to bots. */}
      <div aria-hidden="true" className="hidden">
        <label>
          Website
          <input name="website" tabIndex={-1} autoComplete="off" />
        </label>
      </div>

      <div>
        <div className="flex items-start gap-3">
          <input {...invalid('consent')} type="checkbox" className="mt-1 size-4 accent-brand-button" />
          <label htmlFor="consent">
            I agree that these details may be used to reply to my enquiry. See the{' '}
            <Link href="/privacy" className="underline underline-offset-4">
              draft Privacy Policy
            </Link>
            .
          </label>
        </div>
        <ErrorText name="consent" error={errors.consent} />
      </div>

      <button
        type="submit"
        disabled={!shownAt || status.kind === 'busy'}
        className="w-full rounded-lg bg-brand-button px-5 py-3 font-semibold text-white hover:brightness-110 disabled:opacity-60 sm:w-auto"
      >
        {status.kind === 'busy' ? 'Checking…' : 'Check enquiry'}
      </button>

      <p role="status" className={status.kind === 'error' ? 'font-medium text-red-700' : 'font-medium'}>
        {'text' in status ? status.text : ''}
      </p>
    </form>
  );
}

function ErrorText({ name, error }: { name: string; error?: string }) {
  if (!error) return null;
  return (
    <p id={`${name}-error`} className="mt-1 text-sm text-red-700">
      {error}
    </p>
  );
}

function Field({ name, label, error, children }: { name: string; label: string; error?: string; children: ReactNode }) {
  return (
    <div>
      <label htmlFor={name} className="font-medium">
        {label}
      </label>
      {children}
      <ErrorText name={name} error={error} />
    </div>
  );
}
