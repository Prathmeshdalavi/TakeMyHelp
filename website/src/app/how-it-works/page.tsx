import { PageHeader } from '../../components/ui/PageHeader';
import { Section } from '../../components/ui/Section';
import { Steps } from '../../components/ui/Steps';
import { CUSTOMER_STEPS, PARTNER_STEPS } from '../../content/site';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata(
  '/how-it-works',
  'How Maid Booking Will Work',
  'The planned Takemyhelp journey for households and for home-help professionals. Coming soon.',
);

export default function HowItWorksPage() {
  return (
    <>
      <PageHeader title="How it will work">These are planned journeys. Details may change before launch.</PageHeader>
      <Section id="customers" title="Booking home help">
        <div className="max-w-xl">
          <Steps title="For households" steps={CUSTOMER_STEPS} />
        </div>
      </Section>
      <Section id="workers" title="Registering and accepting work" tone="mist">
        <div className="max-w-xl">
          <Steps title="For home-help professionals" steps={PARTNER_STEPS} />
        </div>
      </Section>
    </>
  );
}
