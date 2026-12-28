import { createHash } from 'node:crypto';
import { z } from 'zod';
import { db, lockKeys, type Tx, withTransaction } from '../db.ts';
import { AuditAction, SubmissionFlag, SubmissionStatus } from '../generated/prisma/enums.ts';
import type { Prisma } from '../generated/prisma/client.ts';
import type { AuthUser } from '../http/authenticate.ts';
import { ApiError, conflict, invalid, notFound } from '../http/errors.ts';
import { idempotencyKey, route } from '../http/route.ts';
import {
  idParams,
  named,
  namedHi,
  optionalText,
  pageQuery,
  queryBoolean,
  skipTake,
  text,
  timestamp,
} from '../http/schemas.ts';
import { EVIDENCE_FLAGS, evidenceFlags, type PhotoEvidence, statusFor } from '../lib/evidence.ts';
import { parseRegistration, type Registration } from '../lib/registration.ts';

// --- Views -----------------------------------------------------------------

const photoView = z.object({ id: z.uuid(), available: z.boolean() });
export const submissionView = z.object({
  id: z.uuid(),
  registrationNumber: z.string(),
  status: z.enum(SubmissionStatus),
  flags: z.array(z.enum(SubmissionFlag)),
  reviewNote: z.string().nullable(),
  reportedPassengers: z.number().int().nullable(),
  expectedOccupancy: z.number().int(),
  remarks: z.string().nullable(),
  version: z.number().int(),
  createdAt: timestamp,
  updatedAt: timestamp,
  campaign: named.extend({ status: z.string() }),
  mandal: namedHi,
  vehicleType: z.object({ id: z.uuid(), nameEn: z.string(), nameHi: z.string() }),
  submittedBy: named,
  photo: photoView.nullable(),
});
const auditView = z.object({
  id: z.uuid(),
  action: z.enum(AuditAction),
  fromStatus: z.enum(SubmissionStatus).nullable(),
  toStatus: z.enum(SubmissionStatus),
  note: z.string().nullable(),
  changes: z.record(z.string(), z.unknown()).nullable(),
  createdAt: timestamp,
  actor: named,
});
/** Opened one entry at a time, so a list never hands out everyone's coordinates. */
const photoDetailView = photoView.extend({
  /** Server clock. */
  submittedAt: timestamp.nullable(),
  /** Phone clock; null for photographs taken before this was recorded. */
  capturedAt: timestamp.nullable(),
  location: z
    .object({
      latitude: z.number(),
      longitude: z.number(),
      /** Radius in metres; 0 when the phone did not say. */
      accuracyM: z.number(),
      locatedAt: timestamp,
      mocked: z.boolean(),
      address: z.string().nullable(),
    })
    .nullable(),
});
const detailView = submissionView.extend({
  photo: photoDetailView.nullable(),
  /** Administrator only: other entries in this campaign with the same vehicle number. */
  matches: z.array(submissionView).optional(),
  history: z.array(auditView).optional(),
});

const include = {
  campaign: { select: { id: true, name: true, status: true } },
  mandal: { select: { id: true, name: true, nameHi: true } },
  vehicleType: { select: { id: true, nameEn: true, nameHi: true } },
  submittedBy: { select: { id: true, name: true } },
  images: { where: { supersededAt: null }, select: { id: true, purgedAt: true } },
} as const satisfies Prisma.VehicleSubmissionInclude;

type Row = Prisma.VehicleSubmissionGetPayload<{ include: typeof include }>;

export function toSubmissionView(row: Row) {
  const photo = row.images[0];
  return {
    id: row.id,
    registrationNumber: row.registrationNumber,
    status: row.status,
    flags: row.flags,
    reviewNote: row.reviewNote,
    reportedPassengers: row.reportedPassengers,
    expectedOccupancy: row.expectedOccupancy,
    remarks: row.remarks,
    version: row.version,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    campaign: row.campaign,
    mandal: row.mandal,
    vehicleType: row.vehicleType,
    submittedBy: row.submittedBy,
    photo: photo ? { id: photo.id, available: !photo.purgedAt } : null,
  };
}

