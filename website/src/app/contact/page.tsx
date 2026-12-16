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
    <div className="aurora">
      <div className="page-enter mx-auto max-w-xl px-4 py-16 lg:py-24">
        <div>
          <span aria-hidden="true" className="accent-bar" />
          <h1 className="text-4xl font-extrabold tracking-tight sm:text-5xl">Contact us</h1>
          <p className="mt-3 text-lg text-charcoal/75">For customer enquiries and partner registration.</p>
        </div>
        <div className="lux-card mt-8 p-6 sm:p-8">
      {mode === 'off' ? (
        <p className="rounded-xl border-l-4 border-brand bg-mist p-5 text-lg font-semibold">
          Contact form is not available yet.
        </p>
      ) : (
        <ContactForm initialType={type === 'partner' ? 'partner' : 'customer'} />
      )}
        </div>
      </div>
    </div>
  );
}
