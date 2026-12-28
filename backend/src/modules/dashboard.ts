import { z } from 'zod';
import { db } from '../db.ts';
import { Prisma } from '../generated/prisma/client.ts';
import { notFound } from '../http/errors.ts';
import { route } from '../http/route.ts';
import { idParams, namedHi } from '../http/schemas.ts';
import { openToPresident } from './campaigns.ts';
import { recentSubmissions, submissionView, visibleTo } from './submissions.ts';

/**
 * The one place that defines what each total means. Every report uses it, and
 * verified + pending + flagged + rejected always equals submitted.
 * An entry sent back for correction still awaits a decision, so it is pending.
 */
const vehicleCounts = Prisma.sql`
  COUNT(s.id)::int AS "submitted",
  COUNT(s.id) FILTER (WHERE s.status = 'APPROVED')::int AS "verified",
  COUNT(s.id) FILTER (WHERE s.status IN ('PENDING', 'NEEDS_CORRECTION'))::int AS "pending",
  COUNT(s.id) FILTER (WHERE s.status = 'FLAGGED')::int AS "flagged",
  COUNT(s.id) FILTER (WHERE s.status = 'REJECTED')::int AS "rejected"`;

/** Approved vehicles only: the reported count when there is one, else the expected occupancy. */
const estimatedAttendance = Prisma.sql`
  COALESCE(SUM(COALESCE(s.reported_passengers, s.expected_occupancy))
    FILTER (WHERE s.status = 'APPROVED'), 0)::int AS "estimatedAttendance"`;

const countsView = z.object({
  submitted: z.number().int(),
  verified: z.number().int(),
  pending: z.number().int(),
  flagged: z.number().int(),
  rejected: z.number().int(),
});
const reportRow = countsView.extend({ estimatedAttendance: z.number().int() });

const dashboardView = z.object({
  totals: countsView.extend({ participatingMandals: z.number().int(), assignedMandals: z.number().int() }),
  attendance: z.object({
    /** reportedPassengers + defaultEstimate. */
    estimated: z.number().int(),
    /** Sum of counts entered by mandal presidents, on approved vehicles. */
    reportedPassengers: z.number().int(),
    vehiclesWithReport: z.number().int(),
    /** Expected occupancy of approved vehicles that have no reported count. */
    defaultEstimate: z.number().int(),
    /** Entered by an administrator after the event; null until then. */
    confirmed: z.number().int().nullable(),
  }),
  mandals: z.array(reportRow.extend({ mandal: namedHi, presidentName: z.string().nullable() })),
  vehicleTypes: z.array(
    reportRow.extend({ vehicleType: z.object({ id: z.uuid(), nameEn: z.string(), nameHi: z.string() }) }),
  ),
  recent: z.array(submissionView),
});

type Counts = z.infer<typeof countsView>;
type ReportRow = z.infer<typeof reportRow>;

const pickReport = (r: ReportRow): ReportRow => ({
  submitted: r.submitted,
  verified: r.verified,
  pending: r.pending,
  flagged: r.flagged,
  rejected: r.rejected,
  estimatedAttendance: r.estimatedAttendance,
});

