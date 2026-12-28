import { randomUUID } from 'node:crypto';
import sharp from 'sharp';
import request, { type Test } from 'supertest';
import { createApp } from '../../src/app.ts';
import { db } from '../../src/db.ts';
import { hashPassword } from '../../src/lib/password.ts';
import { prepareStorage } from '../../src/lib/storage.ts';

export const PASSWORD = 'correct horse 42';
export const app = createApp().listen(0);
await prepareStorage();
const passwordHash = await hashPassword(PASSWORD);

export interface Session {
  id: string;
  token: string;
  refreshToken: string;
  username: string;
  mandalId: string;
}

let sequence = 0;
export const unique = (prefix: string) => `${prefix}${++sequence}`;

export async function logIn(username: string): Promise<Session> {
  const res = await request(app).post('/api/v1/auth/login').send({ identifier: username, password: PASSWORD });
  if (res.status !== 200) throw new Error(`Login failed: ${res.text}`);
  const { accessToken, refreshToken, user } = res.body.data;
  return { id: user.id, token: accessToken, refreshToken, username, mandalId: user.mandal?.id ?? '' };
}

export async function admin(): Promise<Session> {
  const username = unique('admin');
  await db.user.create({ data: { name: 'Leader', username, passwordHash, role: 'ADMIN' } });
  return logIn(username);
}

export async function president(): Promise<Session> {
  const mandal = await db.mandal.create({ data: { name: unique('Mandal ') } });
  const username = unique('president');
  await db.user.create({
    data: { name: `Name of ${username}`, username, passwordHash, role: 'MANDAL_PRESIDENT', mandalId: mandal.id },
  });
  return logIn(username);
}

export async function campaign(
  people: Session[],
  status: 'UPCOMING' | 'ACTIVE' | 'COMPLETED' = 'ACTIVE',
): Promise<string> {
  const { id } = await db.campaign.create({
    data: {
      name: unique('Campaign '),
      date: new Date('2027-01-15'),
      venue: 'Ground',
      status,
      mandals: { create: people.map((p) => ({ mandalId: p.mandalId })) },
    },
  });
  return id;
}

export const as = (session: Session | null) => {
  const send = (method: 'get' | 'post' | 'patch' | 'delete') => (path: string): Test => {
    const test = request(app)[method](`/api/v1${path}`);
    return session ? test.set('Authorization', `Bearer ${session.token}`) : test;
  };
  return { get: send('get'), post: send('post'), patch: send('patch'), delete: send('delete') };
};

/** Random noise, so every photograph has different content. */
export const photo = (width = 800, height = 600) =>
  sharp({ create: { width, height, channels: 3, background: '#888', noise: { type: 'gaussian', mean: 128, sigma: 30 } } })
    .jpeg()
    .toBuffer();

export const ago = (minutes: number) => new Date(Date.now() - minutes * 60_000).toISOString();

/** Capture details of an ordinary photograph: just taken, with a good GPS reading. */
export const capture = (changes: Record<string, string | undefined> = {}): Record<string, string> => {
  const fields = {
    capturedAt: ago(1),
    latitude: '29.2183',
    longitude: '79.5130',
    accuracy: '8.5',
    locatedAt: ago(1),
    mocked: 'false',
    ...changes,
  };
  return Object.fromEntries(Object.entries(fields).filter((f): f is [string, string] => f[1] !== undefined));
};
export const NO_LOCATION = {
  latitude: undefined,
  longitude: undefined,
  accuracy: undefined,
  locatedAt: undefined,
  mocked: undefined,
};

export const upload = (
  who: Session,
  campaignId: string,
  data: Buffer,
  key: string = randomUUID(),
  fields: Record<string, string> = capture(),
) =>
  as(who)
    .post(`/campaigns/${campaignId}/images`)
    .set('Idempotency-Key', key)
    .field(fields)
    .attach('photo', data, { filename: 'a.jpg', contentType: 'image/jpeg' });

export async function uploaded(
  who: Session,
  campaignId: string,
  changes: Record<string, string | undefined> = {},
): Promise<string> {
  const res = await upload(who, campaignId, await photo(), randomUUID(), capture(changes));
  if (res.status !== 201) throw new Error(`Upload failed: ${res.text}`);
  return res.body.data.id;
}

export async function typeId(code = 'BOLERO'): Promise<string> {
  return (await db.vehicleType.findUniqueOrThrow({ where: { code } })).id;
}

interface EntryOptions {
  key?: string;
  type?: string;
  passengers?: number;
  imageId?: string;
  remarks?: string;
}

export async function submit(who: Session, campaignId: string, number: string, o: EntryOptions = {}) {
  return as(who)
    .post('/submissions')
    .set('Idempotency-Key', o.key ?? randomUUID())
    .send({
      campaignId,
      imageId: o.imageId ?? (await uploaded(who, campaignId)),
      registrationNumber: number,
      vehicleTypeId: await typeId(o.type),
      reportedPassengers: o.passengers,
      remarks: o.remarks,
    });
}

export async function submitted(who: Session, campaignId: string, number: string, o: EntryOptions = {}) {
  const res = await submit(who, campaignId, number, o);
  if (res.status !== 201) throw new Error(`Submission failed: ${res.text}`);
  return res.body.data as { id: string; version: number; status: string; flags: string[]; photo: { id: string } };
}

type Action = 'approve' | 'reject' | 'request-correction';
export const decide = (who: Session, entry: { id: string; version: number }, action: Action, note?: string) =>
  as(who)
    .post(`/submissions/${entry.id}/${action}`)
    .send({ version: entry.version, note: note ?? (action === 'approve' ? undefined : 'Reason') });
