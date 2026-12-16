export function Steps({ title, steps }: { title: string; steps: readonly string[] }) {
  return (
    <div className="lux-card h-full p-6 sm:p-8">
      <h3 className="text-xl font-semibold">{title}</h3>
      <ol className="mt-6 space-y-5">
        {steps.map((step, index) => (
          <li key={step} className="relative flex items-center gap-4 [&:not(:last-child)]:after:absolute [&:not(:last-child)]:after:left-[1.1rem] [&:not(:last-child)]:after:top-full [&:not(:last-child)]:after:h-5 [&:not(:last-child)]:after:w-px [&:not(:last-child)]:after:bg-brand/35">
            <span aria-hidden="true" className="flex size-9 shrink-0 items-center justify-center rounded-full bg-gradient-to-br from-brand-button to-[#8f3a07] text-sm font-bold text-white shadow-[0_6px_14px_-6px_rgb(194_80_10/0.8)]">
              {index + 1}
            </span>
            {step}
          </li>
        ))}
      </ol>
    </div>
  );
}
