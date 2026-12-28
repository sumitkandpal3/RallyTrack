import { randomUUID } from 'node:crypto';
import { beforeAll, describe, expect, it } from 'vitest';
import { db } from '../src/db.ts';
import {
  admin, as, campaign, president, remove, type Session, submit, submitted, typeId, uploaded, upload, photo,
} from './support/world.ts';

let boss: Session;
let a: Session;
let b: Session;
let id: string;

beforeAll(async () => {
  boss = await admin();
  a = await president();
  b = await president();
  id = await campaign([a, b]);
});

const detail = async (entry: { id: string }) => (await as(boss).get(`/submissions/${entry.id}`).expect(200)).body.data;

describe('registering a vehicle', () => {
  it('normalises the number and records who, where and when', async () => {
    const entry = await submitted(a, id, ' uk-04 aa 0001 ', { passengers: 7, remarks: ' From\u0000town ' });
    expect(entry).toMatchObject({
      registrationNumber: 'UK04AA0001',
      status: 'APPROVED',
      reportedPassengers: 7,
      expectedOccupancy: 6,
      remarks: 'From town',
      mandal: { id: a.mandalId },
      submittedBy: { id: a.id },
      campaign: { id },
    });
  });

  it('refuses invalid details with the field name', async () => {
    const bad = await submit(a, id, 'HELLO');
    expect(bad.status).toBe(422);
    expect(bad.body.error).toMatchObject({
      code: 'INVALID_REGISTRATION',
      details: [{ field: 'registrationNumber' }],
    });
    for (const passengers of [0, 151, 2.5]) {
      const res = await submit(a, id, 'UK04AA0002', { passengers, imageId: randomUUID() });
      expect(res.body.error).toMatchObject({ code: 'VALIDATION_ERROR', details: [{ field: 'reportedPassengers' }] });
    }
  });

  it('registers unusual entries at once, with a note for the administrator', async () => {
    const crowded = await submitted(a, id, 'UK04AA0003', { passengers: 13 });
    expect(crowded).toMatchObject({ status: 'APPROVED', flags: ['HIGH_PASSENGER_COUNT'] });
    expect((await submitted(a, id, 'ZZ04AA0003')).flags).toEqual(['UNUSUAL_REGISTRATION']);

    const image = await photo();
    const first = (await upload(a, id, image)).body.data.id;
    const second = (await upload(b, id, image)).body.data.id;
    await submitted(a, id, 'UK04AA0004', { imageId: first });
    expect((await submitted(b, id, 'UK04AA0005', { imageId: second })).flags).toEqual(['DUPLICATE_PHOTO']);
  });

  it('creates one entry when the same request is repeated, even at the same moment', async () => {
    const key = randomUUID();
    const imageId = await uploaded(a, id);
    const all = await Promise.all(
      Array.from({ length: 8 }, () => submit(a, id, 'UK04AA0006', { key, imageId })),
    );
    expect(new Set(all.map((r) => r.status))).toEqual(new Set([201]));
    expect(new Set(all.map((r) => r.body.data.id)).size).toBe(1);
    expect(all.filter((r) => r.headers['idempotent-replay']).length).toBe(7);
    expect(await db.vehicleSubmission.count({ where: { registrationNumber: 'UK04AA0006' } })).toBe(1);
  });

  it('does not silently drop details changed after a lost reply', async () => {
    const key = randomUUID();
    const first = await submitted(a, id, 'UK04AA0007', { key });
    const res = await submit(a, id, 'UK04AA0008', { key, imageId: randomUUID() });
    expect(res.status).toBe(409);
    expect(res.body.error).toMatchObject({ code: 'ALREADY_SUBMITTED', details: { submissionId: first.id } });
  });

  it('requires an idempotency key', async () => {
    const res = await submit(a, id, 'UK04AA0009', { key: 'not-a-uuid', imageId: randomUUID() });
    expect(res.body.error.code).toBe('IDEMPOTENCY_KEY_REQUIRED');
  });
});

describe('duplicate vehicles', () => {
  const refused = { code: 'VEHICLE_ALREADY_REGISTERED' };

  it('refuses the later entry across mandals, however the number is written', async () => {
    await submitted(a, id, 'UK04DA0012');
    for (const who of [a, b]) {
      const later = await submit(who, id, 'uk 4 da 12');
      expect(later.status).toBe(409);
      expect(later.body.error).toMatchObject(refused);
    }
  });

  it('registers exactly one when mandals submit at the same moment', async () => {
    const people = [a, b, ...(await Promise.all([president(), president(), president(), president()]))];
    const busy = await campaign(people);
    for (let round = 0; round < 3; round++) {
      const images = await Promise.all(people.map((p) => uploaded(p, busy)));
      const results = await Promise.all(
        people.map((p, i) => submit(p, busy, `UK04DB100${round}`, { imageId: images[i] })),
      );
      expect(results.map((r) => r.status).sort()).toEqual([201, ...Array(people.length - 1).fill(409)]);
    }
    expect(await db.vehicleSubmission.count({ where: { campaignId: busy } })).toBe(3);
  });

  it('lets a mistyped number be sent again with the same photograph', async () => {
    await submitted(a, id, 'UK04DC0010');
    const [key, imageId] = [randomUUID(), await uploaded(b, id)];
    await submit(b, id, 'UK04DC0010', { key, imageId }).then((r) => expect(r.status).toBe(409));
    expect(await submitted(b, id, 'UK04DC0011', { key, imageId })).toMatchObject({ photo: { id: imageId } });
  });

  it('allows the same vehicle in another campaign', async () => {
    const other = await campaign([a]);
    await submitted(a, id, 'UK04DC0001');
    await submitted(a, other, 'UK04DC0001');
  });

  it('is enforced by the database itself', async () => {
    const one = await submitted(a, id, 'UK04DC0004');
    const two = await submitted(b, id, 'UK04DC0005');
    const { registrationKey } = await db.vehicleSubmission.findUniqueOrThrow({ where: { id: one.id } });
    await expect(
      db.vehicleSubmission.update({ where: { id: two.id }, data: { registrationKey } }),
    ).rejects.toMatchObject({ code: 'P2002' });
  });
});

