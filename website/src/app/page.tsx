import {
  CalendarClock, House, LifeBuoy, Lock, MapPin, ShieldCheck, Smartphone,
} from 'lucide-react';
import type { Metadata } from 'next';
import { Hero } from '../components/home/Hero';
import { Accordion } from '../components/ui/Accordion';
import { ComingSoon, Hinglish } from '../components/ui/Badge';
import { IconCard } from '../components/ui/Card';
import { Section } from '../components/ui/Section';
import { Steps } from '../components/ui/Steps';
import { AREAS_TEXT, COPY, CUSTOMER_STEPS, FAQS, LAUNCH_AREAS, PARTNER_STEPS, SERVICES, SITE_URL, serviceId } from '../content/site';

const title = 'Maid Services in Mumbai, Navi Mumbai & Thane – Coming Soon | Takemyhelp';
const description =
  'Takemyhelp is coming soon: maid booking, home cleaning, cooking and everyday home help. Planned launch areas: Mumbai, Navi Mumbai and Thane.';

export const metadata: Metadata = {
  title: { absolute: title },
  description,
  alternates: { canonical: '/' },
  openGraph: { title, description, url: '/', siteName: 'Takemyhelp', locale: 'en_IN', type: 'website' },
  twitter: { card: 'summary', title, description },
};

const organisation = { '@context': 'https://schema.org', '@type': 'Organization', name: 'Takemyhelp', url: SITE_URL };

const REASONS = [
  { icon: MapPin, title: 'Planned around your city', text: `We are preparing to launch in ${AREAS_TEXT}.` },
  { icon: House, title: 'Many tasks, one place', text: 'Cleaning, cooking, laundry and care services are planned in one app.' },
  { icon: CalendarClock, title: 'Your schedule', text: 'The app is being designed for you to choose the time and duration.' },
  { icon: Smartphone, title: 'Separate partner app', text: 'Home-help professionals will get their own app for work requests.' },
];

const SAFETY = [
  { icon: ShieldCheck, title: 'Booking confirmation' },
  { icon: LifeBuoy, title: 'Support and complaints' },
  { icon: Lock, title: 'Privacy and data protection' },
];

export default function HomePage() {
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(organisation) }} />
      <Hero />

      <Section id="services" title="Planned home services" intro={<Hinglish>{COPY.serviceDisclaimer}</Hinglish>}>
        <ul className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {SERVICES.map(({ name, description, icon }) => (
            <li key={name}>
              <IconCard icon={icon} title={name} href={`/services#${serviceId(name)}`}>
                {description}
              </IconCard>
            </li>
          ))}
        </ul>
        <p className="mt-6 font-semibold">
          <Hinglish>{COPY.pricing}</Hinglish>
        </p>
      </Section>

      <Section id="how-it-works" title="How it will work" intro="This is the planned journey. Details may change before launch." tone="mist">
        <div className="grid gap-5 lg:grid-cols-2">
          <Steps title="For households" steps={CUSTOMER_STEPS} />
          <Steps title="For home-help professionals" steps={PARTNER_STEPS} />
        </div>
      </Section>

      <Section id="why" title="Why Takemyhelp">
        <ul className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {REASONS.map(({ icon, title, text }) => (
            <li key={title}>
              <IconCard icon={icon} title={title}>
                {text}
              </IconCard>
            </li>
          ))}
        </ul>
      </Section>

      <Section
        id="safety"
        title="Our Approach to Safety"
        intro={`We are preparing our safety approach and support process. ${COPY.toBeAnnounced}`}
        tone="dark"
      >
        <ul className="grid gap-4 md:grid-cols-3">
          {SAFETY.map(({ icon, title }) => (
            <li key={title}>
              <IconCard icon={icon} title={title}>
                To be announced.
              </IconCard>
            </li>
          ))}
        </ul>
      </Section>

      <Section id="areas" title="Planned launch areas">
        <ul className="grid gap-4 sm:grid-cols-3">
          {LAUNCH_AREAS.map((area) => (
            <li key={area} className="flex flex-col items-start gap-3 rounded-card border border-charcoal/10 bg-mist p-6">
              <MapPin aria-hidden="true" className="size-6 text-brand-button" />
              <h3 className="text-xl font-semibold">{area}</h3>
              <ComingSoon />
            </li>
          ))}
        </ul>
      </Section>

      <Section id="app" tone="mist" title="Get the apps" intro="The apps are not available to download yet.">
        <div className="grid gap-4 md:grid-cols-2">
          <div className="rounded-card bg-charcoal p-6 text-white">
            <h3 className="text-xl font-semibold">Customer app</h3>
            <p className="mt-2 text-white/80">For households booking home help.</p>
            <p className="mt-4">
              <ComingSoon label="Booking" onDark />
            </p>
          </div>
          <section id="partner" aria-labelledby="partner-title" className="rounded-card border border-charcoal/10 bg-white p-6">
            <h3 id="partner-title" className="text-xl font-semibold">Become a partner</h3>
            <p className="mt-2 text-charcoal/75">For home-help professionals looking for work. Earnings are not guaranteed.</p>
            <p className="mt-4">
              <ComingSoon label="Partner registration" />
            </p>
          </section>
        </div>
      </Section>

      <Section id="faq" title="Frequently asked questions">
        <div className="max-w-3xl">
          <Accordion items={FAQS} />
        </div>
      </Section>
    </>
  );
}
