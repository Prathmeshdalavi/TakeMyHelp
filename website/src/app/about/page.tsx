import { Home, MapPin, Smartphone } from 'lucide-react';
import { IconCard } from '../../components/ui/Card';
import { DraftLabel } from '../../components/ui/DraftLabel';
import { PageHeader } from '../../components/ui/PageHeader';
import { Section } from '../../components/ui/Section';
import { AREAS_TEXT } from '../../content/site';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata('/about', 'About Us', `About Takemyhelp, an upcoming home services platform. Planned launch areas: ${AREAS_TEXT}.`);

// Proposed company statements: they need the owner's approval before launch.
const VISION = 'To make finding home help simple and respectful, for households and for the people who do the work.';
const MISSION = 'To build one clear place where households can arrange home help and professionals can find work.';
const VALUES = [
  { title: 'Clarity', text: 'Say plainly what is offered, and what is not yet decided.' },
  { title: 'Respect', text: 'Treat household work, and the people who do it, with dignity.' },
  { title: 'Care', text: 'Think about both the home being visited and the person visiting it.' },
];

export default function AboutPage() {
  return (
    <>
      <PageHeader title="About Takemyhelp">
        Takemyhelp is an upcoming maid booking and home services platform. It is being built to connect households with
        home-help professionals. Planned launch areas: {AREAS_TEXT}.
      </PageHeader>

      <Section id="purpose" title="Vision and mission">
        <DraftLabel kind="approval" />
        <div className="mt-5 grid gap-5 md:grid-cols-2">
          <div className="rounded-card border border-charcoal/10 p-6 shadow-card">
            <h3 className="text-xl font-semibold">Vision</h3>
            <p className="mt-2 text-charcoal/75">{VISION}</p>
          </div>
          <div className="rounded-card border border-charcoal/10 p-6 shadow-card">
            <h3 className="text-xl font-semibold">Mission</h3>
            <p className="mt-2 text-charcoal/75">{MISSION}</p>
          </div>
        </div>
      </Section>

      <Section id="values" title="Values" tone="mist">
        <DraftLabel kind="approval" />
        <ul className="mt-5 grid gap-4 md:grid-cols-3">
          {VALUES.map(({ title, text }) => (
            <li key={title} className="rounded-card border border-charcoal/10 bg-white p-6 shadow-card">
              <h3 className="text-lg font-semibold">{title}</h3>
              <p className="mt-2 text-charcoal/75">{text}</p>
            </li>
          ))}
        </ul>
      </Section>

      <Section id="different" title="What we are planning differently">
        <ul className="grid gap-4 md:grid-cols-3">
          <li>
            <IconCard icon={Home} title="Many tasks, one place">
              Cleaning, cooking, laundry and care services are planned in one app.
            </IconCard>
          </li>
          <li>
            <IconCard icon={Smartphone} title="An app for each side">
              Separate apps are planned for households and for home-help professionals.
            </IconCard>
          </li>
          <li>
            <IconCard icon={MapPin} title="Planned around your city">
              We are preparing to launch in {AREAS_TEXT}.
            </IconCard>
          </li>
        </ul>
      </Section>

      <Section id="commitment" title="Customers and workers" tone="mist">
        <DraftLabel kind="approval" />
        <div className="mt-5 grid gap-5 md:grid-cols-2">
          <p className="rounded-card bg-white p-6 shadow-card">
            For customers, we intend to explain services, pricing and policies clearly before anyone books.
          </p>
          <p className="rounded-card bg-white p-6 shadow-card">
            For workers, we intend to explain the terms of work clearly before anyone registers. Earnings are not
            guaranteed.
          </p>
        </div>
      </Section>
    </>
  );
}
