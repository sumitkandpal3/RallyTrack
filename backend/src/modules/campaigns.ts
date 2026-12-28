import { z } from 'zod';
import { db } from '../db.ts';
import { CampaignStatus } from '../generated/prisma/enums.ts';
import type { AuthUser } from '../http/authenticate.ts';
import { conflict, invalid, notFound } from '../http/errors.ts';
import { route } from '../http/route.ts';
import { idParams, namedHi, optionalText, pageQuery, skipTake, text } from '../http/schemas.ts';
import { removeCampaignImages } from '../lib/storage.ts';

/** Fields a mandal president may see. */
const campaignView = z.object({
  id: z.uuid(),
  name: z.string(),
  date: z.iso.date(),
  venue: z.string(),
  description: z.string().nullable(),
  status: z.enum(CampaignStatus),
});
const adminCampaignView = campaignView.extend({
  confirmedAttendance: z.number().int().nullable(),
  mandalCount: z.number().int(),
  submissionCount: z.number().int(),
});
const campaignDetailView = adminCampaignView.extend({ mandals: z.array(namedHi) });

type CampaignRow = {
  id: string;
  name: string;
  date: Date;
  venue: string;
  description: string | null;
  status: CampaignStatus;
};
const toView = (c: CampaignRow) => ({
  id: c.id,
  name: c.name,
  date: c.date.toISOString().slice(0, 10),
  venue: c.venue,
  description: c.description,
  status: c.status,
});

const counts = {
  _count: { select: { mandals: true, submissions: { where: { status: { not: 'REJECTED' } } } } },
} as const;
type AdminRow = CampaignRow & {
  confirmedAttendance: number | null;
  _count: { mandals: number; submissions: number };
};
const toAdminView = (c: AdminRow) => ({
  ...toView(c),
  confirmedAttendance: c.confirmedAttendance,
  mandalCount: c._count.mandals,
  submissionCount: c._count.submissions,
});

const detailInclude = {
  ...counts,
  mandals: {
    select: { mandal: { select: { id: true, name: true, nameHi: true } } },
    orderBy: { mandal: { name: 'asc' } },
  },
} as const;

async function loadDetail(id: string) {
  const row = await db.campaign.findUnique({ where: { id }, include: detailInclude });
  if (!row) throw notFound('Campaign');
  return { ...toAdminView(row), mandals: row.mandals.map((m) => m.mandal) };
}

/** What a mandal president may reach: active campaigns their mandal is assigned to. */
export const openToPresident = (user: AuthUser) =>
  ({ status: 'ACTIVE', mandals: { some: { mandalId: user.mandalId ?? '' } } }) as const;

const date = z.iso.date().transform((d) => new Date(`${d}T00:00:00.000Z`));
const mandalIds = z.array(z.uuid()).max(500).transform((ids) => [...new Set(ids)]);

async function requireMandals(ids: string[]): Promise<void> {
  if ((await db.mandal.count({ where: { id: { in: ids } } })) !== ids.length) {
    throw invalid('mandalIds', 'MANDAL_NOT_AVAILABLE', 'One of the selected mandals no longer exists.');
  }
}

