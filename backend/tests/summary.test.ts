import { beforeAll, describe, expect, it } from 'vitest';
import { db } from '../src/db.ts';
import { admin, as, campaign, member, remove, type Session, submitted, typeId } from './support/world.ts';

let boss: Session;
let a: Session;
let b: Session;
/** In the same mandal as b. */
let c: Session;
let idle: Session;
let id: string;
const summary = async (campaignId = id, who = boss) =>
  (await as(who).get(`/campaigns/${campaignId}/summary`).expect(200)).body.data;
const nameOf = (p: Session) => `Name of ${p.username}`;
const bars = (s: { presidents: { name: string; vehicles: number }[] }) => s.presidents.map((p) => [p.name, p.vehicles]);
const slices = (s: { mandals: { id: string; vehicles: number }[] }) => s.mandals.map((m) => [m.id, m.vehicles]);

beforeAll(async () => {
  boss = await admin();
  [a, b, idle] = [await member(), await member(), await member()];
  c = await member(b.mandalId);
  id = await campaign([a, b, c, idle]);
  for (const n of [1, 2, 3]) await submitted(a, id, `UK04GA000${n}`);
  await submitted(b, id, 'UK04GB0001');
  await submitted(b, id, 'UK04GB0002');
  for (const n of [1, 2, 3, 4]) await submitted(c, id, `UK04GC000${n}`);
  await remove(boss, await submitted(a, id, 'UK04GA0009')).expect(200);
  // Another campaign must not leak in.
  await submitted(a, await campaign([a]), 'UK04GA0001');
});

describe('home summary', () => {
  it('counts vehicles per mandal and per member, most first, without removed ones', async () => {
    const s = await summary();
    expect(s.vehicles).toBe(9);
    expect(slices(s)).toEqual([[b.mandalId, 6], [a.mandalId, 3], [idle.mandalId, 0]]);
    expect(bars(s)).toEqual([[nameOf(c), 4], [nameOf(a), 3], [nameOf(b), 2], [nameOf(idle), 0]]);
  });

  it('shows members only their own figure', async () => {
    const s = await summary(id, b);
    expect(Object.keys(s).sort()).toEqual(['presidents', 'vehicles']);
    expect(s.vehicles).toBe(2);
    expect(bars(s)).toEqual([[nameOf(b), 2]]);
    expect((await summary(id, idle)).vehicles).toBe(0);
  });

  it('is closed to members of other campaigns', async () => {
    const outsider = await member();
    await as(outsider).get(`/campaigns/${id}/summary`).expect(404);
    await as(a).get(`/campaigns/${await campaign([a], 'COMPLETED')}/summary`).expect(404);
  });

  it('keeps vehicles of people and mandals that have left, so everything adds up', async () => {
    const leaver = await member();
    const own = await campaign([leaver, idle]);
    await submitted(leaver, own, 'UK04GD0001');
    await as(boss).patch(`/users/${leaver.id}`).send({ isActive: false }).expect(200);
    await as(boss).patch(`/campaigns/${own}`).send({ mandalIds: [] }).expect(200);
    const s = await summary(own);
    expect(s.vehicles).toBe(1);
    expect(bars(s)).toEqual([[nameOf(leaver), 1]]);
    expect(slices(s)).toEqual([[leaver.mandalId, 1]]);
  });

  it('keeps vehicles with the mandal they were registered for when a member moves', async () => {
    const mover = await member();
    const own = await campaign([mover, idle]);
    await submitted(mover, own, 'UK04GE0001');
    await as(boss).patch(`/users/${mover.id}`).send({ mandalId: idle.mandalId }).expect(200);
    expect(slices(await summary(own))).toEqual([[mover.mandalId, 1], [idle.mandalId, 0]]);
  });

  it('is empty for an empty campaign', async () => {
    expect(await summary(await campaign([]))).toEqual({ vehicles: 0, mandals: [], presidents: [] });
  });
});

describe('vehicle type occupancy', () => {
  it('changes entries of running campaigns but not of completed ones', async () => {
    const [running, done] = [await campaign([a]), await campaign([a])];
    const entries = [];
    for (const c of [running, done]) entries.push(await submitted(a, c, 'UK04GD0001', { type: 'MINI_BUS' }));
    await as(boss).patch(`/campaigns/${done}`).send({ status: 'COMPLETED' }).expect(200);
    await as(boss).patch(`/vehicle-types/${await typeId('MINI_BUS')}`).send({ expectedOccupancy: 25 }).expect(200);
    const stored = await Promise.all(entries.map((e) => db.vehicleSubmission.findUniqueOrThrow({ where: { id: e.id } })));
    expect(stored.map((e) => e.expectedOccupancy)).toEqual([25, 20]);
  });
});
