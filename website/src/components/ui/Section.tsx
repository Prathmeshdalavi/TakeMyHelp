import type { ReactNode } from 'react';
import { Reveal } from './Reveal';

const tones = { white: 'bg-white', mist: 'bg-mist', dark: 'bg-charcoal text-white' };

export function Section({
  id,
  title,
  intro,
  tone = 'white',
  children,
}: {
  id: string;
  title: string;
  intro?: ReactNode;
  tone?: keyof typeof tones;
  children?: ReactNode;
}) {
  return (
    <section id={id} aria-labelledby={`${id}-title`} className={tones[tone]}>
      <div className="mx-auto max-w-6xl px-4 py-14 sm:px-6 lg:py-24">
        <h2 id={`${id}-title`} className="text-3xl font-bold tracking-tight lg:text-4xl">
          {title}
        </h2>
        {intro && <p className={`mt-3 max-w-2xl text-lg ${tone === 'dark' ? 'text-white/80' : 'text-charcoal/75'}`}>{intro}</p>}
        {children && <Reveal className="mt-8 lg:mt-10">{children}</Reveal>}
      </div>
    </section>
  );
}
