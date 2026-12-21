import { existsSync } from 'node:fs';
import type { ReactElement } from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it, vi } from 'vitest';

vi.mock('next/font/local', () => ({ default: () => ({ variable: '' }) }));
vi.mock('next/navigation', () => ({ usePathname: () => '/' }));

import About from '../src/app/about/page';
import Partner from '../src/app/become-a-partner/page';
import Cancellation from '../src/app/cancellation-refund/page';
import Faq from '../src/app/faq/page';
import HowItWorks from '../src/app/how-it-works/page';
import NotFound from '../src/app/not-found';
import Home from '../src/app/page';
import Privacy from '../src/app/privacy/page';
import Safety from '../src/app/safety/page';
import Services from '../src/app/services/page';
import Terms from '../src/app/terms/page';
import WorkerTerms from '../src/app/worker-terms/page';
import { Footer } from '../src/components/layout/Footer';
import { Header } from '../src/components/layout/Header';
import { SERVICES, serviceId } from '../src/content/site';

const PAGES: Record<string, () => ReactElement> = {
  '/': Home,
  '/about': About,
  '/services': Services,
  '/how-it-works': HowItWorks,
  '/become-a-partner': Partner,
  '/safety': Safety,
  '/faq': Faq,
  '/privacy': Privacy,
  '/terms': Terms,
  '/cancellation-refund': Cancellation,
  '/worker-terms': WorkerTerms,
  '/404': NotFound,
};
const LEGAL = ['/privacy', '/terms', '/cancellation-refund', '/worker-terms'];

const html = Object.fromEntries(Object.entries(PAGES).map(([path, Page]) => [path, renderToStaticMarkup(<Page />)]));
const chrome = renderToStaticMarkup(<Header />) + renderToStaticMarkup(<Footer />);
const textOf = (markup: string) => markup.replace(/<script[\s\S]*?<\/script>/g, '').replace(/<[^>]+>/g, ' ');

describe.each(Object.keys(PAGES))('%s', (path) => {
  const text = textOf(html[path]);

  it('has exactly one h1', () => {
    expect(html[path].match(/<h1[\s>]/g)).toHaveLength(1);
  });

  it('makes no price, claim, contact or availability statement that is not approved', () => {
    expect(text).not.toMatch(/₹|\brs\.?\s?\d|\binr\b|\d\s?%|\bdiscount/i);
    expect(text).not.toMatch(/★|\bverified\b|\bbackground check|\bpolice\b|\binsur|\bemergency|\bbook now\b|\bavailable now\b/i);
    expect(text).not.toMatch(/\bpets?\b|testimonial|[$][{]/i);
    expect(html[path]).not.toMatch(/mailto:|tel:|@takemyhelp|\+91|\b\d{10}\b/);
  });
});

describe('drafts', () => {
  it.each(LEGAL)('%s is labelled and keeps the placeholders', (path) => {
    const text = textOf(html[path]);
    expect(text).toContain('Draft – pending legal review');
    expect(text).toContain('[Legal entity name – pending]');
    expect(text).toContain('[CIN/LLPIN – pending, if applicable]');
    expect(text).toContain('[GSTIN – pending, if applicable]');
    const sections = html[path].match(/<h2[\s>]/g)?.length ?? 0;
    expect(text.split('Draft – pending approval').length - 1).toBe(sections);
  });

  it('states no cancellation amount or deadline', () => {
    expect(textOf(html['/cancellation-refund'])).not.toMatch(/\d+\s?(h\b|hour|min|day)/i);
  });
});

describe('links', () => {
  const links = [...(chrome + Object.values(html).join('')).matchAll(/href="(\/[^"]*)"/g)].map((match) => match[1]);

  it('point only at pages that exist', () => {
    for (const link of links) {
      const [path] = link.split(/[?#]/);
      expect(existsSync(`src/app${path === '/' ? '' : path}/page.tsx`), link).toBe(true);
    }
  });

  it('point only at sections that exist', () => {
    for (const link of links.filter((l) => l.includes('#'))) {
      const [path, id] = link.split('#');
      expect(html[path], link).toContain(`id="${id}"`);
    }
  });

  it('give every service a Learn More target', () => {
    for (const { name } of SERVICES) expect(links).toContain(`/services#${serviceId(name)}`);
  });
});
