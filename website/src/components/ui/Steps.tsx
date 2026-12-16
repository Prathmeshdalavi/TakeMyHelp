export function Steps({ title, steps }: { title: string; steps: readonly string[] }) {
  return (
    <div className="h-full rounded-card border border-charcoal/10 bg-white p-6 text-charcoal shadow-card">
      <h3 className="text-xl font-semibold">{title}</h3>
      <ol className="mt-5 space-y-4">
        {steps.map((step, index) => (
          <li key={step} className="flex items-center gap-4">
            <span aria-hidden="true" className="flex size-9 shrink-0 items-center justify-center rounded-full bg-charcoal text-sm font-bold text-white">
              {index + 1}
            </span>
            {step}
          </li>
        ))}
      </ol>
    </div>
  );
}
