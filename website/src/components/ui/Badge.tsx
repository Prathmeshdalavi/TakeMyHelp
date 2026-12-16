import { COPY } from '../../content/site';

export function ComingSoon({ label, onDark = false }: { label?: string; onDark?: boolean }) {
  return (
    <span
      className={`inline-flex items-center gap-2 rounded-full border px-3 py-1 text-sm font-semibold ${
        onDark ? 'border-white/25 text-white' : 'border-brand-button/30 bg-brand/10 text-charcoal'
      }`}
    >
      <span aria-hidden="true" className="size-2 rounded-full bg-brand" />
      {label ? `${label}: ${COPY.comingSoon}` : COPY.comingSoon}
    </span>
  );
}

/** Marks approved Hinglish wording so screen readers and search engines read it correctly. */
export function Hinglish({ children }: { children: string }) {
  return <span lang="hi-Latn">{children}</span>;
}
