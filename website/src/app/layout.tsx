import type { Metadata, Viewport } from 'next';
import localFont from 'next/font/local';
import type { ReactNode } from 'react';
import { Footer } from '../components/layout/Footer';
import { Header } from '../components/layout/Header';
import { SITE_URL } from '../content/site';
import './globals.css';

const figtree = localFont({ src: '../fonts/Figtree.ttf', variable: '--font-figtree', weight: '300 900', display: 'swap' });

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: 'Takemyhelp', template: '%s | Takemyhelp' },
  // No icon until a logo is approved; this stops the browser asking for a missing favicon.ico.
  icons: { icon: 'data:,' },
  // Not launched yet: keep it out of search results (see LAUNCH-BLOCKERS.md).
  robots: { index: false, follow: false },
};

export const viewport: Viewport = { themeColor: '#ffffff' };

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en-IN" className={figtree.variable} data-scroll-behavior="smooth">
      <body className="flex min-h-screen flex-col">
        <a href="#main" className="sr-only z-30 rounded-button bg-charcoal px-4 py-3 text-white focus:not-sr-only focus:fixed focus:left-3 focus:top-3">
          Skip to content
        </a>
        <Header />
        <main id="main" className="flex-1">
          {children}
        </main>
        <Footer />
      </body>
    </html>
  );
}
