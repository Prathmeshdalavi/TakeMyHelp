import type { ReactNode } from 'react';
import { Reveal } from './Reveal';

const tones = { white: 'bg-white', mist: 'mist-glow', dark: 'aurora-dark on-dark' };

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
      <div className="mx-auto max-w-6xl px-4 py-16 sm:px-6 lg:py-28">
        <span aria-hidden="true" className="accent-bar" />
        <h2 id={`${id}-title`} className="text-3xl font-extrabold tracking-tight sm:text-4xl lg:text-5xl">
          {title}
        </h2>
        {intro && <p className={`mt-3 max-w-2xl text-lg ${tone === 'dark' ? 'text-white/80' : 'text-charcoal/75'}`}>{intro}</p>}
        {children && <Reveal className="mt-8 lg:mt-10">{children}</Reveal>}
      </div>
    </section>
  );
}
