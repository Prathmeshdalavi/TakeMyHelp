const TEXT = { approval: 'Draft – pending approval', legal: 'Draft – pending legal review' };

export function DraftLabel({ kind }: { kind: keyof typeof TEXT }) {
  return (
    <p className="inline-block rounded-button bg-charcoal px-4 py-2 text-sm font-semibold text-white">{TEXT[kind]}</p>
  );
}
