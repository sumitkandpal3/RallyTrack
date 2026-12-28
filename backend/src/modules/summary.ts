import { z } from 'zod';
import { db } from '../db.ts';
import { notFound } from '../http/errors.ts';
import { route } from '../http/route.ts';
import { idParams, namedHi } from '../http/schemas.ts';
import { openToPresident } from './campaigns.ts';

/** Everyone may see this, so it holds names and counts only: no ids of people, no vehicles. */
const summaryView = z.object({
  vehicles: z.number().int(),
  /** Most vehicles first. */
  presidents: z.array(z.object({ name: z.string(), mandal: namedHi, vehicles: z.number().int() })),
});

type Row = { name: string; mandalId: string; mandalName: string; mandalNameHi: string | null; vehicles: number };

export const summaryRoutes = [
  route({
    method: 'get',
    path: '/campaigns/:id/summary',
    tag: 'Home',
    summary: 'Registered vehicles in total and per mandal president',
    access: 'ANY',
    params: idParams,
    response: summaryView,
    handler: async ({ user, params: { id } }) => {
      const where = { id, ...(user.role === 'ADMIN' ? {} : openToPresident(user)) };
      if (!(await db.campaign.count({ where }))) throw notFound('Campaign');

      // Active presidents of the assigned mandals, plus anyone else who registered
      // vehicles, so the rows always add up to the total.
      const rows = await db.$queryRaw<Row[]>`
        SELECT u.name, m.id AS "mandalId", m.name AS "mandalName", m.name_hi AS "mandalNameHi",
          COUNT(s.id)::int AS "vehicles"
        FROM users u
        JOIN mandals m ON m.id = u.mandal_id
        LEFT JOIN vehicle_submissions s
          ON s.submitted_by_id = u.id AND s.campaign_id = ${id}::uuid AND s.status <> 'REJECTED'
        WHERE u.role = 'MANDAL_PRESIDENT' AND (
          s.id IS NOT NULL
          OR (u.is_active AND EXISTS (
            SELECT 1 FROM campaign_mandals cm WHERE cm.campaign_id = ${id}::uuid AND cm.mandal_id = m.id)))
        GROUP BY u.id, m.id
        ORDER BY "vehicles" DESC, u.name, u.id`;
      return {
        vehicles: rows.reduce((sum, r) => sum + r.vehicles, 0),
        presidents: rows.map((r) => ({
          name: r.name,
          mandal: { id: r.mandalId, name: r.mandalName, nameHi: r.mandalNameHi },
          vehicles: r.vehicles,
        })),
      };
    },
  }),
];
