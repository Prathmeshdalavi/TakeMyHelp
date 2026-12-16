import { ArrowRight } from 'lucide-react';
import { AREAS_TEXT } from '../../content/site';
import { ButtonLink } from '../ui/ButtonLink';
import { Reveal } from '../ui/Reveal';
import { ServiceTiles } from './ServiceTiles';

export function Hero() {
  return (
    <section aria-labelledby="hero-title" className="aurora">
      <div className="mx-auto grid max-w-6xl items-center gap-10 px-4 py-16 sm:px-6 lg:grid-cols-[1.1fr_1fr] lg:py-32">
        <Reveal className="page-enter">
          <h1 id="hero-title" className="text-4xl font-extrabold leading-[1.08] tracking-tight sm:text-6xl lg:text-7xl">
            Home help for <span className="text-gradient">busy households</span>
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
        <ServiceTiles />
      </div>
    </section>
  );
}