export const campaignRoutes = [
  route({
    method: 'get',
    path: '/campaigns',
    tag: 'Campaigns',
    summary: 'List campaigns; mandal presidents see only their active ones',
    access: 'ANY',
    paginated: true,
    query: z.object({ ...pageQuery(100, 50), status: z.enum(CampaignStatus).optional() }),
    // Administrators additionally receive the counts and confirmed attendance.
    response: campaignView.extend(adminCampaignView.partial().shape).extend(campaignView.shape),
    handler: async ({ user, query }) => {
      const isAdmin = user.role === 'ADMIN';
      const where = {
        AND: [isAdmin ? {} : openToPresident(user), query.status ? { status: query.status } : {}],
      };
      const [rows, total] = await Promise.all([
        db.campaign.findMany({
          where,
          include: counts,
          orderBy: [{ date: 'desc' }, { createdAt: 'desc' }],
          ...skipTake(query),
        }),
        db.campaign.count({ where }),
      ]);
      const items = rows.map((r) => (isAdmin ? toAdminView(r) : toView(r)));
      return { items, total, page: query.page, pageSize: query.pageSize };
    },
  }),
  route({
    method: 'post',
    path: '/campaigns',
    tag: 'Campaigns',
    summary: 'Create a campaign',
    access: 'ADMIN',
    status: 201,
    body: z.object({
      name: text(150),
      date,
      venue: text(200),
      description: optionalText(1000),
      status: z.enum(CampaignStatus).default('UPCOMING'),
      mandalIds: mandalIds.default([]),
    }),
    response: campaignDetailView,
    handler: async ({ body: { mandalIds, ...data } }) => {
      await requireMandals(mandalIds);
      const { id } = await db.campaign.create({
        data: { ...data, mandals: { create: mandalIds.map((mandalId) => ({ mandalId })) } },
      });
      return loadDetail(id);
    },
  }),
  route({
    method: 'get',
    path: '/campaigns/:id',
    tag: 'Campaigns',
    summary: 'One campaign with its assigned mandals',
    access: 'ADMIN',
    params: idParams,
    response: campaignDetailView,
    handler: ({ params }) => loadDetail(params.id),
  }),
  route({
    method: 'patch',
    path: '/campaigns/:id',
    tag: 'Campaigns',
    summary: 'Edit a campaign, change its status, or record confirmed attendance',
    access: 'ADMIN',
    params: idParams,
    body: z.object({
      name: text(150).optional(),
      date: date.optional(),
      venue: text(200).optional(),
      description: optionalText(1000),
      status: z.enum(CampaignStatus).optional(),
      confirmedAttendance: z.number().int().min(0).max(10_000_000).nullish(),
      mandalIds: mandalIds.optional(),
    }),
    response: campaignDetailView,
    handler: async ({ params: { id }, body: { mandalIds, ...data } }) => {
      if (!(await db.campaign.count({ where: { id } }))) throw notFound('Campaign');
      if (mandalIds) await requireMandals(mandalIds);
      await db.$transaction(async (tx) => {
        await tx.campaign.update({ where: { id }, data });
        if (mandalIds) {
          // Unassigning a mandal stops new entries but keeps the ones it already made.
          await tx.campaignMandal.deleteMany({ where: { campaignId: id, mandalId: { notIn: mandalIds } } });
          await tx.campaignMandal.createMany({
            data: mandalIds.map((mandalId) => ({ campaignId: id, mandalId })),
            skipDuplicates: true,
          });
        }
      });
      return loadDetail(id);
    },
  }),
  route({
    method: 'delete',
    path: '/campaigns/:id/photos',
    tag: 'Data retention',
    summary: 'Permanently delete the photographs of a completed campaign, keeping its records',
    access: 'ADMIN',
    params: idParams,
    handler: async ({ params: { id } }) => {
      const campaign = await db.campaign.findUnique({ where: { id } });
      if (!campaign) throw notFound('Campaign');
      if (campaign.status !== 'COMPLETED') {
        throw conflict('CAMPAIGN_NOT_COMPLETED', 'Complete the campaign before deleting its photographs.');
      }
      await db.vehicleImage.updateMany({
        where: { campaignId: id, purgedAt: null },
        data: { purgedAt: new Date() },
      });
      await removeCampaignImages(id);
    },
  }),
  route({
    method: 'delete',
    path: '/campaigns/:id',
    tag: 'Data retention',
    summary: 'Permanently delete a campaign with all of its vehicles and photographs',
    access: 'ADMIN',
    params: idParams,
    query: z.object({ confirmName: z.string().max(200) }),
    handler: async ({ params: { id }, query }) => {
      const campaign = await db.campaign.findUnique({ where: { id }, include: counts });
      if (!campaign) throw notFound('Campaign');
      if (query.confirmName.trim() !== campaign.name) {
        throw invalid('confirmName', 'NAME_MISMATCH', 'Type the campaign name exactly to confirm.');
      }
      if (campaign.status !== 'COMPLETED' && campaign._count.submissions > 0) {
        throw conflict('CAMPAIGN_NOT_COMPLETED', 'Complete the campaign before deleting it.');
      }
      await db.campaign.delete({ where: { id } });
      await removeCampaignImages(id);
    },
  }),
];