async function photoDetail(imageId: string | undefined) {
  if (!imageId) return null;
  const photo = await db.vehicleImage.findUniqueOrThrow({ where: { id: imageId } });
  const { latitude, longitude, accuracyM, locatedAt, isMocked, address } = photo;
  return {
    id: photo.id,
    available: !photo.purgedAt,
    submittedAt: photo.submittedAt,
    capturedAt: photo.capturedAt,
    location:
      latitude === null ? null : { latitude, longitude, accuracyM, locatedAt, mocked: isMocked, address },
  };
}

/** Presidents reach only entries they made for the mandal they hold now. */
export const visibleTo = (user: AuthUser): Prisma.VehicleSubmissionWhereInput =>
  user.role === 'ADMIN' ? {} : { submittedById: user.id, mandalId: user.mandalId ?? '' };

export async function recentSubmissions(where: Prisma.VehicleSubmissionWhereInput, take: number) {
  const rows = await db.vehicleSubmission.findMany({
    where,
    include,
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    take,
  });
  return rows.map(toSubmissionView);
}

async function loadDetail(user: AuthUser, id: string) {
  const row = await db.vehicleSubmission.findFirst({ where: { id, ...visibleTo(user) }, include });
  if (!row) throw notFound('Vehicle entry');
  const view = { ...toSubmissionView(row), photo: await photoDetail(row.images[0]?.id) };
  if (user.role !== 'ADMIN') return view;

  const [matches, history] = await Promise.all([
    recentSubmissions({ campaignId: row.campaignId, registrationKey: row.registrationKey, id: { not: id } }, 50),
    db.verificationAuditLog.findMany({
      where: { submissionId: id },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true,
        action: true,
        fromStatus: true,
        toStatus: true,
        note: true,
        changes: true,
        createdAt: true,
        actor: { select: { id: true, name: true } },
      },
    }),
  ]);
  return { ...view, matches, history };
}

// --- Duplicate and suspicion rules -----------------------------------------

const vehicleLock = (campaignId: string, key: string) => `vehicle:${campaignId}:${key}`;

function requireRegistration(input: string): Registration {
  const registration = parseRegistration(input);
  if (!registration) {
    throw invalid('registrationNumber', 'INVALID_REGISTRATION', 'Enter a valid vehicle number, such as UK04AB1234.');
  }
  return registration;
}

interface Photo extends PhotoEvidence {
  sha256: string;
  submittedAt: Date;
}

interface Candidate {
  campaignId: string;
  registration: { key: string; unusual: boolean };
  reportedPassengers: number | null;
  expectedOccupancy: number;
  photo: Photo | null;
  /** The entry being corrected, when it is not a new one. */
  self?: { id: string; createdAt: Date; keyChanged: boolean };
}

/** The caller must hold the vehicle lock, or two entries could both look like the first. */
async function findFlags(tx: Tx, c: Candidate): Promise<SubmissionFlag[]> {
  const flags: SubmissionFlag[] = [];
  const others: Prisma.VehicleSubmissionWhereInput = {
    campaignId: c.campaignId,
    ...(c.self ? { id: { not: c.self.id } } : {}),
  };

  // Rejected entries no longer claim the vehicle. An entry corrected without
  // changing its number keeps its place ahead of later flagged entries.
  const claims: Prisma.VehicleSubmissionWhereInput =
    c.self && !c.self.keyChanged
      ? {
          status: { not: 'REJECTED' },
          OR: [{ createdAt: { lt: c.self.createdAt } }, { status: { in: ['PENDING', 'APPROVED'] } }],
        }
      : { status: { not: 'REJECTED' } };
  if (await tx.vehicleSubmission.count({ where: { ...others, registrationKey: c.registration.key, ...claims } })) {
    flags.push('DUPLICATE_REGISTRATION');
  }

  if (
    c.photo &&
    (await tx.vehicleImage.count({
      where: {
        campaignId: c.campaignId,
        sha256: c.photo.sha256,
        submissionId: { not: null },
        ...(c.self ? { NOT: { submissionId: c.self.id } } : {}),
      },
    }))
  ) {
    flags.push('DUPLICATE_PHOTO');
  }
  if (c.registration.unusual) flags.push('UNUSUAL_REGISTRATION');
  if (c.reportedPassengers !== null && c.reportedPassengers > c.expectedOccupancy * 2) {
    flags.push('HIGH_PASSENGER_COUNT');
  }
  if (c.photo) flags.push(...evidenceFlags(c.photo, c.photo.submittedAt));
  return flags;
}

