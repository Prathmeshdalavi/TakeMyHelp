import type { Metadata } from 'next';
import { ButtonLink } from '../components/ui/ButtonLink';

export const metadata: Metadata = { title: 'Page not found' };

export default function NotFound() {
  return (
    <div className="aurora">
      <div className="page-enter mx-auto max-w-xl px-4 py-28 text-center sm:px-6">
      <p className="text-gradient text-8xl font-extrabold">404</p>
      <h1 className="mt-4 text-3xl font-bold">Page not found</h1>
      <p className="mt-3 text-charcoal/75">The page you are looking for does not exist or has moved.</p>
      <div className="mt-8 flex flex-col justify-center gap-3 sm:flex-row">
        <ButtonLink href="/">Go to Home</ButtonLink>
        <ButtonLink href="/services" variant="secondary">
          See planned services
        </ButtonLink>
      </div>
      </div>
    </div>
  );
}