describe('removing', () => {
  it('hides a wrong entry, frees its number and keeps the record', async () => {
    const wrong = await submitted(a, id, 'UK04RA0001');
    await remove(boss, wrong).expect(200);
    for (const who of [boss, a]) await as(who).get(`/submissions/${wrong.id}`).expect(404);
    const list = await as(boss).get('/submissions?search=UK04RA0001').expect(200);
    expect(list.body.meta.total).toBe(0);
    await submitted(b, id, 'UK04RA0001');
    expect(await db.vehicleSubmission.findUniqueOrThrow({ where: { id: wrong.id } })).toMatchObject({ status: 'REJECTED' });
    await as(a).patch(`/submissions/${wrong.id}`).send({ version: 2, remarks: 'x' }).expect(404);
    await remove(boss, { id: wrong.id, version: 2 }).expect(404);
  });

  it('refuses when the details changed meanwhile, and for presidents', async () => {
    const entry = await submitted(a, id, 'UK04RA0002');
    await remove(a, entry).expect(403);
    await as(a).patch(`/submissions/${entry.id}`).send({ version: 1, registrationNumber: 'UK04RA0003' }).expect(200);
    expect((await remove(boss, entry)).body.error.code).toBe('STALE_VERSION');
  });
});

describe('corrections', () => {
  it('changes a registered entry and records what changed', async () => {
    const typo = await submitted(b, id, 'UK04EA0001', { passengers: 5 });
    const imageId = await uploaded(b, id);
    const res = await as(b)
      .patch(`/submissions/${typo.id}`)
      .send({ version: 1, registrationNumber: 'UK04EA0002', imageId, reportedPassengers: null })
      .expect(200);
    expect(res.body.data).toMatchObject({
      status: 'APPROVED', flags: [], version: 2, reportedPassengers: null, photo: { id: imageId },
    });
    expect((await detail(typo)).history.at(-1)).toMatchObject({
      action: 'CORRECTED',
      changes: { registrationNumber: { from: 'UK04EA0001', to: 'UK04EA0002' } },
    });
    // The first photograph is kept.
    await as(boss).get(`/images/${typo.photo.id}`).expect(200);
    await submitted(a, id, 'UK04EA0001');
  });

  it('refuses a number that is taken and leaves the entry as it was', async () => {
    await submitted(a, id, 'UK04EA0003');
    const entry = await submitted(b, id, 'UK04EA0004');
    for (const who of [b, boss]) {
      const res = await as(who).patch(`/submissions/${entry.id}`).send({ version: 1, registrationNumber: 'UK04EA0003' });
      expect(res.body.error.code).toBe('VEHICLE_ALREADY_REGISTERED');
    }
    expect(await detail(entry)).toMatchObject({ registrationNumber: 'UK04EA0004', version: 1 });
  });

  it('closes for presidents with the campaign', async () => {
    const own = await campaign([a]);
    const entry = await submitted(a, own, 'UK04EA0007');
    await as(boss).patch(`/campaigns/${own}`).send({ status: 'COMPLETED' }).expect(200);
    const res = await as(a).patch(`/submissions/${entry.id}`).send({ version: 1, remarks: 'x' });
    expect(res.body.error.code).toBe('CAMPAIGN_NOT_OPEN');
  });

  it('lets an administrator fix the number but not what was reported', async () => {
    const entry = await submitted(a, id, 'UK04EA0008');
    const change = (body: object) => as(boss).patch(`/submissions/${entry.id}`).send({ version: 1, ...body });
    expect((await change({ reportedPassengers: 50 })).body.error.code).toBe('NOT_EDITABLE');
    const res = await change({ registrationNumber: 'UK04EA0009', vehicleTypeId: await typeId('BUS') }).expect(200);
    expect(res.body.data).toMatchObject({ registrationNumber: 'UK04EA0009', expectedOccupancy: 40 });
  });

  it('survives crossing corrections without a deadlock', async () => {
    const one = await submitted(a, id, 'UK04EB0001');
    const two = await submitted(b, id, 'UK04EB0002');
    const swap = (who: Session, entry: { id: string }, registrationNumber: string) =>
      as(who).patch(`/submissions/${entry.id}`).send({ version: 1, registrationNumber });
    const results = await Promise.all([swap(a, one, 'UK04EB0002'), swap(b, two, 'UK04EB0001')]);
    // Each wants the number the other still holds, so neither may take it.
    expect(results.map((r) => r.status)).toEqual([409, 409]);
  });
});

describe('listing', () => {
  it('filters, searches and pages', async () => {
    const own = await campaign([a]);
    for (const n of ['UK04LA0001', 'UK04LA0002', 'HR26LB0003']) await submitted(a, own, n);
    const list = async (query: string) => (await as(boss).get(`/submissions?campaignId=${own}${query}`).expect(200)).body;
    expect((await list('&search=uk-04 la')).meta.total).toBe(2);
    const page = await list('&pageSize=2&page=2');
    expect(page.meta).toEqual({ total: 3, page: 2, pageSize: 2 });
    expect(page.data.map((s: { registrationNumber: string }) => s.registrationNumber)).toEqual(['UK04LA0001']);
    await as(boss).get('/submissions?pageSize=5000').expect(422);
  });
});
