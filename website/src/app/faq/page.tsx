import { Accordion } from '../../components/ui/Accordion';
import { PageHeader } from '../../components/ui/PageHeader';
import { FAQS } from '../../content/site';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata(
  '/faq',
  'Frequently Asked Questions',
  'Questions about maid booking, services, areas, pricing and partner registration at Takemyhelp. Coming soon.',
);

export default function FaqPage() {
  return (
    <>
      <PageHeader title="Frequently asked questions" />
      <div className="mx-auto max-w-3xl px-4 py-12 sm:px-6">
        <Accordion items={FAQS} />
      </div>
    </>
  );
}
