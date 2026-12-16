import { ArrowRight } from 'lucide-react';
import { AREAS_TEXT, SERVICES } from '../../content/site';
import { ComingSoon } from '../ui/Badge';
import { ButtonLink } from '../ui/ButtonLink';
import { Reveal } from '../ui/Reveal';

export function Hero() {
  return (
    <section aria-labelledby="hero-title" className="bg-mist">
      <div className="mx-auto grid max-w-6xl items-center gap-10 px-4 py-12 sm:px-6 lg:grid-cols-[1.1fr_1fr] lg:py-24">
        <Reveal>
          <ComingSoon />
          <h1 id="hero-title" className="mt-5 text-4xl font-extrabold leading-tight tracking-tight sm:text-5xl lg:text-6xl">
            Home help for <span className="text-brand-button">busy households</span>
          </h1>
          <p className="mt-5 max-w-xl text-lg text-charcoal/75">
            Takemyhelp is an upcoming maid booking and home services platform for home cleaning, cooking and everyday
            home help. Planned launch areas: {AREAS_TEXT}.
          </p>
          <div className="mt-8 flex flex-col gap-3 sm:flex-row">
            <ButtonLink href="/#app">
              Book Home Help <ArrowRight aria-hidden="true" className="size-5" />
            </ButtonLink>
            <ButtonLink href="/become-a-partner" variant="secondary">
              Become a Partner
            </ButtonLink>
          </div>
        </Reveal>

        {/* Temporary visual built from the service icons, until photography is approved. */}
        <ul aria-hidden="true" className="grid grid-cols-3 gap-3 rounded-[2rem] bg-charcoal p-4 sm:p-6">
          {SERVICES.slice(0, 9).map(({ name, icon: Icon }, index) => (
            <li
              key={name}
              className={`flex aspect-square items-center justify-center rounded-card ${index % 4 === 0 ? 'bg-brand text-charcoal' : 'bg-white/10 text-white'}`}
            >
              <Icon className="size-9 sm:size-11" strokeWidth={1.5} />
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
