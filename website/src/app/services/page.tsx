import { Hinglish } from '../../components/ui/Badge';
import { PageHeader } from '../../components/ui/PageHeader';
import { COPY, SERVICES, serviceId } from '../../content/site';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata(
  '/services',
  'Home Cleaning and Cooking Services',
  'Planned Takemyhelp services: home cleaning, cooking, laundry, ironing, babysitting and elderly care.',
);

export default function ServicesPage() {
  return (
    <>
      <PageHeader title="Planned home services">
        <Hinglish>{COPY.serviceDisclaimer}</Hinglish>
      </PageHeader>
      <div className="mx-auto max-w-6xl px-4 py-16 sm:px-6 lg:py-24">
        <ul className="rise grid gap-5 md:grid-cols-2">
          {SERVICES.map(({ name, description, icon: Icon }) => (
            <li key={name}>
              <section id={serviceId(name)} aria-labelledby={`${serviceId(name)}-title`} className="lux-card flex h-full gap-5 p-6 sm:p-7">
                <span className="icon-chip size-14">
                  <Icon aria-hidden="true" className="size-7" />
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
