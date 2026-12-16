import Link from 'next/link';
import { AREAS_TEXT, FOOTER_LINKS } from '../../content/site';

export function Footer() {
  return (
    <footer className="aurora-dark">
      <div aria-hidden="true" className="h-px bg-gradient-to-r from-transparent via-brand to-transparent" />
      <div className="mx-auto grid max-w-6xl gap-10 px-4 py-16 sm:grid-cols-2 sm:px-6">
        <div>
          <p className="text-4xl font-extrabold tracking-tight">Takemyhelp</p>
          <p className="mt-2 text-white/75">Planned launch areas: {AREAS_TEXT}.</p>
        </div>
        <nav aria-label="Footer" className="grid grid-cols-2 content-start gap-x-6 sm:justify-self-end">
          {FOOTER_LINKS.map((link) => (
            <Link key={link.href} href={link.href} className="flex min-h-11 items-center text-white/85 transition duration-300 hover:text-white motion-safe:hover:translate-x-1">
              {link.label}
            </Link>
          ))}
        </nav>
      </div>
      <p className="border-t border-white/10 px-4 py-5 text-center text-sm text-white/70">© Takemyhelp</p>
    </footer>
  );
}
