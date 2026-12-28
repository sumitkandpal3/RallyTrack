import { z } from 'zod';
import { db } from '../db.ts';
import type { AuthUser } from '../http/authenticate.ts';
import { notFound } from '../http/errors.ts';
import { route } from '../http/route.ts';
import { idParams, namedHi } from '../http/schemas.ts';
import { openToMember } from './campaigns.ts';
import { visibleTo } from './submissions.ts';

/** Names and counts only: no ids of people, no vehicles. Most vehicles first. */
const summaryView = z.object({
  vehicles: z.number().int(),
  /** Mandal members, under the name that phones with an earlier version of the app read. */
  presidents: z.array(z.object({ name: z.string(), mandal: namedHi, vehicles: z.number().int() })),
  /** Administrators only. */
  mandals: z.array(namedHi.extend({ vehicles: z.number().int() })).optional(),
});

type MandalRow = { id: string; name: string; nameHi: string | null; vehicles: number };
type MemberRow = { name: string; mandalId: string; mandalName: string; mandalNameHi: string | null; vehicles: number };

/** A member gets their own figure and nothing about anyone else. */
async function ownSummary(user: AuthUser, campaignId: string) {
  const [vehicles, mandal] = await Promise.all([
    db.vehicleSubmission.count({ where: { campaignId, ...visibleTo(user) } }),
    db.mandal.findUniqueOrThrow({
      where: { id: user.mandalId as string },
      select: { id: true, name: true, nameHi: true },
    }),
  ]);
  return { vehicles, presidents: [{ name: user.name, mandal, vehicles }] };
}

async function fullSummary(campaignId: string) {
  // Assigned mandals and their active members, plus any others that registered
  // vehicles, so both lists always add up to the total.
  const [mandals, members] = await Promise.all([
    db.$queryRaw<MandalRow[]>`
      SELECT m.id, m.name, m.name_hi AS "nameHi", COUNT(s.id)::int AS "vehicles"
      FROM mandals m
      LEFT JOIN vehicle_submissions s
        ON s.mandal_id = m.id AND s.campaign_id = ${campaignId}::uuid AND s.status <> 'REJECTED'
      WHERE s.id IS NOT NULL OR EXISTS (
        SELECT 1 FROM campaign_mandals cm WHERE cm.campaign_id = ${campaignId}::uuid AND cm.mandal_id = m.id)
      GROUP BY m.id
      ORDER BY "vehicles" DESC, m.name`,
    db.$queryRaw<MemberRow[]>`
      SELECT u.name, m.id AS "mandalId", m.name AS "mandalName", m.name_hi AS "mandalNameHi",
        COUNT(s.id)::int AS "vehicles"
      FROM users u
      JOIN mandals m ON m.id = u.mandal_id
      LEFT JOIN vehicle_submissions s
        ON s.submitted_by_id = u.id AND s.campaign_id = ${campaignId}::uuid AND s.status <> 'REJECTED'
      WHERE u.role = 'MANDAL_PRESIDENT' AND (
        s.id IS NOT NULL
        OR (u.is_active AND EXISTS (
          SELECT 1 FROM campaign_mandals cm WHERE cm.campaign_id = ${campaignId}::uuid AND cm.mandal_id = m.id)))
      GROUP BY u.id, m.id
      ORDER BY "vehicles" DESC, u.name, u.id`,
  ]);
  return {
    vehicles: mandals.reduce((sum, m) => sum + m.vehicles, 0),
    mandals,
    presidents: members.map((r) => ({
      name: r.name,
      mandal: { id: r.mandalId, name: r.mandalName, nameHi: r.mandalNameHi },
      vehicles: r.vehicles,
    })),
  };
}

export const summaryRoutes = [
  route({
    method: 'get',
    path: '/campaigns/:id/summary',
    tag: 'Home',
    summary: 'Registered vehicles: per mandal and member for administrators, only their own for members',
    access: 'ANY',
    params: idParams,
    response: summaryView,
    handler: async ({ user, params: { id } }) => {
      const isAdmin = user.role === 'ADMIN';
      const where = { id, ...(isAdmin ? {} : openToMember(user)) };
      if (!(await db.campaign.count({ where }))) throw notFound('Campaign');
      return isAdmin ? fullSummary(id) : ownSummary(user, id);
    },
  }),
];
