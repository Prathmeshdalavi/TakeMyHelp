import Link from 'next/link';
import { AREAS_TEXT, FOOTER_LINKS } from '../../content/site';
import { ComingSoon } from '../ui/Badge';

export function Footer() {
  return (
    <footer className="bg-charcoal text-white">
      <div className="mx-auto grid max-w-6xl gap-8 px-4 py-12 sm:grid-cols-2 sm:px-6">
        <div>
          <p className="text-2xl font-extrabold tracking-tight">Takemyhelp</p>
          <p className="mt-2 text-white/75">Planned launch areas: {AREAS_TEXT}.</p>
          <p className="mt-4">
            <ComingSoon onDark />
          </p>
        </div>
        <nav aria-label="Footer" className="grid grid-cols-2 content-start gap-x-6 sm:justify-self-end">
          {FOOTER_LINKS.map((link) => (
            <Link key={link.href} href={link.href} className="flex min-h-11 items-center text-white/85 hover:text-white">
              {link.label}
            </Link>
          ))}
        </nav>
      </div>
      <p className="border-t border-white/10 px-4 py-5 text-center text-sm text-white/70">© Takemyhelp</p>
    </footer>
  );
}
