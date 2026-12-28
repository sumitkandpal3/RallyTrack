import { beforeAll, describe, expect, it } from 'vitest';
import { db } from '../src/db.ts';
import { admin, as, campaign, president, remove, type Session, submitted, typeId } from './support/world.ts';

let boss: Session;
let a: Session;
let b: Session;
let idle: Session;
let id: string;
const summary = async (campaignId = id, who = boss) =>
  (await as(who).get(`/campaigns/${campaignId}/summary`).expect(200)).body.data;
const nameOf = (p: Session) => `Name of ${p.username}`;
const bars = (s: { presidents: { name: string; vehicles: number }[] }) => s.presidents.map((p) => [p.name, p.vehicles]);

beforeAll(async () => {
  boss = await admin();
  [a, b, idle] = [await president(), await president(), await president()];
  id = await campaign([a, b, idle]);
  await submitted(a, id, 'UK04GA0001');
  await submitted(b, id, 'UK04GB0001');
  await submitted(b, id, 'UK04GB0002');
  await remove(boss, await submitted(a, id, 'UK04GA0002')).expect(200);
  // Another campaign must not leak in.
  await submitted(a, await campaign([a]), 'UK04GA0001');
});

describe('home summary', () => {
  it('counts registered vehicles per president, most first, without removed ones', async () => {
    const s = await summary();
    expect(s.vehicles).toBe(3);
    expect(bars(s)).toEqual([[nameOf(b), 2], [nameOf(a), 1], [nameOf(idle), 0]]);
  });

  it('shows presidents the same figures and nothing more', async () => {
    const s = await summary(id, a);
    expect(s).toEqual(await summary());
    expect(Object.keys(s.presidents[0]).sort()).toEqual(['mandal', 'name', 'vehicles']);
  });

  it('is closed to presidents of other campaigns', async () => {
    const outsider = await president();
    await as(outsider).get(`/campaigns/${id}/summary`).expect(404);
    await as(a).get(`/campaigns/${await campaign([a], 'COMPLETED')}/summary`).expect(404);
  });

  it('keeps vehicles of someone who has left, so the bars add up to the total', async () => {
    const leaver = await president();
    const own = await campaign([leaver, idle]);
    await submitted(leaver, own, 'UK04GC0001');
    await as(boss).patch(`/users/${leaver.id}`).send({ isActive: false }).expect(200);
    await as(boss).patch(`/users/${idle.id}`).send({ isActive: false }).expect(200);
    const s = await summary(own);
    expect(s.vehicles).toBe(1);
    expect(bars(s)).toEqual([[nameOf(leaver), 1]]);
  });

  it('is empty for an empty campaign', async () => {
    expect(await summary(await campaign([]))).toEqual({ vehicles: 0, presidents: [] });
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
