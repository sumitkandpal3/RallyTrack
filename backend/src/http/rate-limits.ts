import type { Request, RequestHandler } from 'express';
import { ipKeyGenerator, rateLimit } from 'express-rate-limit';
import { config } from '../config.ts';
import { normalizeIdentifier } from '../lib/identifier.ts';
import { ApiError } from './errors.ts';

const MINUTE = 60_000;
const ip = (req: Request) => ipKeyGenerator(req.ip ?? 'unknown');
const identifier = (req: Request) => normalizeIdentifier(String(req.body?.identifier ?? '')).slice(0, 60);

function limiter(options: {
  windowMs: number;
  limit: number;
  key: (req: Request) => string;
  failuresOnly?: boolean;
}): RequestHandler {
  return rateLimit({
    windowMs: options.windowMs,
    limit: options.limit,
    keyGenerator: options.key,
    skipSuccessfulRequests: options.failuresOnly ?? false,
    standardHeaders: 'draft-8',
    legacyHeaders: false,
    handler: (_req, _res, next) =>
      next(new ApiError(429, 'RATE_LIMITED', 'Too many attempts. Please wait and try again.')),
  });
}

/** Counters live in memory, which is right for the single API container this runs as. */
export function createRateLimits() {
  return {
    general: limiter({ windowMs: MINUTE, limit: config.RATE_LIMIT_PER_MINUTE, key: ip }),
    // Mobile networks put many people behind one IP, so the strict limit is per
    // person and IP, with looser ceilings on each alone.
    login: [
      limiter({ windowMs: 15 * MINUTE, limit: 8, failuresOnly: true, key: (r) => `${ip(r)}|${identifier(r)}` }),
      limiter({ windowMs: 15 * MINUTE, limit: 40, failuresOnly: true, key: identifier }),
      limiter({ windowMs: 15 * MINUTE, limit: 100, failuresOnly: true, key: ip }),
    ],
  };
}

export const uploadLimit = limiter({
  windowMs: 10 * MINUTE,
  limit: 100,
  key: (req) => req.res?.locals.user?.id ?? ip(req),
});
