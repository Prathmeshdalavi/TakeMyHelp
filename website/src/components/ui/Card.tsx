import type { LucideIcon } from 'lucide-react';
import Link from 'next/link';
import type { ReactNode } from 'react';

/** Icon beside the text on phones, above it from the sm breakpoint, so long lists stay short. */
export function IconCard({
  icon: Icon,
  title,
  href,
  children,
}: {
  icon: LucideIcon;
  title: string;
  href?: string;
  children: ReactNode;
}) {
  return (
    <div className="flex h-full gap-4 rounded-card border border-charcoal/10 bg-white p-5 text-charcoal shadow-card sm:block">
      <span className="flex size-11 shrink-0 items-center justify-center rounded-button bg-brand/10">
        <Icon aria-hidden="true" className="size-6 text-brand-button" />
      </span>
      <div>
        <h3 className="text-lg font-semibold sm:mt-4">{title}</h3>
        <p className="mt-1 text-charcoal/75">{children}</p>
        {href && (
          <Link href={href} className="mt-2 inline-flex min-h-11 items-center font-semibold text-brand-button underline underline-offset-4">
            Learn More<span className="sr-only"> about {title}</span>
          </Link>
        )}
      </div>
    </div>
  );
}