export const dashboardRoutes = [
  route({
    method: 'get',
    path: '/campaigns/:id/dashboard',
    tag: 'Dashboard',
    summary: 'Campaign totals, attendance, mandal and vehicle type reports, recent entries',
    access: 'ADMIN',
    params: idParams,
    response: dashboardView,
    handler: async ({ params: { id } }) => {
      const campaign = await db.campaign.findUnique({ where: { id } });
      if (!campaign) throw notFound('Campaign');

      // One snapshot, so the totals always agree with the tables below them.
      const [totals, mandals, types] = await db.$transaction(
        [
          db.$queryRaw<
            (Counts & {
              estimatedAttendance: number;
              reportedPassengers: number;
              vehiclesWithReport: number;
              defaultEstimate: number;
              participatingMandals: number;
              assignedMandals: number;
            })[]
          >`
            SELECT ${vehicleCounts}, ${estimatedAttendance},
              COALESCE(SUM(s.reported_passengers) FILTER (WHERE s.status = 'APPROVED'), 0)::int
                AS "reportedPassengers",
              COUNT(s.reported_passengers) FILTER (WHERE s.status = 'APPROVED')::int AS "vehiclesWithReport",
              COALESCE(SUM(s.expected_occupancy)
                FILTER (WHERE s.status = 'APPROVED' AND s.reported_passengers IS NULL), 0)::int
                AS "defaultEstimate",
              COUNT(DISTINCT s.mandal_id)::int AS "participatingMandals",
              (SELECT COUNT(*) FROM campaign_mandals WHERE campaign_id = ${id}::uuid)::int AS "assignedMandals"
            FROM vehicle_submissions s WHERE s.campaign_id = ${id}::uuid`,
          // Assigned mandals, plus any since unassigned that still have entries.
          db.$queryRaw<(ReportRow & { id: string; name: string; nameHi: string | null; presidentName: string | null })[]>`
            SELECT m.id, m.name, m.name_hi AS "nameHi",
              (SELECT u.name FROM users u
                WHERE u.mandal_id = m.id AND u.role = 'MANDAL_PRESIDENT' AND u.is_active) AS "presidentName",
              ${vehicleCounts}, ${estimatedAttendance}
            FROM mandals m
            LEFT JOIN vehicle_submissions s ON s.mandal_id = m.id AND s.campaign_id = ${id}::uuid
            WHERE s.id IS NOT NULL
              OR EXISTS (SELECT 1 FROM campaign_mandals cm
                         WHERE cm.campaign_id = ${id}::uuid AND cm.mandal_id = m.id)
            GROUP BY m.id
            ORDER BY "submitted" DESC, m.name`,
          db.$queryRaw<(ReportRow & { id: string; nameEn: string; nameHi: string })[]>`
            SELECT t.id, t.name_en AS "nameEn", t.name_hi AS "nameHi", ${vehicleCounts}, ${estimatedAttendance}
            FROM vehicle_types t
            JOIN vehicle_submissions s ON s.vehicle_type_id = t.id AND s.campaign_id = ${id}::uuid
            GROUP BY t.id
            ORDER BY "submitted" DESC, t.sort_order`,
        ],
        { isolationLevel: 'RepeatableRead' },
      );
      const t = totals[0];
      if (!t) throw new Error('Aggregate query returned no row');

      return {
        totals: {
          submitted: t.submitted,
          verified: t.verified,
          pending: t.pending,
          flagged: t.flagged,
          rejected: t.rejected,
          participatingMandals: t.participatingMandals,
          assignedMandals: t.assignedMandals,
        },
        attendance: {
          estimated: t.estimatedAttendance,
          reportedPassengers: t.reportedPassengers,
          vehiclesWithReport: t.vehiclesWithReport,
          defaultEstimate: t.defaultEstimate,
          confirmed: campaign.confirmedAttendance,
        },
        mandals: mandals.map((m) => ({
          mandal: { id: m.id, name: m.name, nameHi: m.nameHi },
          presidentName: m.presidentName,
          ...pickReport(m),
        })),
        vehicleTypes: types.map((v) => ({
          vehicleType: { id: v.id, nameEn: v.nameEn, nameHi: v.nameHi },
          ...pickReport(v),
        })),
        recent: await recentSubmissions({ campaignId: id }, 8),
      };
    },
  }),
  route({
    method: 'get',
    path: '/campaigns/:id/my-summary',
    tag: 'Dashboard',
    summary: "The mandal president's own totals and recent entries in a campaign",
    access: 'MANDAL_PRESIDENT',
    params: idParams,
    response: z.object({ totals: countsView, recent: z.array(submissionView) }),
    handler: async ({ user, params: { id } }) => {
      if (!(await db.campaign.count({ where: { id, ...openToPresident(user) } }))) throw notFound('Campaign');
      const [[totals], recent] = await Promise.all([
        db.$queryRaw<Counts[]>`
          SELECT ${vehicleCounts} FROM vehicle_submissions s
          WHERE s.campaign_id = ${id}::uuid AND s.submitted_by_id = ${user.id}::uuid
            AND s.mandal_id = ${user.mandalId}::uuid`,
        recentSubmissions({ campaignId: id, ...visibleTo(user) }, 5),
      ]);
      return { totals, recent };
    },
  }),
];
