import jwt from 'jsonwebtoken';
import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { db } from '../src/db.ts';
import { admin, app, as, logIn, PASSWORD, president } from './support/world.ts';

const refresh = (refreshToken: string) => request(app).post('/api/v1/auth/refresh').send({ refreshToken });
const login = (identifier: string, password: string) =>
  request(app).post('/api/v1/auth/login').send({ identifier, password });
const ageRotations = (userId: string) =>
  db.refreshToken.updateMany({
    where: { userId, revokedAt: { not: null } },
    data: { revokedAt: new Date(Date.now() - 120_000) },
  });

describe('login', () => {
  it('accepts a username in any case, or a mobile number', async () => {
    const p = await president();
    await db.user.update({ where: { id: p.id }, data: { mobile: '9876543210' } });
    expect((await login(p.username.toUpperCase(), PASSWORD)).status).toBe(200);
    const res = await login('+91 98765 43210', PASSWORD);
    expect(res.body.data.user).toMatchObject({ id: p.id, role: 'MANDAL_PRESIDENT' });
    expect(res.text).not.toContain('argon2');
  });

  it('answers the same for a wrong password and an unknown user', async () => {
    const p = await president();
    const [wrong, unknown] = await Promise.all([login(p.username, 'nope-nope'), login('nobody', 'nope-nope')]);
    expect([wrong.status, unknown.status]).toEqual([401, 401]);
    expect(wrong.body.error.message).toBe(unknown.body.error.message);
  });

  it('limits repeated wrong passwords without locking other people out', async () => {
    const [target, other] = [await president(), await president()];
    for (let i = 0; i < 8; i++) expect((await login(target.username, 'wrong-pass')).status).toBe(401);
    const blocked = await login(target.username, PASSWORD);
    expect(blocked.status).toBe(429);
    expect(blocked.body.error.code).toBe('RATE_LIMITED');
    expect((await login(other.username, PASSWORD)).status).toBe(200);
  });

  it('stores Argon2id hashes', async () => {
    const boss = await admin();
    const mandal = await db.mandal.create({ data: { name: 'Hash check' } });
    await as(boss)
      .post('/users')
      .send({ name: 'P', username: 'hashcheck', password: 'long enough', mandalId: mandal.id })
      .expect(201);
    const { passwordHash } = await db.user.findUniqueOrThrow({ where: { username: 'hashcheck' } });
    expect(passwordHash).toMatch(/^\$argon2id\$/);
  });
});

describe('sessions', () => {
  it('rotates refresh tokens and stores only their hash', async () => {
    const p = await president();
    const res = await refresh(p.refreshToken).expect(200);
    expect(res.body.data.refreshToken).not.toBe(p.refreshToken);
    expect(await db.refreshToken.count({ where: { tokenHash: p.refreshToken } })).toBe(0);
  });

  it('allows a retry when the reply to a refresh was lost', async () => {
    const p = await president();
    const lost = await refresh(p.refreshToken).expect(200);
    const retry = await refresh(p.refreshToken).expect(200);
    await refresh(retry.body.data.refreshToken).expect(200);
    // The token from the lost reply is dead.
    await refresh(lost.body.data.refreshToken).expect(401);
  });

  it('ends the whole session when an old token is replayed', async () => {
    const p = await president();
    const next = await refresh(p.refreshToken).expect(200);
    await ageRotations(p.id);
    await refresh(p.refreshToken).expect(401);
    await refresh(next.body.data.refreshToken).expect(401);
  });

  it('gives simultaneous refreshes one surviving session at most', async () => {
    const p = await president();
    await Promise.all(Array.from({ length: 6 }, () => refresh(p.refreshToken)));
    expect(await db.refreshToken.count({ where: { userId: p.id, revokedAt: null } })).toBeLessThanOrEqual(1);
  });

  it('logs out', async () => {
    const p = await president();
    await request(app).post('/api/v1/auth/logout').send({ refreshToken: p.refreshToken }).expect(200);
    await refresh(p.refreshToken).expect(401);
  });

  it('refuses forged, unsigned and expired access tokens', async () => {
    const p = await president();
    const claims = { sub: p.id, tv: 0, iss: 'rallytrack' };
    const secret = process.env.JWT_ACCESS_SECRET as string;
    const tokens = [
      jwt.sign(claims, 'another-secret-another-secret-123'),
      jwt.sign(claims, null, { algorithm: 'none' }),
      jwt.sign({ ...claims, exp: 1 }, secret),
      jwt.sign({ ...claims, iss: 'someone-else' }, secret),
    ];
    for (const token of tokens) await as({ ...p, token }).get('/me').expect(401);
    await as({ ...p, token: jwt.sign(claims, secret) }).get('/me').expect(200);
    await as(null).get('/me').expect(401);
  });
});

describe('account control', () => {
  it('cuts off a deactivated account at once', async () => {
    const [boss, p] = [await admin(), await president()];
    await as(boss).patch(`/users/${p.id}`).send({ isActive: false }).expect(200);
    await as(p).get('/me').expect(401);
    await refresh(p.refreshToken).expect(401);
    expect((await login(p.username, PASSWORD)).body.error.code).toBe('ACCOUNT_DISABLED');
  });

  it('lets the administrator reset a password, ending old sessions', async () => {
    const [boss, p] = [await admin(), await president()];
    await as(boss).post(`/users/${p.id}/reset-password`).send({ password: 'brand new pass' }).expect(200);
    await as(p).get('/me').expect(401);
    await login(p.username, PASSWORD).expect(401);
    await login(p.username, 'brand new pass').expect(200);
  });

  it('never lets the app touch administrator accounts', async () => {
    const [boss, target] = [await admin(), await admin()];
    await as(boss).post(`/users/${target.id}/reset-password`).send({ password: 'brand new pass' }).expect(404);
    await as(boss).patch(`/users/${target.id}`).send({ isActive: false }).expect(404);
  });

  it('changes your own password and keeps only the new session', async () => {
    const p = await president();
    const other = await logIn(p.username);
    const change = (currentPassword: string) =>
      as(p).post('/me/password').send({ currentPassword, newPassword: 'my new password' });
    expect((await change('not right')).body.error.code).toBe('WRONG_PASSWORD');
    const res = await change(PASSWORD).expect(200);
    await as(other).get('/me').expect(401);
    await as({ ...p, token: res.body.data.accessToken }).get('/me').expect(200);
  });
});