async function requireVehicleType(tx: Tx, id: string, mustBeActive = true): Promise<number> {
  // Shared lock: an occupancy change waits for us, then updates this entry too.
  const [type] = await tx.$queryRaw<{ expected_occupancy: number; is_active: boolean }[]>`
    SELECT expected_occupancy, is_active FROM vehicle_types WHERE id = ${id}::uuid FOR SHARE`;
  if (!type || (mustBeActive && !type.is_active)) {
    throw invalid('vehicleTypeId', 'VEHICLE_TYPE_NOT_AVAILABLE', 'Choose a vehicle type from the list.');
  }
  return type.expected_occupancy;
}

/** Shared lock: the campaign cannot be completed halfway through a submission. */
async function requireOpenCampaign(tx: Tx, campaignId: string, mandalId: string | null): Promise<void> {
  const open = await tx.$queryRaw<unknown[]>`
    SELECT 1 FROM campaigns c
    JOIN campaign_mandals cm ON cm.campaign_id = c.id AND cm.mandal_id = ${mandalId}::uuid
    JOIN mandals m ON m.id = cm.mandal_id AND m.is_active
    WHERE c.id = ${campaignId}::uuid AND c.status = 'ACTIVE'
    FOR SHARE OF c`;
  if (open.length === 0) throw conflict('CAMPAIGN_NOT_OPEN', 'This campaign is not open for your mandal.');
}

/** Locks an uploaded photograph for this entry and stamps it with the server's time. */
async function requireFreshImage(tx: Tx, user: AuthUser, campaignId: string, imageId: string): Promise<Photo> {
  const found = await tx.$queryRaw<unknown[]>`
    SELECT 1 FROM vehicle_images
    WHERE id = ${imageId}::uuid AND uploaded_by_id = ${user.id}::uuid AND campaign_id = ${campaignId}::uuid
      AND submission_id IS NULL AND purged_at IS NULL
    FOR UPDATE`;
  if (found.length === 0) throw conflict('PHOTO_NOT_AVAILABLE', 'The photograph must be uploaded again.');
  const submittedAt = new Date();
  const image = await tx.vehicleImage.update({ where: { id: imageId }, data: { submittedAt } });
  return { ...image, submittedAt };
}

// --- Create ----------------------------------------------------------------

const passengers = z.number().int().min(1).max(150).nullish();
const createBody = z.object({
  campaignId: z.uuid(),
  imageId: z.uuid(),
  registrationNumber: z.string().min(1).max(40),
  vehicleTypeId: z.uuid(),
  reportedPassengers: passengers,
  remarks: optionalText(500),
});

async function createSubmission(user: AuthUser, key: string, body: z.output<typeof createBody>) {
  const registration = requireRegistration(body.registrationNumber);
  const reportedPassengers = body.reportedPassengers ?? null;
  const remarks = body.remarks ?? null;
  // The photo id is left out: a retry may have had to upload the photo again.
  const requestHash = createHash('sha256')
    .update(JSON.stringify([body.campaignId, registration.number, body.vehicleTypeId, reportedPassengers, remarks]))
    .digest('hex');

  return withTransaction(async (tx) => {
    await lockKeys(tx, [`submit:${user.id}:${key}`]);
    const previous = await tx.vehicleSubmission.findUnique({
      where: { submittedById_idempotencyKey: { submittedById: user.id, idempotencyKey: key } },
    });
    if (previous) {
      if (previous.requestHash === requestHash) return { id: previous.id, created: false };
      throw conflict('ALREADY_SUBMITTED', 'This entry was already received with different details.', {
        submissionId: previous.id,
      });
    }

    await requireOpenCampaign(tx, body.campaignId, user.mandalId);
    const expectedOccupancy = await requireVehicleType(tx, body.vehicleTypeId);
    const photo = await requireFreshImage(tx, user, body.campaignId, body.imageId);

    await lockKeys(tx, [vehicleLock(body.campaignId, registration.key)]);
    const flags = await findFlags(tx, {
      campaignId: body.campaignId,
      registration,
      reportedPassengers,
      expectedOccupancy,
      photo,
    });
    const status = statusFor(flags);
    const { id } = await tx.vehicleSubmission.create({
      data: {
        campaignId: body.campaignId,
        mandalId: user.mandalId as string,
        submittedById: user.id,
        vehicleTypeId: body.vehicleTypeId,
        registrationNumber: registration.number,
        registrationKey: registration.key,
        reportedPassengers,
        expectedOccupancy,
        remarks,
        status,
        flags,
        idempotencyKey: key,
        requestHash,
        auditLogs: { create: { actorId: user.id, action: 'SUBMITTED', toStatus: status } },
      },
    });
    await tx.vehicleImage.update({ where: { id: body.imageId }, data: { submissionId: id } });
    return { id, created: true };
  });
}

