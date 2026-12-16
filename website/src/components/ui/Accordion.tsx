import { ChevronDown } from 'lucide-react';
import type { Faq } from '../../content/site';
import { COPY } from '../../content/site';

const hinglish: readonly string[] = [COPY.pricing];

/** Native details/summary: keyboard and screen reader support without any script. */
export function Accordion({ items }: { items: readonly Faq[] }) {
  return (
    <div className="divide-y divide-charcoal/10 rounded-card border border-charcoal/10 bg-white">
      {items.map(({ question, answer }) => (
        <details key={question} className="group px-5">
          <summary className="flex min-h-14 cursor-pointer list-none items-center justify-between gap-4 py-3 font-semibold [&::-webkit-details-marker]:hidden">
            {question}
            <ChevronDown aria-hidden="true" className="size-5 shrink-0 text-brand-button transition group-open:rotate-180" />
          </summary>
          <p className="pb-4 text-charcoal/75" lang={hinglish.includes(answer) ? 'hi-Latn' : undefined}>
            {answer}
          </p>
        </details>
      ))}
    </div>
  );
}
