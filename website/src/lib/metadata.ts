import type { Metadata } from 'next';

export function pageMetadata(path: string, title: string, description: string): Metadata {
  return {
    title,
    description,
    alternates: { canonical: path },
    openGraph: { title: `${title} | Takemyhelp`, description, url: path, siteName: 'Takemyhelp', locale: 'en_IN', type: 'website' },
  };
}