// --- Correct ---------------------------------------------------------------

const stale = () => conflict('STALE_VERSION', 'This entry has changed. Check the latest details and try again.');

const correctBody = z.object({
  version: z.number().int(),
  registrationNumber: z.string().min(1).max(40).optional(),
  vehicleTypeId: z.uuid().optional(),
  reportedPassengers: passengers,
  remarks: optionalText(500),
  imageId: z.uuid().optional(),
});

/** Locks the vehicle, then the row, and returns the row exactly as it is now. */
async function lockSubmission(tx: Tx, id: string, version: number, extraKey?: string) {
  const seen = await tx.vehicleSubmission.findUniqueOrThrow({ where: { id } });
  await lockKeys(tx, [
    vehicleLock(seen.campaignId, seen.registrationKey),
    ...(extraKey ? [vehicleLock(seen.campaignId, extraKey)] : []),
  ]);
  await tx.$queryRaw`SELECT id FROM vehicle_submissions WHERE id = ${id}::uuid FOR UPDATE`;
  const row = await tx.vehicleSubmission.findUniqueOrThrow({ where: { id }, include });
  if (row.version !== version) throw stale();
  return row;
}

async function correctSubmission(user: AuthUser, id: string, body: z.output<typeof correctBody>) {
  const isAdmin = user.role === 'ADMIN';
  const found = await db.vehicleSubmission.findFirst({ where: { id, ...visibleTo(user) } });
  if (!found) throw notFound('Vehicle entry');
  if (isAdmin && (body.imageId || body.reportedPassengers !== undefined || body.remarks !== undefined)) {
    // What the mandal president reported stays theirs.
    throw new ApiError(422, 'NOT_EDITABLE', 'Administrators can correct only the vehicle number and type.');
  }
  const registration = body.registrationNumber ? requireRegistration(body.registrationNumber) : null;

  await withTransaction(async (tx) => {
    // Same lock order as creation: campaign, type, image, vehicle, row.
    if (!isAdmin) await requireOpenCampaign(tx, found.campaignId, user.mandalId);
    const typeId = body.vehicleTypeId ?? found.vehicleTypeId;
    const typeChanged = typeId !== found.vehicleTypeId;
    const currentOccupancy = await requireVehicleType(tx, typeId, typeChanged);
    const newPhoto = body.imageId ? await requireFreshImage(tx, user, found.campaignId, body.imageId) : null;
    const row = await lockSubmission(tx, id, body.version, registration?.key);
    // The type was read before the lock; an unchanged version proves it is still current.
    if (row.vehicleTypeId !== found.vehicleTypeId) throw stale();
    if (!isAdmin && (row.status === 'APPROVED' || row.status === 'REJECTED')) {
      throw conflict('ALREADY_REVIEWED', 'This entry has already been reviewed and cannot be changed.');
    }

    const next = registration ?? {
      number: row.registrationNumber,
      key: row.registrationKey,
      unusual: parseRegistration(row.registrationNumber)?.unusual ?? true,
    };
    const reportedPassengers =
      body.reportedPassengers === undefined ? row.reportedPassengers : body.reportedPassengers;
    const remarks = body.remarks === undefined ? row.remarks : body.remarks;
    const expectedOccupancy = typeChanged ? currentOccupancy : row.expectedOccupancy;
    const currentImage = row.images[0];
    const currentPhoto =
      currentImage && (await tx.vehicleImage.findUniqueOrThrow({ where: { id: currentImage.id } }));
    const photo =
      newPhoto ??
      (currentPhoto ? { ...currentPhoto, submittedAt: currentPhoto.submittedAt ?? currentPhoto.createdAt } : null);

    const flags = await findFlags(tx, {
      campaignId: row.campaignId,
      registration: next,
      reportedPassengers,
      expectedOccupancy,
      photo,
      self: { id, createdAt: row.createdAt, keyChanged: next.key !== row.registrationKey },
    });
    const status = statusFor(flags);

    const changes: Record<string, { from: unknown; to: unknown }> = {};
    const note = (field: string, from: unknown, to: unknown) => {
      if (from !== to) changes[field] = { from, to };
    };
    note('registrationNumber', row.registrationNumber, next.number);
    note('vehicleTypeId', row.vehicleTypeId, typeId);
    note('reportedPassengers', row.reportedPassengers, reportedPassengers);
    note('remarks', row.remarks, remarks);
    if (body.imageId) note('photo', currentImage?.id ?? null, body.imageId);

    if (body.imageId) {
      // The earlier photograph is kept as evidence.
      await tx.vehicleImage.updateMany({
        where: { submissionId: id, supersededAt: null },
        data: { supersededAt: new Date() },
      });
      await tx.vehicleImage.update({ where: { id: body.imageId }, data: { submissionId: id } });
    }
    await tx.vehicleSubmission.update({
      where: { id },
      data: {
        registrationNumber: next.number,
        registrationKey: next.key,
        vehicleTypeId: typeId,
        reportedPassengers,
        expectedOccupancy,
        remarks,
        status,
        flags,
        reviewNote: null,
        version: { increment: 1 },
        auditLogs: {
          create: {
            actorId: user.id,
            action: 'CORRECTED',
            fromStatus: row.status,
            toStatus: status,
            changes: changes as Prisma.InputJsonObject,
          },
        },
      },
    });
  });
  return loadDetail(user, id);
}

