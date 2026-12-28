import { beforeAll, describe, expect, it } from 'vitest';
import {
  admin, as, campaign, decide, president, type Session, submitted, typeId,
} from './support/world.ts';

let boss: Session;
let a: Session;
let b: Session;
let idle: Session;
let id: string;
const board = async (campaignId = id) =>
  (await as(boss).get(`/campaigns/${campaignId}/dashboard`).expect(200)).body.data;

beforeAll(async () => {
  boss = await admin();
  [a, b, idle] = [await president(), await president(), await president()];
  id = await campaign([a, b, idle]);
  // Mandal A: approved with a report (9), approved without (6), pending, rejected.
  await decide(boss, await submitted(a, id, 'UK04GA0001', { passengers: 9 }), 'approve').expect(200);
  await decide(boss, await submitted(a, id, 'UK04GA0002'), 'approve').expect(200);
  await submitted(a, id, 'UK04GA0003', { passengers: 5 });
  await decide(boss, await submitted(a, id, 'UK04GA0004', { passengers: 5 }), 'reject').expect(200);
  // Mandal B: approved bus (40), duplicate of an approved vehicle, sent back.
  await decide(boss, await submitted(b, id, 'UK04GB0001', { type: 'BUS' }), 'approve').expect(200);
  await submitted(b, id, 'UK04GA0001', { passengers: 9 });
  await decide(boss, await submitted(b, id, 'UK04GB0002'), 'request-correction').expect(200);
  // Another campaign must not leak in.
  const other = await campaign([a]);
  await decide(boss, await submitted(a, other, 'UK04GA0001'), 'approve').expect(200);
});

describe('dashboard', () => {
  it('counts only approved vehicles towards attendance', async () => {
    const { totals, attendance } = await board();
    expect(totals).toEqual({
      submitted: 7, verified: 3, pending: 2, flagged: 1, rejected: 1, participatingMandals: 2, assignedMandals: 3,
    });
    expect(attendance).toEqual({
      estimated: 55, reportedPassengers: 9, vehiclesWithReport: 1, defaultEstimate: 46, confirmed: null,
    });
  });

  it('reports by mandal, including mandals with nothing yet', async () => {
    const { mandals, totals, attendance } = await board();
    const row = (p: Session) => mandals.find((m: { mandal: { id: string } }) => m.mandal.id === p.mandalId);
    expect(row(a)).toMatchObject({ submitted: 4, verified: 2, pending: 1, rejected: 1, estimatedAttendance: 15 });
    expect(row(b)).toMatchObject({ submitted: 3, verified: 1, pending: 1, flagged: 1, estimatedAttendance: 40 });
    expect(row(idle)).toMatchObject({ submitted: 0, estimatedAttendance: 0, presidentName: `Name of ${idle.username}` });
    const sum = (key: string) => mandals.reduce((n: number, m: Record<string, number>) => n + (m[key] ?? 0), 0);
    for (const key of ['submitted', 'verified', 'pending', 'flagged', 'rejected']) expect(sum(key)).toBe(totals[key]);
    expect(sum('estimatedAttendance')).toBe(attendance.estimated);
  });

  it('reports by vehicle type and lists recent entries', async () => {
    const { vehicleTypes, recent } = await board();
    expect(vehicleTypes.map((v: { vehicleType: { nameEn: string }; submitted: number }) => [v.vehicleType.nameEn, v.submitted]))
      .toEqual([['Bolero', 6], ['Bus', 1]]);
    expect(recent).toHaveLength(7);
    expect(recent[0].registrationNumber).toBe('UK04GB0002');
  });

  it('is all zeros for an empty campaign', async () => {
    const empty = await board(await campaign([]));
    expect(empty.totals.submitted).toBe(0);
    expect(empty.attendance.estimated).toBe(0);
    expect(empty.mandals).toEqual([]);
  });

  it('gives presidents only their own totals', async () => {
    const { body } = await as(b).get(`/campaigns/${id}/my-summary`).expect(200);
    expect(body.data.totals).toEqual({ submitted: 3, verified: 1, pending: 1, flagged: 1, rejected: 0 });
    expect(body.data.recent).toHaveLength(3);
  });

  it('keeps confirmed attendance apart from the estimate', async () => {
    await as(boss).patch(`/campaigns/${id}`).send({ confirmedAttendance: 48 }).expect(200);
    expect((await board()).attendance).toMatchObject({ confirmed: 48, estimated: 55 });
  });

  it('applies a new occupancy to running campaigns but not to completed ones', async () => {
    const [running, done] = [await campaign([a]), await campaign([a])];
    for (const c of [running, done]) {
      await decide(boss, await submitted(a, c, 'UK04GC0001', { type: 'MINI_BUS' }), 'approve').expect(200);
    }
    await as(boss).patch(`/campaigns/${done}`).send({ status: 'COMPLETED' }).expect(200);
    await as(boss).patch(`/vehicle-types/${await typeId('MINI_BUS')}`).send({ expectedOccupancy: 25 }).expect(200);
    expect((await board(running)).attendance.estimated).toBe(25);
    expect((await board(done)).attendance.estimated).toBe(20);
  });
});
