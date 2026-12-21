export type ContactMode = 'off' | 'local';

/**
 * Anything that is not an explicit, safe "local" is off. "local" never applies to a production
 * build, and "email" stays off until delivery is built and tested (see LAUNCH-BLOCKERS.md).
 */
export function contactMode(env: Record<string, string | undefined> = process.env): ContactMode {
  return env.CONTACT_DELIVERY === 'local' && env.NODE_ENV !== 'production' ? 'local' : 'off';
}
