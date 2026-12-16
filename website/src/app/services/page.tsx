import { Hinglish } from '../../components/ui/Badge';
import { PageHeader } from '../../components/ui/PageHeader';
import { COPY, SERVICES, serviceId } from '../../content/site';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata(
  '/services',
  'Home Cleaning and Cooking Services',
  'Planned Takemyhelp services: home cleaning, cooking, laundry, ironing, babysitting and elderly care. Coming soon.',
);

export default function ServicesPage() {
  return (
    <>
      <PageHeader title="Planned home services">
        <Hinglish>{COPY.serviceDisclaimer}</Hinglish>
      </PageHeader>
      <div className="mx-auto max-w-6xl px-4 py-12 sm:px-6">
        <ul className="grid gap-4 md:grid-cols-2">
          {SERVICES.map(({ name, description, icon: Icon }) => (
            <li key={name}>
              <section id={serviceId(name)} aria-labelledby={`${serviceId(name)}-title`} className="flex h-full gap-4 rounded-card border border-charcoal/10 p-6 shadow-card target:border-brand">
                <span className="flex size-12 shrink-0 items-center justify-center rounded-button bg-brand/10">
                  <Icon aria-hidden="true" className="size-6 text-brand-button" />
                </span>
                <div>
                  <h2 id={`${serviceId(name)}-title`} className="text-xl font-semibold">
                    {name}
                  </h2>
                  <p className="mt-1 text-charcoal/75">{description}</p>
                </div>
              </section>
            </li>
          ))}
        </ul>
        <p className="mt-8 font-semibold">
          <Hinglish>{COPY.pricing}</Hinglish>
        </p>
      </div>
    </>
  );
}
