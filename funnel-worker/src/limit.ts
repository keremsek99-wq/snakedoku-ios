/** Best-effort fixed window. State lives only in this isolate; nothing is written down. */
export class WindowLimiter {
  private buckets = new Map<string, { n: number; reset: number }>();
  private readonly limit: number;
  private readonly windowMs: number;

  constructor(limit: number, windowMs: number) {
    this.limit = limit;
    this.windowMs = windowMs;
  }

  allow(key: string, now: number): boolean {
    const current = this.buckets.get(key);
    if (!current || now >= current.reset) {
      this.buckets.set(key, { n: 1, reset: now + this.windowMs });
      if (this.buckets.size > 5000) this.prune(now);
      return true;
    }
    if (current.n >= this.limit) return false;
    current.n += 1;
    return true;
  }

  private prune(now: number): void {
    for (const [key, bucket] of this.buckets) {
      if (now >= bucket.reset) this.buckets.delete(key);
    }
  }
}
