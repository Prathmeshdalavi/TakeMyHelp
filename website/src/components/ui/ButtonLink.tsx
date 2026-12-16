import Link from 'next/link';
import type { ComponentProps } from 'react';

const styles = {
  primary: 'btn-primary',
  secondary: 'border border-charcoal/20 bg-white text-charcoal shadow-card hover:border-brand-button hover:text-brand-button',
};

export function ButtonLink({
  variant = 'primary',
  className = '',
  ...props
}: ComponentProps<typeof Link> & { variant?: keyof typeof styles }) {
  return (
    <Link
      {...props}
      className={`inline-flex min-h-12 items-center justify-center gap-2 rounded-button px-6 font-semibold transition duration-300 motion-safe:hover:-translate-y-0.5 ${styles[variant]} ${className}`}
    />
  );
}