// --- Verify ----------------------------------------------------------------

type Decision = 'APPROVED' | 'REJECTED' | 'NEEDS_CORRECTION';

const ALLOWED_FROM: Record<Decision, readonly SubmissionStatus[]> = {
  APPROVED: ['PENDING', 'FLAGGED', 'NEEDS_CORRECTION', 'REJECTED'],
  REJECTED: ['PENDING', 'FLAGGED', 'NEEDS_CORRECTION', 'APPROVED'],
  NEEDS_CORRECTION: ['PENDING', 'FLAGGED'],
};

async function decide(user: AuthUser, id: string, decision: Decision, version: number, note: string | null) {
  if (!(await db.vehicleSubmission.count({ where: { id } }))) throw notFound('Vehicle entry');
  await withTransaction(async (tx) => {
    const row = await lockSubmission(tx, id, version);
    if (!ALLOWED_FROM[decision].includes(row.status)) {
      throw conflict('NOT_ALLOWED_NOW', 'This action is not possible for the current status.');
    }
    if (decision === 'NEEDS_CORRECTION' && row.campaign.status !== 'ACTIVE') {
      throw conflict('CAMPAIGN_NOT_ACTIVE', 'Corrections are possible only while the campaign is active.');
    }

    if (decision === 'APPROVED') {
      const rivals = await tx.vehicleSubmission.findMany({
        where: {
          campaignId: row.campaignId,
          registrationKey: row.registrationKey,
          id: { not: id },
          status: { in: ['APPROVED', 'PENDING'] },
        },
      });
      const approved = rivals.find((r) => r.status === 'APPROVED');
      if (approved) {
        throw conflict('VEHICLE_ALREADY_APPROVED', 'This vehicle is already approved in this campaign.', {
          submissionId: approved.id,
        });
      }
      // The administrator chose this entry, so the other claim becomes the duplicate.
      for (const rival of rivals) {
        await tx.vehicleSubmission.update({
          where: { id: rival.id },
          data: {
            status: 'FLAGGED',
            flags: [...new Set([...rival.flags, SubmissionFlag.DUPLICATE_REGISTRATION])],
            version: { increment: 1 },
            auditLogs: {
              create: { actorId: user.id, action: 'AUTO_FLAGGED', fromStatus: rival.status, toStatus: 'FLAGGED' },
            },
          },
        });
      }
    }

    await tx.vehicleSubmission.update({
      where: { id },
      data: {
        status: decision,
        reviewNote: note,
        version: { increment: 1 },
        auditLogs: {
          create: {
            actorId: user.id,
            action: decision === 'NEEDS_CORRECTION' ? 'CORRECTION_REQUESTED' : decision,
            fromStatus: row.status,
            toStatus: decision,
            note,
          },
        },
      },
    });
  });
  return loadDetail(user, id);
}

