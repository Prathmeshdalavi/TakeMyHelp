import type { Metadata } from 'next';

export function pageMetadata(path: string, title: string, description: string): Metadata {
  return {
    title,
    description,
    alternates: { canonical: path },
    openGraph: { title: `${title} | TakeMyHelp`, description, url: path, siteName: 'TakeMyHelp', locale: 'en_IN', type: 'website' },
  };
}
