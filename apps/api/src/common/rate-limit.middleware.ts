import type { NextFunction, Request, Response } from 'express';

/**
 * Small fixed-window limiter for the endpoints people guess against
 * (`/auth/login`, password reset). One instance per route, keyed by client IP.
 *
 * An in-process bucket is enough while the API runs as a single instance; move
 * to Redis when it scales out.
 */
export function rateLimit(options: { windowMs: number; max: number }): (
  req: Request,
  res: Response,
  next: NextFunction,
) => void {
  const buckets = new Map<string, { count: number; resetAt: number }>();

  return (req: Request, res: Response, next: NextFunction): void => {
    const now = Date.now();

    // Keep the map from growing forever behind proxies that rotate addresses.
    if (buckets.size > 5_000) {
      for (const [key, bucket] of buckets) if (bucket.resetAt <= now) buckets.delete(key);
    }

    const ip = req.ip ?? req.socket?.remoteAddress ?? 'unknown';
    const bucket = buckets.get(ip);

    if (!bucket || bucket.resetAt <= now) {
      buckets.set(ip, { count: 1, resetAt: now + options.windowMs });
      next();
      return;
    }

    bucket.count += 1;
    if (bucket.count > options.max) {
      const retryAfterSeconds = Math.max(1, Math.ceil((bucket.resetAt - now) / 1000));
      res.setHeader('Retry-After', String(retryAfterSeconds));
      res.status(429).json({
        error: {
          code: 'RATE_LIMITED',
          message: 'Too many attempts. Try again later.',
          messageAr: 'محاولات كثيرة. جرّب تاني بعد شوية.',
          details: { retryAfterSeconds },
        },
      });
      return;
    }

    next();
  };
}
