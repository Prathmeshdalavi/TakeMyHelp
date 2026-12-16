import type { ReactNode } from 'react';

export function PageHeader({ title, children }: { title: string; children?: ReactNode }) {
  return (
    <div className="aurora-dark">
      <div className="mx-auto max-w-6xl page-enter px-4 py-16 sm:px-6 lg:py-24">
        <span aria-hidden="true" className="accent-bar" />
        <h1 className="text-4xl font-extrabold tracking-tight sm:text-5xl lg:text-6xl">{title}</h1>
        {children && <p className="mt-5 max-w-2xl text-lg text-white/80">{children}</p>}
      </div>
    </div>
  );
}
