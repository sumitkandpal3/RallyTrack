import { randomUUID } from 'node:crypto';
import { beforeAll, describe, expect, it } from 'vitest';
import { db } from '../src/db.ts';
import {
  admin, as, campaign, decide, president, type Session, submit, submitted, typeId, uploaded, upload, photo,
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
      status: 'PENDING',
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

  it('flags suspicious entries but keeps them', async () => {
    const crowded = await submitted(a, id, 'UK04AA0003', { passengers: 13 });
    expect(crowded).toMatchObject({ status: 'FLAGGED', flags: ['HIGH_PASSENGER_COUNT'] });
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
  it('flags the later entry across mandals, however the number is written', async () => {
    const first = await submitted(a, id, 'UK04DA0012');
    const later = await submitted(b, id, 'uk 4 da 12');
    expect(first.status).toBe('PENDING');
    expect(later).toMatchObject({ status: 'FLAGGED', flags: ['DUPLICATE_REGISTRATION'] });
    const view = await detail(later);
    expect(view.matches).toHaveLength(1);
    expect(view.matches[0]).toMatchObject({ id: first.id, mandal: { id: a.mandalId } });
  });

  it('keeps exactly one unflagged entry when mandals submit at the same moment', async () => {
    const people = [a, b, ...(await Promise.all([president(), president(), president(), president()]))];
    const busy = await campaign(people);
    const images = await Promise.all(people.map((p) => uploaded(p, busy)));
    for (let round = 0; round < 3; round++) {
      const number = `UK04DB100${round}`;
      const ready = round === 0 ? images : await Promise.all(people.map((p) => uploaded(p, busy)));
      const results = await Promise.all(people.map((p, i) => submit(p, busy, number, { imageId: ready[i] })));
      expect(results.map((r) => r.status)).toEqual(people.map(() => 201));
      const statuses = results.map((r) => r.body.data.status).sort();
      expect(statuses).toEqual([...Array(people.length - 1).fill('FLAGGED'), 'PENDING']);
    }
  });

  it('allows the same vehicle in another campaign', async () => {
    const other = await campaign([a]);
    await submitted(a, id, 'UK04DC0001');
    expect((await submitted(a, other, 'UK04DC0001')).status).toBe('PENDING');
  });

  it('does not count a rejected entry as a claim', async () => {
    const first = await submitted(a, id, 'UK04DC0002');
    await decide(boss, first, 'reject').expect(200);
    expect((await submitted(b, id, 'UK04DC0002')).status).toBe('PENDING');
  });

  it('never approves one vehicle twice, even at the same moment', async () => {
    const one = await submitted(a, id, 'UK04DC0003');
    const two = await submitted(b, id, 'UK04DC0003');
    const results = await Promise.all([decide(boss, one, 'approve'), decide(boss, two, 'approve')]);
    expect(results.map((r) => r.status).sort()).toEqual([200, 409]);
    const where = { campaignId: id, registrationNumber: 'UK04DC0003' };
    expect(await db.vehicleSubmission.count({ where: { ...where, status: 'APPROVED' } })).toBe(1);
  });

  it('is enforced by the database itself', async () => {
    const one = await submitted(a, id, 'UK04DC0004');
    const two = await submitted(b, id, 'UK04DC0004');
    await db.vehicleSubmission.update({ where: { id: one.id }, data: { status: 'APPROVED' } });
    await expect(
      db.vehicleSubmission.update({ where: { id: two.id }, data: { status: 'APPROVED' } }),
    ).rejects.toMatchObject({ code: 'P2002' });
  });

  it('turns the other claim into the duplicate when the later one is approved', async () => {
    const first = await submitted(a, id, 'UK04DC0005');
    const later = await submitted(b, id, 'UK04DC0005');
    await decide(boss, later, 'approve').expect(200);
    const view = await detail(first);
    expect(view).toMatchObject({ status: 'FLAGGED', flags: ['DUPLICATE_REGISTRATION'] });
    expect(view.history.at(-1)).toMatchObject({ action: 'AUTO_FLAGGED', fromStatus: 'PENDING' });
    expect((await decide(boss, view, 'approve')).body.error).toMatchObject({
      code: 'VEHICLE_ALREADY_APPROVED',
      details: { submissionId: later.id },
    });
  });
});

describe('corrections', () => {
  it('clears the flag when a mistyped number is corrected', async () => {
    await submitted(a, id, 'UK04EA0001');
    const typo = await submitted(b, id, 'UK04EA0001');
    const res = await as(b)
      .patch(`/submissions/${typo.id}`)
      .send({ version: typo.version, registrationNumber: 'UK04EA0002' })
      .expect(200);
    expect(res.body.data).toMatchObject({ status: 'PENDING', flags: [], version: 2 });
    expect((await detail(typo)).history.at(-1)).toMatchObject({
      action: 'CORRECTED',
      changes: { registrationNumber: { from: 'UK04EA0001', to: 'UK04EA0002' } },
    });
  });

  it('flags an entry corrected onto a number that is taken', async () => {
    await submitted(a, id, 'UK04EA0003');
    const entry = await submitted(b, id, 'UK04EA0004');
    const res = await as(b)
      .patch(`/submissions/${entry.id}`)
      .send({ version: 1, registrationNumber: 'UK04EA0003' })
      .expect(200);
    expect(res.body.data.status).toBe('FLAGGED');
  });

  it('keeps the first entry first when only its remarks change', async () => {
    const first = await submitted(a, id, 'UK04EA0005');
    await submitted(b, id, 'UK04EA0005');
    const res = await as(a).patch(`/submissions/${first.id}`).send({ version: 1, remarks: 'Red' }).expect(200);
    expect(res.body.data).toMatchObject({ status: 'PENDING', flags: [] });
  });

  it('handles a requested correction with a new photograph', async () => {
    const entry = await submitted(a, id, 'UK04EA0006', { passengers: 5 });
    const asked = await decide(boss, entry, 'request-correction', 'Plate is not readable').expect(200);
    const mine = await as(a).get(`/submissions/${entry.id}`).expect(200);
    expect(mine.body.data).toMatchObject({ status: 'NEEDS_CORRECTION', reviewNote: 'Plate is not readable' });

    const imageId = await uploaded(a, id);
    const fixed = await as(a)
      .patch(`/submissions/${entry.id}`)
      .send({ version: asked.body.data.version, imageId, reportedPassengers: null })
      .expect(200);
    expect(fixed.body.data).toMatchObject({
      status: 'PENDING', reviewNote: null, reportedPassengers: null, photo: { id: imageId },
    });
    // The first photograph stays available as evidence.
    await as(boss).get(`/images/${entry.photo.id}`).expect(200);
  });

  it('locks reviewed entries for presidents', async () => {
    const entry = await submitted(a, id, 'UK04EA0007');
    await decide(boss, entry, 'approve').expect(200);
    const res = await as(a).patch(`/submissions/${entry.id}`).send({ version: 2, remarks: 'x' });
    expect(res.body.error.code).toBe('ALREADY_REVIEWED');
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
    expect(results.map((r) => r.status)).toEqual([200, 200]);
  });
});

describe('verification', () => {
  it('approves, reverses and records every step', async () => {
    const entry = await submitted(a, id, 'UK04FA0001');
    const approved = (await decide(boss, entry, 'approve').expect(200)).body.data;
    const rejected = (await decide(boss, approved, 'reject', 'Wrong vehicle').expect(200)).body.data;
    expect(rejected).toMatchObject({ status: 'REJECTED', reviewNote: 'Wrong vehicle' });
    expect(rejected.history.map((h: { action: string }) => h.action)).toEqual(['SUBMITTED', 'APPROVED', 'REJECTED']);
    expect(rejected.history[1].actor.id).toBe(boss.id);
  });

  it('requires a reason to reject', async () => {
    const entry = await submitted(a, id, 'UK04FA0002');
    expect((await decide(boss, entry, 'reject', '  ')).status).toBe(422);
  });

  it('refuses a decision on details that changed meanwhile', async () => {
    const entry = await submitted(a, id, 'UK04FA0003');
    await as(a).patch(`/submissions/${entry.id}`).send({ version: 1, registrationNumber: 'UK04FA0004' }).expect(200);
    expect((await decide(boss, entry, 'approve')).body.error.code).toBe('STALE_VERSION');
  });
});

describe('listing', () => {
  it('filters, searches and pages', async () => {
    const own = await campaign([a]);
    for (const n of ['UK04LA0001', 'UK04LA0002', 'HR26LB0003']) await submitted(a, own, n);
    const list = async (query: string) => (await as(boss).get(`/submissions?campaignId=${own}${query}`).expect(200)).body;
    expect((await list('&search=uk-04 la')).meta.total).toBe(2);
    expect((await list('&status=APPROVED')).meta.total).toBe(0);
    const page = await list('&pageSize=2&page=2');
    expect(page.meta).toEqual({ total: 3, page: 2, pageSize: 2 });
    expect(page.data.map((s: { registrationNumber: string }) => s.registrationNumber)).toEqual(['UK04LA0001']);
    await as(boss).get('/submissions?pageSize=5000').expect(422);
  });
});
