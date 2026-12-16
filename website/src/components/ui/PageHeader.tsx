import type { ReactNode } from 'react';
import { ComingSoon } from './Badge';

export function PageHeader({ title, children }: { title: string; children?: ReactNode }) {
  return (
    <div className="bg-mist">
      <div className="mx-auto max-w-6xl px-4 py-12 sm:px-6 lg:py-16">
        <ComingSoon />
        <h1 className="mt-5 text-4xl font-extrabold tracking-tight sm:text-5xl">{title}</h1>
        {children && <p className="mt-4 max-w-2xl text-lg text-charcoal/75">{children}</p>}
      </div>
    </div>
  );
}
