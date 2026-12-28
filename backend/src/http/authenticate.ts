import type { Request } from 'express';
import jwt from 'jsonwebtoken';
import { config } from '../config.ts';
import { db } from '../db.ts';
import type { UserRole } from '../generated/prisma/enums.ts';
import { ApiError } from './errors.ts';

const ISSUER = 'rallytrack';

export interface AuthUser {
  id: string;
  name: string;
  username: string;
  mobile: string | null;
  role: UserRole;
  mandalId: string | null;
  mandal: { id: string; name: string; nameHi: string | null } | null;
  tokenVersion: number;
}

export function signAccessToken(user: { id: string; tokenVersion: number }): string {
  return jwt.sign({ tv: user.tokenVersion }, config.JWT_ACCESS_SECRET, {
    subject: user.id,
    issuer: ISSUER,
    algorithm: 'HS256',
    expiresIn: config.ACCESS_TOKEN_TTL_SECONDS,
  });
}

const unauthenticated = () => new ApiError(401, 'UNAUTHENTICATED', 'Please log in again.');

/**
 * Role, mandal and active state come from the database on every request, not from
 * the token, so deactivating or moving someone takes effect immediately.
 */
export async function authenticate(req: Request): Promise<AuthUser> {
  const [scheme, token] = (req.get('Authorization') ?? '').split(' ');
  if (scheme !== 'Bearer' || !token) throw unauthenticated();

  let payload: jwt.JwtPayload;
  try {
    payload = jwt.verify(token, config.JWT_ACCESS_SECRET, {
      algorithms: ['HS256'],
      issuer: ISSUER,
    }) as jwt.JwtPayload;
  } catch {
    throw unauthenticated();
  }

  const user = await db.user.findUnique({
    where: { id: payload.sub ?? '' },
    include: { mandal: { select: { id: true, name: true, nameHi: true } } },
  });
  if (!user?.isActive || user.tokenVersion !== payload.tv) throw unauthenticated();
  return user;
}
