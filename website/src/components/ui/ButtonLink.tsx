import Link from 'next/link';
import type { ComponentProps } from 'react';

const styles = {
  primary: 'bg-brand-button text-white hover:brightness-110',
  secondary: 'border border-charcoal/25 bg-white text-charcoal hover:border-charcoal',
};

export function ButtonLink({
  variant = 'primary',
  className = '',
  ...props
}: ComponentProps<typeof Link> & { variant?: keyof typeof styles }) {
  return (
    <Link
      {...props}
      className={`inline-flex min-h-12 items-center justify-center gap-2 rounded-button px-6 font-semibold transition ${styles[variant]} ${className}`}
    />
  );
}
