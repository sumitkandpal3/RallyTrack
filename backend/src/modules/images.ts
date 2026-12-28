import { randomUUID } from 'node:crypto';
import { pipeline } from 'node:stream/promises';
import multer from 'multer';
import { z } from 'zod';
import { config } from '../config.ts';
import { db, isUniqueViolation } from '../db.ts';
import type { AuthUser } from '../http/authenticate.ts';
import { ApiError, conflict, notFound } from '../http/errors.ts';
import { uploadLimit } from '../http/rate-limits.ts';
import { idempotencyKey, route } from '../http/route.ts';
import { idParams, optionalText, queryBoolean } from '../http/schemas.ts';
import { processPhoto } from '../lib/photo.ts';
import { openImage, removeImage, saveImage } from '../lib/storage.ts';
import { openToPresident } from './campaigns.ts';

/** Stops one account from filling the disk with photographs it never submits. */
const MAX_UNUSED_UPLOADS = 30;

const receivePhoto = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: config.MAX_UPLOAD_MB * 1024 * 1024, files: 1, fields: 7, parts: 8, fieldSize: 2048 },
  fileFilter: (_req, file, done) => {
    // A quick first check on the declared type; processPhoto checks the content.
    if (/^image\/(jpeg|png|webp)$/.test(file.mimetype)) done(null, true);
    else done(new ApiError(415, 'INVALID_IMAGE', 'Only JPEG, PNG or WebP photographs are accepted.'));
  },
}).single('photo');

/** Multipart fields arrive as text. An empty one must not turn into zero. */
const decimal = (min: number, max: number) =>
  z
    .string()
    .regex(/^-?\d{1,9}(\.\d{1,15})?$/)
    .transform(Number)
    .pipe(z.number().min(min).max(max));
const deviceTime = z.iso.datetime({ offset: true });

/** What the phone recorded when the photograph was taken. */
const captureFields = z
  .object({
    capturedAt: deviceTime,
    latitude: decimal(-90, 90).optional(),
    longitude: decimal(-180, 180).optional(),
    /** Radius in metres; 0 when the phone did not say. */
    accuracy: decimal(0, 100_000_000).optional(),
    locatedAt: deviceTime.optional(),
    mocked: queryBoolean.optional(),
    address: optionalText(300),
  })
  .superRefine((b, ctx) => {
    const reading = [b.latitude, b.longitude, b.accuracy, b.locatedAt, b.mocked];
    const given = reading.filter((v) => v !== undefined).length;
    if ((given !== 0 && given !== reading.length) || (b.address && given === 0)) {
      ctx.addIssue({ code: 'custom', path: ['latitude'], message: 'Send a complete location or none.' });
    }
  });

const imageView = z.object({ id: z.uuid(), width: z.number().int(), height: z.number().int() });
const toView = (i: { id: string; width: number; height: number }) => ({
  id: i.id,
  width: i.width,
  height: i.height,
});

export async function requireOpenCampaign(user: AuthUser, campaignId: string): Promise<void> {
  if (await db.campaign.count({ where: { id: campaignId, ...openToPresident(user) } })) return;
  // The same answer for "closed", "not assigned" and "does not exist".
  throw conflict('CAMPAIGN_NOT_OPEN', 'This campaign is not open for your mandal.');
}

export const imageRoutes = [
  route({
    method: 'post',
    path: '/campaigns/:id/images',
    tag: 'Photographs',
    summary: 'Upload a vehicle photograph with its capture time and location, then use its id in a submission',
    access: 'MANDAL_PRESIDENT',
    status: 201,
    params: idParams,
    idempotent: true,
    consumes: 'multipart/form-data',
    body: captureFields,
    middleware: [
      uploadLimit,
      // Refuse before reading megabytes from a slow connection.
      async (req, res, next) => {
        await requireOpenCampaign(res.locals.user, idParams.safeParse(req.params).data?.id ?? randomUUID());
        idempotencyKey(req);
        next();
      },
      receivePhoto,
    ],
    response: imageView,
    handler: async ({ req, params, user, body }) => {
      const key = idempotencyKey(req);
      const mine = { uploadedById_idempotencyKey: { uploadedById: user.id, idempotencyKey: key } };
      const existing = await db.vehicleImage.findUnique({ where: mine });
      if (existing) return toView(existing);

      if (!req.file) throw new ApiError(422, 'PHOTO_REQUIRED', 'Take a photograph of the vehicle.');
      const unused = await db.vehicleImage.count({ where: { uploadedById: user.id, submissionId: null } });
      if (unused >= MAX_UNUSED_UPLOADS) {
        throw new ApiError(429, 'TOO_MANY_UNUSED_UPLOADS', 'Too many photographs were uploaded but not submitted.');
      }

      const photo = await processPhoto(req.file.buffer);
      const id = randomUUID();
      // File first, row second: a crash in between leaves only a stray file,
      // which the cleanup job removes, never a row that points at nothing.
      await saveImage(params.id, id, photo);
      try {
        const row = await db.vehicleImage.create({
          data: {
            id,
            campaignId: params.id,
            uploadedById: user.id,
            mimeType: 'image/jpeg',
            sizeBytes: photo.full.length,
            width: photo.width,
            height: photo.height,
            sha256: photo.sha256,
            idempotencyKey: key,
            capturedAt: body.capturedAt,
            latitude: body.latitude,
            longitude: body.longitude,
            accuracyM: body.accuracy,
            locatedAt: body.locatedAt,
            isMocked: body.mocked,
            address: body.address,
          },
        });
        return toView(row);
      } catch (error) {
        await removeImage(params.id, id);
        if (!isUniqueViolation(error)) throw error;
        // The same upload arrived twice at once and the other one finished first.
        return toView(await db.vehicleImage.findUniqueOrThrow({ where: mine }));
      }
    },
  }),
  route({
    method: 'get',
    path: '/images/:id',
    tag: 'Photographs',
    summary: 'Photograph file; mandal presidents can open only their own',
    access: 'ANY',
    params: idParams,
    query: z.object({ size: z.enum(['full', 'thumb']).default('full') }),
    produces: 'image/jpeg',
    handler: async ({ params, query, user, res }) => {
      const image = await db.vehicleImage.findUnique({ where: params });
      // 404 rather than 403, so ids cannot be probed.
      if (!image || (user.role !== 'ADMIN' && image.uploadedById !== user.id)) throw notFound('Photograph');
      if (image.purgedAt) throw new ApiError(410, 'PHOTO_DELETED', 'This photograph has been deleted.');
      const file = await openImage(image.campaignId, image.id, query.size);
      if (!file) throw notFound('Photograph');
      res.set({
        'Content-Type': 'image/jpeg',
        'Content-Length': String(file.bytes),
        'Content-Disposition': 'inline',
        'Cache-Control': 'private, no-store',
      });
      await pipeline(file.stream, res).catch((error: NodeJS.ErrnoException) => {
        // The phone went offline or left the screen: not a server fault.
        if (error.code !== 'ERR_STREAM_PREMATURE_CLOSE') throw error;
      });
    },
  }),
];
