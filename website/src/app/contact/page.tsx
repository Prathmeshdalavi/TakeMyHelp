import { ContactForm } from '../../components/ContactForm';
import { contactMode } from '../../lib/contact/mode';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata('/contact', 'Contact', 'Customer and partner registration enquiries for Takemyhelp.');

// The mode is read on every request, never baked into the build.
export const dynamic = 'force-dynamic';

export default async function ContactPage({
  searchParams,
}: {
  searchParams: Promise<{ type?: string | string[] }>;
}) {
  const { type } = await searchParams;
  const mode = contactMode();

  return (
    <div className="mx-auto max-w-xl px-4 py-12">
      <h1 className="text-3xl font-bold">Contact us</h1>
      <p className="mt-2">For customer enquiries and partner registration.</p>
      {mode === 'off' ? (
        <p className="mt-8 rounded-xl border-l-4 border-brand bg-mist p-6 text-lg font-semibold">
          Contact form is not available yet.
        </p>
      ) : (
        <ContactForm initialType={type === 'partner' ? 'partner' : 'customer'} />
      )}
    </div>
  );
}
