import type { ReactNode } from 'react';
import { COPY } from '../../content/site';
import { DraftLabel } from '../ui/DraftLabel';

export type LegalSection = { heading: string; body?: ReactNode };

/**
 * A draft legal page. A section without approved text says so, and every section is marked as
 * pending approval, so nothing here reads as a final term.
 */
export function LegalPage({ title, intro, sections }: { title: string; intro: string; sections: readonly LegalSection[] }) {
  return (
    <article className="mx-auto max-w-3xl px-4 py-12 sm:px-6">
      <DraftLabel kind="legal" />
      <h1 className="mt-5 text-4xl font-extrabold tracking-tight">{title}</h1>
      <p className="mt-4 text-lg text-charcoal/75">{intro}</p>
      <dl className="mt-6 rounded-card bg-mist p-5">
        <dt className="font-semibold">Legal entity</dt>
        <dd>[Legal entity name – pending]</dd>
        <dd>[CIN/LLPIN – pending, if applicable]</dd>
        <dd>[GSTIN – pending, if applicable]</dd>
      </dl>
      {sections.map(({ heading, body }) => (
        <section key={heading} className="mt-10">
          <h2 className="text-2xl font-semibold">{heading}</h2>
          <div className="mt-3">
            <DraftLabel kind="approval" />
          </div>
          <div className="mt-3 space-y-3 text-charcoal/80">{body ?? <p>{COPY.toBeAnnounced}</p>}</div>
        </section>
      ))}
    </article>
  );
}
