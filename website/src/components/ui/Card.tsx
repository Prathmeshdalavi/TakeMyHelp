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
    <div className="lux-card flex h-full gap-4 p-5 sm:block sm:p-6">
      <span className="icon-chip size-12">
        <Icon aria-hidden="true" className="size-6" />
      </span>
      <div>
        <h3 className="text-lg font-semibold sm:mt-4">{title}</h3>
        <p className="mt-1 opacity-80">{children}</p>
        {href && (
          <Link href={href} className="mt-2 inline-flex min-h-11 items-center font-semibold text-brand-button underline decoration-brand/40 underline-offset-4 hover:decoration-brand-button">
            Learn More<span className="sr-only"> about {title}</span>
          </Link>
        )}
      </div>
    </div>
  );
}
