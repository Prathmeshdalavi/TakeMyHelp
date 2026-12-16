'use client';

import { Menu, X } from 'lucide-react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useRef, useState } from 'react';
import { NAV_LINKS } from '../../content/site';
import { ButtonLink } from '../ui/ButtonLink';

export function Header() {
  const [open, setOpen] = useState(false);
  const toggle = useRef<HTMLButtonElement>(null);
  const path = usePathname();
  const current = (href: string) => (path === href ? 'page' : undefined);

  useEffect(() => {
    if (!open) return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key !== 'Escape') return;
      setOpen(false);
      toggle.current?.focus();
    };
    document.addEventListener('keydown', onKey);
    return () => document.removeEventListener('keydown', onKey);
  }, [open]);

  const close = () => setOpen(false);

  return (
    <header className="sticky top-0 z-20 border-b border-charcoal/10 bg-white/85 shadow-[0_8px_24px_-20px_rgb(31_32_36/0.5)] backdrop-blur-md">
      <span aria-hidden="true" className="scroll-progress" />
      <div className="mx-auto flex h-16 max-w-6xl items-center justify-between gap-4 px-4 sm:px-6">
        <Link href="/" onClick={close} className="text-2xl font-extrabold tracking-tight">
          Takemyhelp
        </Link>

        <nav aria-label="Main" className="hidden items-center gap-6 lg:flex">
          {NAV_LINKS.map((link) => (
            <Link key={link.href} href={link.href} aria-current={current(link.href)} className="nav-link py-2 font-medium transition-colors hover:text-brand-button aria-[current=page]:text-brand-button">
              {link.label}
            </Link>
          ))}
          <ButtonLink href="/#app">Book Home Help</ButtonLink>
        </nav>

        <button
          ref={toggle}
          type="button"
          aria-expanded={open}
          aria-controls="mobile-menu"
          aria-label={open ? 'Close menu' : 'Open menu'}
          onClick={() => setOpen(!open)}
          className="-mr-2 flex size-12 items-center justify-center lg:hidden"
        >
          {open ? <X aria-hidden="true" /> : <Menu aria-hidden="true" />}
        </button>
      </div>

      <nav id="mobile-menu" aria-label="Mobile" hidden={!open} className="border-t border-charcoal/10 px-4 pb-5 sm:px-6 lg:hidden">
        {NAV_LINKS.map((link) => (
          <Link key={link.href} href={link.href} onClick={close} aria-current={current(link.href)} className="flex min-h-12 items-center font-medium aria-[current=page]:text-brand-button">
            {link.label}
          </Link>
        ))}
        <ButtonLink href="/#app" onClick={close} className="mt-2 w-full">
          Book Home Help
        </ButtonLink>
      </nav>
    </header>
  );
}
