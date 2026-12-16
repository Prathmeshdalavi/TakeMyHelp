import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it, vi } from 'vitest';

vi.mock('next/font/local', () => ({ default: () => ({ variable: '' }) }));
vi.mock('next/navigation', () => ({ usePathname: () => '/' }));

import HomePage from '../src/app/page';
import { Footer } from '../src/components/layout/Footer';
import { Header } from '../src/components/layout/Header';
import { COPY, FAQS, SERVICES } from '../src/content/site';

const page = renderToStaticMarkup(<HomePage />);
const all = renderToStaticMarkup(<Header />) + page + renderToStaticMarkup(<Footer />);
const text = all.replace(/<script[\s\S]*?<\/script>/g, '').replace(/<[^>]+>/g, ' ');

describe('home page content', () => {
  it('shows exactly the 11 approved services and no pet care', () => {
    expect(SERVICES).toHaveLength(11);
    for (const { name } of SERVICES) expect(page).toContain(name);
    expect(text).not.toMatch(/\bpets?\b/i);
  });

  it('uses the approved wording', () => {
    for (const line of [COPY.serviceDisclaimer, COPY.pricing, COPY.toBeAnnounced]) {
      expect(text).toContain(line);
    }
  });

  it('shows no Coming Soon tag', () => {
    expect(text).not.toMatch(/coming soon/i);
  });

  it('leaves no unfilled template placeholder', () => {
    expect(text).not.toMatch(/[$][{]|[$]M/);
  });

  it('shows no price, discount, rating or unapproved claim', () => {
    expect(text).not.toMatch(/₹|\brs\.?\s?\d|\binr\b|\d\s?%|\boffers?\b|\bdiscount/i);
    expect(text).not.toMatch(/★|\bratings?\b|\bverified\b|\bbackground check|\bpolice\b|\binsur|\bguaranteed safe|\btrusted\b/i);
    expect(text).not.toMatch(/\bbook now\b|\bavailable now\b|\bdownload now\b/i);
  });

  it('never presents an unapproved policy as an answer', () => {
    for (const { question, answer } of FAQS) {
      if (/cancel|refund|payment|long|verification|support|when/i.test(question)) expect(answer).toBe(COPY.toBeAnnounced);
    }
  });

  it('keeps the approved section order with no reviews or verification block', () => {
    const ids = [...page.matchAll(/<section[^>]*id="([\w-]+)"/g)].map((match) => match[1]);
    expect(ids.filter((id) => id !== 'partner')).toEqual(['services', 'how-it-works', 'why', 'safety', 'areas', 'app', 'faq']);
    expect(text).not.toMatch(/customer reviews|testimonial/i);
  });

  it('shows no phone number or email address', () => {
    expect(all).not.toMatch(/mailto:|tel:|@takemyhelp|\+91|\b\d{10}\b/);
  });
});