// --- Routes ----------------------------------------------------------------

const decisionRoute = (action: string, decision: Decision, summary: string, noteRequired: boolean) =>
  route({
    method: 'post',
    path: `/submissions/:id/${action}`,
    tag: 'Verification',
    summary,
    access: 'ADMIN',
    params: idParams,
    body: z.object({
      /** The version the administrator was looking at. */
      version: z.number().int(),
      note: noteRequired ? text(500) : optionalText(500),
    }),
    response: detailView,
    handler: ({ user, params, body }) => decide(user, params.id, decision, body.version, body.note ?? null),
  });

export const submissionRoutes = [
  route({
    method: 'post',
    path: '/submissions',
    tag: 'Vehicle submissions',
    summary: 'Register a vehicle; repeating the same request returns the same entry',
    access: 'MANDAL_PRESIDENT',
    status: 201,
    idempotent: true,
    body: createBody,
    response: detailView,
    handler: async ({ user, body, req, res }) => {
      const { id, created } = await createSubmission(user, idempotencyKey(req), body);
      if (!created) res.set('Idempotent-Replay', 'true');
      return loadDetail(user, id);
    },
  }),
  route({
    method: 'get',
    path: '/submissions',
    tag: 'Vehicle submissions',
    summary: 'List entries, newest first; mandal presidents see only their own',
    access: 'ANY',
    paginated: true,
    query: z.object({
      ...pageQuery(),
      campaignId: z.uuid().optional(),
      mandalId: z.uuid().optional(),
      vehicleTypeId: z.uuid().optional(),
      status: z.enum(SubmissionStatus).optional(),
      search: z.string().max(40).optional(),
      /** Only entries whose photograph has a location or time warning. */
      photoWarning: queryBoolean.optional(),
    }),
    response: submissionView,
    handler: async ({ user, query }) => {
      const search = query.search?.toUpperCase().replace(/[^A-Z0-9]/g, '');
      const where: Prisma.VehicleSubmissionWhereInput = {
        // AND keeps a president's own scope even when a mandalId filter is sent.
        AND: [
          visibleTo(user),
          {
            campaignId: query.campaignId,
            mandalId: query.mandalId,
            vehicleTypeId: query.vehicleTypeId,
            status: query.status,
            ...(query.photoWarning ? { flags: { hasSome: [...EVIDENCE_FLAGS] } } : {}),
            ...(search ? { registrationNumber: { contains: search } } : {}),
          },
        ],
      };
      const [rows, total] = await Promise.all([
        db.vehicleSubmission.findMany({
          where,
          include,
          orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
          ...skipTake(query),
        }),
        db.vehicleSubmission.count({ where }),
      ]);
      return { items: rows.map(toSubmissionView), total, page: query.page, pageSize: query.pageSize };
    },
  }),
  route({
    method: 'get',
    path: '/submissions/:id',
    tag: 'Vehicle submissions',
    summary: 'One entry with its photograph details; administrators also get matching entries and the audit history',
    access: 'ANY',
    params: idParams,
    response: detailView,
    handler: ({ user, params }) => loadDetail(user, params.id),
  }),
  route({
    method: 'patch',
    path: '/submissions/:id',
    tag: 'Vehicle submissions',
    summary: 'Correct an entry; it is checked for duplicates again and returns to review',
    access: 'ANY',
    params: idParams,
    body: correctBody,
    response: detailView,
    handler: ({ user, params, body }) => correctSubmission(user, params.id, body),
  }),
  decisionRoute('approve', 'APPROVED', 'Approve an entry', false),
  decisionRoute('reject', 'REJECTED', 'Reject an entry, with a reason', true),
  decisionRoute('request-correction', 'NEEDS_CORRECTION', 'Ask the mandal president to correct an entry', true),
];
