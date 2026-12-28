import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { z } from 'zod';
import { config } from '../config.ts';
import { db, type Tx } from '../db.ts';
import { UserRole } from '../generated/prisma/enums.ts';
import { type AuthUser, signAccessToken } from '../http/authenticate.ts';
import { ApiError, invalid } from '../http/errors.ts';
import { createRateLimits } from '../http/rate-limits.ts';
import { route } from '../http/route.ts';
import { namedHi, text } from '../http/schemas.ts';
import { normalizeIdentifier } from '../lib/identifier.ts';
import { hashPassword, passwordSchema, verifyPassword } from '../lib/password.ts';

/**
 * A refresh whose reply was lost on a weak connection is retried with the old
 * token. Within this window that is honoured instead of treated as theft.
 */
const REFRESH_RETRY_GRACE_MS = 60_000;

const userView = z.object({
  id: z.uuid(),
  name: z.string(),
  username: z.string(),
  mobile: z.string().nullable(),
  role: z.enum(UserRole),
  mandal: namedHi.nullable(),
});
const sessionView = z.object({
  accessToken: z.string(),
  expiresIn: z.number().int(),
  refreshToken: z.string(),
  user: userView,
});

const toUserView = (u: Omit<AuthUser, 'mandalId' | 'tokenVersion'>) => ({
  id: u.id,
  name: u.name,
  username: u.username,
  mobile: u.mobile,
  role: u.role,
  mandal: u.mandal && { id: u.mandal.id, name: u.mandal.name, nameHi: u.mandal.nameHi },
});

const hashToken = (token: string) => createHash('sha256').update(token).digest('hex');

async function issueSession(tx: Tx, user: AuthUser, familyId: string) {
  const refreshToken = randomBytes(48).toString('base64url');
  const { id } = await tx.refreshToken.create({
    data: {
      userId: user.id,
      familyId,
      tokenHash: hashToken(refreshToken),
      expiresAt: new Date(Date.now() + config.REFRESH_TOKEN_TTL_DAYS * 86_400_000),
    },
  });
  return {
    id,
    session: {
      accessToken: signAccessToken(user),
      expiresIn: config.ACCESS_TOKEN_TTL_SECONDS,
      refreshToken,
      user: toUserView(user),
    },
  };
}

const revokeFamily = (tx: Tx, familyId: string) =>
  tx.refreshToken.updateMany({ where: { familyId, revokedAt: null }, data: { revokedAt: new Date() } });

/** Ends every session: refresh tokens are revoked and access tokens stop matching. */
export async function endAllSessions(tx: Tx, userId: string): Promise<void> {
  await tx.refreshToken.updateMany({ where: { userId, revokedAt: null }, data: { revokedAt: new Date() } });
  await tx.user.update({ where: { id: userId }, data: { tokenVersion: { increment: 1 } } });
}

const withMandal = { mandal: { select: { id: true, name: true, nameHi: true } } } as const;

async function rotate(refreshToken: string) {
  return db.$transaction(async (tx) => {
    const tokenHash = hashToken(refreshToken);
    await tx.$queryRaw`SELECT id FROM refresh_tokens WHERE token_hash = ${tokenHash} FOR UPDATE`;
    const token = await tx.refreshToken.findUnique({
      where: { tokenHash },
      include: { user: { include: withMandal } },
    });
    if (!token || token.expiresAt < new Date() || !token.user.isActive) return null;

    if (token.revokedAt) {
      const replacement =
        token.replacedById && Date.now() - token.revokedAt.getTime() < REFRESH_RETRY_GRACE_MS
          ? await tx.refreshToken.findUnique({ where: { id: token.replacedById } })
          : null;
      if (!replacement || replacement.revokedAt) {
        // An already used token came back: assume it was stolen.
        await revokeFamily(tx, token.familyId);
        return null;
      }
      await tx.refreshToken.update({ where: { id: replacement.id }, data: { revokedAt: new Date() } });
    }

    const { id, session } = await issueSession(tx, token.user, token.familyId);
    await tx.refreshToken.update({
      where: { id: token.id },
      data: { revokedAt: token.revokedAt ?? new Date(), replacedById: id },
    });
    return session;
  });
}

const tokenBody = z.object({ refreshToken: z.string().min(20).max(200) });

export const authRoutes = (limits: ReturnType<typeof createRateLimits>) => [
  route({
    method: 'post',
    path: '/auth/login',
    tag: 'Authentication',
    summary: 'Log in with a username or mobile number',
    access: 'PUBLIC',
    middleware: limits.login,
    body: z.object({ identifier: text(60), password: z.string().min(1).max(128) }),
    response: sessionView,
    handler: async ({ body }) => {
      const identifier = normalizeIdentifier(body.identifier);
      const user = await db.user.findFirst({
        where: { OR: [{ username: identifier }, { mobile: identifier }] },
        include: withMandal,
      });
      const matches = await verifyPassword(user?.passwordHash, body.password);
      if (!user || !matches) {
        throw new ApiError(401, 'INVALID_CREDENTIALS', 'The username or password is not correct.');
      }
      if (!user.isActive) {
        throw new ApiError(403, 'ACCOUNT_DISABLED', 'This account is not active. Contact the administrator.');
      }
      return (await issueSession(db, user, randomUUID())).session;
    },
  }),
  route({
    method: 'post',
    path: '/auth/refresh',
    tag: 'Authentication',
    summary: 'Exchange a refresh token for a new session',
    access: 'PUBLIC',
    body: tokenBody,
    response: sessionView,
    handler: async ({ body }) => {
      const session = await rotate(body.refreshToken);
      if (!session) throw new ApiError(401, 'SESSION_EXPIRED', 'Your session has ended. Please log in again.');
      return session;
    },
  }),
  route({
    method: 'post',
    path: '/auth/logout',
    tag: 'Authentication',
    summary: 'End this session',
    access: 'PUBLIC',
    body: tokenBody,
    handler: async ({ body }) => {
      const token = await db.refreshToken.findUnique({ where: { tokenHash: hashToken(body.refreshToken) } });
      if (token) await revokeFamily(db, token.familyId);
    },
  }),
  route({
    method: 'get',
    path: '/me',
    tag: 'Profile',
    summary: 'The signed-in user',
    access: 'ANY',
    response: userView,
    handler: async ({ user }) => toUserView(user),
  }),
  route({
    method: 'post',
    path: '/me/password',
    tag: 'Profile',
    summary: 'Change your own password; every other session ends',
    access: 'ANY',
    body: z.object({ currentPassword: z.string().min(1).max(128), newPassword: passwordSchema }),
    response: sessionView,
    handler: async ({ user, body }) => {
      const { passwordHash } = await db.user.findUniqueOrThrow({ where: { id: user.id } });
      if (!(await verifyPassword(passwordHash, body.currentPassword))) {
        throw invalid('currentPassword', 'WRONG_PASSWORD', 'The current password is not correct.');
      }
      const newHash = await hashPassword(body.newPassword);
      return db.$transaction(async (tx) => {
        await endAllSessions(tx, user.id);
        const updated = await tx.user.update({
          where: { id: user.id },
          data: { passwordHash: newHash },
          include: withMandal,
        });
        return (await issueSession(tx, updated, randomUUID())).session;
      });
    },
  }),
];
