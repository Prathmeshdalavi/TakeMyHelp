/**
 * In-memory fixed window. It only protects a single server process and the client key comes from a
 * header a caller can forge, so hosting must add its own limit before launch.
 */
export function createRateLimiter({ perKey, total, windowMs }: { perKey: number; total: number; windowMs: number }) {
  const counts = new Map<string, number>();
  let all = 0;
  let windowStart = 0;

  return function allow(key: string, now = Date.now()): boolean {
    if (now - windowStart >= windowMs) {
      counts.clear();
      all = 0;
      windowStart = now;
    }
    const used = counts.get(key) ?? 0;
    if (used >= perKey || all >= total) return false;
    counts.set(key, used + 1);
    all += 1;
    return true;
  };
}
