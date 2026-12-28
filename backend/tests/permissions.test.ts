import { randomUUID } from 'node:crypto';
import { beforeAll, describe, expect, it } from 'vitest';
import { db } from '../src/db.ts';
import { admin, as, campaign, member, type Session, submit, submitted, upload, photo } from './support/world.ts';

let boss: Session;
let a: Session;
let b: Session;
let shared: string;

beforeAll(async () => {
  boss = await admin();
  a = await member();
  b = await member();
  shared = await campaign([a, b]);
});

describe('role permissions', () => {
  it('protects every documented endpoint', async () => {
    const { body } = await as(null).get('/openapi.json').expect(200);
    let checked = 0;
    for (const [path, operations] of Object.entries<Record<string, { security: unknown[]; description: string }>>(
      body.paths,
    )) {
      const url = path.replace('{id}', randomUUID());
      for (const [method, operation] of Object.entries(operations)) {
        if (operation.security.length === 0) continue;
        const call = method as 'get' | 'post' | 'patch' | 'delete';
        expect((await as(null)[call](url)).status, `${method} ${path} without login`).toBe(401);
        if (operation.description.includes('administrator')) {
          expect((await as(a)[call](url)).status, `${method} ${path} as member`).toBe(403);
        }
        if (operation.description.includes('mandal member')) {
          expect((await as(boss)[call](url)).status, `${method} ${path} as admin`).toBe(403);
        }
        checked++;
      }
    }
    expect(checked).toBeGreaterThan(20);
    const open = Object.entries<Record<string, { security: unknown[] }>>(body.paths).flatMap(([path, ops]) =>
      Object.values(ops).filter((o) => o.security.length === 0).map(() => path),
    );
    expect(open.sort()).toEqual(['/auth/login', '/auth/logout', '/auth/refresh']);
  });

  it("hides one mandal's entries from another", async () => {
    const entry = await submitted(a, shared, 'UK04PA0001');
    await as(b).get(`/submissions/${entry.id}`).expect(404);
    await as(b).patch(`/submissions/${entry.id}`).send({ version: 1, remarks: 'x' }).expect(404);
    const list = await as(b).get(`/submissions?mandalId=${a.mandalId}`).expect(200);
    expect(list.body.meta.total).toBe(0);
    expect((await as(a).get('/submissions').expect(200)).body.meta.total).toBe(1);
  });

  it('hides entries from other members of the same mandal', async () => {
    const two = await member(a.mandalId);
    const id = await campaign([a, two]);
    const entry = await submitted(two, id, 'UK04PA0009');
    await as(a).get(`/submissions/${entry.id}`).expect(404);
    await as(a).patch(`/submissions/${entry.id}`).send({ version: 1, remarks: 'x' }).expect(404);
    expect((await as(a).get(`/submissions?campaignId=${id}`).expect(200)).body.meta.total).toBe(0);
  });

  it('tells a member about a duplicate without revealing whose it is', async () => {
    await submitted(a, shared, 'UK04PA0002');
    const res = await submit(b, shared, 'UK04PA0002');
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('VEHICLE_ALREADY_REGISTERED');
    expect(res.body.error.details).toBeUndefined();
    expect(res.text).not.toContain(a.mandalId);
  });

  it('keeps old entries from someone who moved to another mandal', async () => {
    const mover = await member();
    const id = await campaign([mover]);
    const entry = await submitted(mover, id, 'UK04PA0003');
    const mandal = await db.mandal.create({ data: { name: 'Destination' } });
    await as(boss).patch(`/users/${mover.id}`).send({ mandalId: mandal.id }).expect(200);
    await as(mover).get(`/submissions/${entry.id}`).expect(404);
    expect((await submit(mover, id, 'UK04PA0004', { imageId: randomUUID() })).status).toBe(409);
  });
});

describe('campaign isolation', () => {
  it('accepts entries only for active campaigns of the mandal', async () => {
    const image = await photo();
    for (const id of [
      await campaign([b]),
      await campaign([a], 'UPCOMING'),
      await campaign([a], 'COMPLETED'),
      randomUUID(),
    ]) {
      expect((await upload(a, id, image)).body.error.code).toBe('CAMPAIGN_NOT_OPEN');
      const res = await submit(a, id, 'UK04PB0001', { imageId: randomUUID() });
      expect(res.body.error.code).toBe('CAMPAIGN_NOT_OPEN');
    }
  });

  it('shows members only their active campaigns, without other mandals or totals', async () => {
    const p = await member();
    const id = await campaign([p]);
    await campaign([p], 'COMPLETED');
    await campaign([b]);
    const { body } = await as(p).get('/campaigns').expect(200);
    expect(body.data.map((c: { id: string }) => c.id)).toEqual([id]);
    expect(Object.keys(body.data[0]).sort()).toEqual(['date', 'description', 'id', 'name', 'status', 'venue']);
  });

  it('closes on completion, keeps the history, and reopens', async () => {
    const id = await campaign([a]);
    const entry = await submitted(a, id, 'UK04PB0002');
    const set = (status: string) => as(boss).patch(`/campaigns/${id}`).send({ status }).expect(200);
    await set('COMPLETED');
    expect((await submit(a, id, 'UK04PB0003', { imageId: randomUUID() })).status).toBe(409);
    await as(boss).get(`/submissions/${entry.id}`).expect(200);
    await as(a).get(`/submissions/${entry.id}`).expect(200);
    await set('ACTIVE');
    await submitted(a, id, 'UK04PB0003');
  });

  it('does not use a photograph uploaded for another campaign or by someone else', async () => {
    const other = await campaign([a]);
    const mine = (await upload(a, other, await photo())).body.data.id;
    const theirs = (await upload(b, shared, await photo())).body.data.id;
    for (const imageId of [mine, theirs]) {
      const res = await submit(a, shared, 'UK04PB0004', { imageId });
      expect(res.body.error.code).toBe('PHOTO_NOT_AVAILABLE');
    }
  });
});
