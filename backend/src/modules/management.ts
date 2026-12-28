import { z } from 'zod';
import { db, isUniqueViolation, withTransaction } from '../db.ts';
import { conflict, invalid, notFound } from '../http/errors.ts';
import { route } from '../http/route.ts';
import {
  idParams,
  namedHi,
  optionalText,
  pageQuery,
  queryBoolean,
  skipTake,
  text,
  timestamp,
} from '../http/schemas.ts';
import { normalizeMobile } from '../lib/identifier.ts';
import { hashPassword, passwordSchema } from '../lib/password.ts';
import { endAllSessions } from './auth.ts';

// --- Mandals ---------------------------------------------------------------

const mandalView = namedHi.extend({
  isActive: z.boolean(),
  president: z.object({ id: z.uuid(), name: z.string() }).nullable(),
});

const activePresident = {
  where: { role: 'MANDAL_PRESIDENT', isActive: true },
  select: { id: true, name: true },
} as const;

type MandalRow = {
  id: string;
  name: string;
  nameHi: string | null;
  isActive: boolean;
  users: { id: string; name: string }[];
};
const toMandalView = ({ id, name, nameHi, isActive, users }: MandalRow) => ({
  id,
  name,
  nameHi,
  isActive,
  president: users[0] ?? null,
});

function rethrowMandal(error: unknown): never {
  if (isUniqueViolation(error)) throw conflict('MANDAL_EXISTS', 'A mandal with this name already exists.');
  throw error;
}

// --- Mandal presidents -----------------------------------------------------

const presidentView = z.object({
  id: z.uuid(),
  name: z.string(),
  username: z.string(),
  mobile: z.string().nullable(),
  isActive: z.boolean(),
  mandal: namedHi.nullable(),
  createdAt: timestamp,
});

const presidentSelect = {
  id: true,
  name: true,
  username: true,
  mobile: true,
  isActive: true,
  createdAt: true,
  mandal: { select: { id: true, name: true, nameHi: true } },
} as const;

const username = z
  .string()
  .trim()
  .toLowerCase()
  .regex(/^[a-z][a-z0-9._]{2,39}$/, 'Use 3-40 letters, numbers, dots or underscores, starting with a letter.');
const mobile = z.string().max(20).nullish();

function parseMobile(value: string | null | undefined): string | null | undefined {
  if (value === undefined) return undefined;
  if (!value?.trim()) return null;
  const parsed = normalizeMobile(value);
  if (!parsed) throw invalid('mobile', 'INVALID_MOBILE', 'Enter a valid 10-digit mobile number.');
  return parsed;
}

function rethrowPresident(error: unknown): never {
  if (isUniqueViolation(error, 'uq_active_president_per_mandal')) {
    throw conflict('MANDAL_HAS_PRESIDENT', 'This mandal already has an active president.');
  }
  if (isUniqueViolation(error, 'users_mobile_key')) {
    throw conflict('MOBILE_TAKEN', 'Another account already uses this mobile number.');
  }
  if (isUniqueViolation(error)) {
    throw conflict('USERNAME_TAKEN', 'Another account already uses this username.');
  }
  throw error;
}

async function requireActiveMandal(id: string): Promise<void> {
  const mandal = await db.mandal.findUnique({ where: { id } });
  if (!mandal?.isActive) throw invalid('mandalId', 'MANDAL_NOT_AVAILABLE', 'Choose an active mandal.');
}

/** Administrator accounts are managed only from the server's command line. */
async function requirePresident(id: string): Promise<void> {
  const found = await db.user.count({ where: { id, role: 'MANDAL_PRESIDENT' } });
  if (!found) throw notFound('Mandal president');
}

// --- Vehicle types ---------------------------------------------------------

export const vehicleTypeView = z.object({
  id: z.uuid(),
  code: z.string(),
  nameEn: z.string(),
  nameHi: z.string(),
  expectedOccupancy: z.number().int(),
  sortOrder: z.number().int(),
  isActive: z.boolean(),
});
const vehicleTypeSelect = {
  id: true,
  code: true,
  nameEn: true,
  nameHi: true,
  expectedOccupancy: true,
  sortOrder: true,
  isActive: true,
} as const;
const occupancy = z.number().int().min(1).max(150);

export const managementRoutes = [
  route({
    method: 'get',
    path: '/mandals',
    tag: 'Mandals',
    summary: 'List mandals',
    access: 'ADMIN',
    paginated: true,
    query: z.object({
      ...pageQuery(500, 100),
      search: z.string().max(100).optional(),
      isActive: queryBoolean.optional(),
    }),
    response: mandalView,
    handler: async ({ query }) => {
      const contains = { contains: query.search ?? '', mode: 'insensitive' } as const;
      const where = {
        isActive: query.isActive,
        ...(query.search ? { OR: [{ name: contains }, { nameHi: contains }] } : {}),
      };
      const [rows, total] = await Promise.all([
        db.mandal.findMany({
          where,
          orderBy: { name: 'asc' },
          include: { users: activePresident },
          ...skipTake(query),
        }),
        db.mandal.count({ where }),
      ]);
      return { items: rows.map(toMandalView), total, page: query.page, pageSize: query.pageSize };
    },
  }),
  route({
    method: 'post',
    path: '/mandals',
    tag: 'Mandals',
    summary: 'Create a mandal',
    access: 'ADMIN',
    status: 201,
    body: z.object({ name: text(100), nameHi: optionalText(100) }),
    response: mandalView,
    handler: async ({ body }) =>
      toMandalView(
        await db.mandal.create({ data: body, include: { users: activePresident } }).catch(rethrowMandal),
      ),
  }),
  route({
    method: 'patch',
    path: '/mandals/:id',
    tag: 'Mandals',
    summary: 'Rename, deactivate or reactivate a mandal',
    access: 'ADMIN',
    params: idParams,
    body: z.object({
      name: text(100).optional(),
      nameHi: optionalText(100),
      isActive: z.boolean().optional(),
    }),
    response: mandalView,
    handler: async ({ params, body }) => {
      if (!(await db.mandal.count({ where: params }))) throw notFound('Mandal');
      const row = await db.mandal
        .update({ where: params, data: body, include: { users: activePresident } })
        .catch(rethrowMandal);
      return toMandalView(row);
    },
  }),

  route({
    method: 'get',
    path: '/users',
    tag: 'Users',
    summary: 'List mandal presidents',
    access: 'ADMIN',
    paginated: true,
    query: z.object({
      ...pageQuery(200, 100),
      search: z.string().max(100).optional(),
      isActive: queryBoolean.optional(),
    }),
    response: presidentView,
    handler: async ({ query }) => {
      const contains = { contains: query.search ?? '', mode: 'insensitive' } as const;
      const where = {
        role: 'MANDAL_PRESIDENT',
        isActive: query.isActive,
        ...(query.search
          ? { OR: [{ name: contains }, { username: contains }, { mobile: contains }, { mandal: { name: contains } }] }
          : {}),
      } as const;
      const [items, total] = await Promise.all([
        db.user.findMany({
          where,
          select: presidentSelect,
          orderBy: [{ isActive: 'desc' }, { name: 'asc' }, { id: 'asc' }],
          ...skipTake(query),
        }),
        db.user.count({ where }),
      ]);
      return { items, total, page: query.page, pageSize: query.pageSize };
    },
  }),
  route({
    method: 'post',
    path: '/users',
    tag: 'Users',
    summary: 'Create a mandal president account',
    access: 'ADMIN',
    status: 201,
    body: z.object({
      name: text(100),
      username,
      mobile,
      password: passwordSchema,
      mandalId: z.uuid(),
    }),
    response: presidentView,
    handler: async ({ body }) => {
      await requireActiveMandal(body.mandalId);
      return db.user
        .create({
          data: {
            name: body.name,
            username: body.username,
            mobile: parseMobile(body.mobile) ?? null,
            mandalId: body.mandalId,
            role: 'MANDAL_PRESIDENT',
            passwordHash: await hashPassword(body.password),
          },
          select: presidentSelect,
        })
        .catch(rethrowPresident);
    },
  }),
  route({
    method: 'patch',
    path: '/users/:id',
    tag: 'Users',
    summary: 'Edit, move, deactivate or reactivate a mandal president',
    access: 'ADMIN',
    params: idParams,
    body: z.object({
      name: text(100).optional(),
      username: username.optional(),
      mobile,
      mandalId: z.uuid().optional(),
      isActive: z.boolean().optional(),
    }),
    response: presidentView,
    handler: async ({ params, body }) => {
      await requirePresident(params.id);
      if (body.mandalId) await requireActiveMandal(body.mandalId);
      const data = { ...body, mobile: parseMobile(body.mobile) };
      return db
        .$transaction(async (tx) => {
          if (body.isActive === false) await endAllSessions(tx, params.id);
          return tx.user.update({ where: params, data, select: presidentSelect });
        })
        .catch(rethrowPresident);
    },
  }),
  route({
    method: 'post',
    path: '/users/:id/reset-password',
    tag: 'Users',
    summary: 'Set a new password and end all sessions of that person',
    access: 'ADMIN',
    params: idParams,
    body: z.object({ password: passwordSchema }),
    handler: async ({ params, body }) => {
      await requirePresident(params.id);
      const passwordHash = await hashPassword(body.password);
      await db.$transaction(async (tx) => {
        await endAllSessions(tx, params.id);
        await tx.user.update({ where: params, data: { passwordHash } });
      });
    },
  }),

  route({
    method: 'get',
    path: '/vehicle-types',
    tag: 'Vehicle types',
    summary: 'List vehicle types; mandal presidents see only active ones',
    access: 'ANY',
    response: z.array(vehicleTypeView),
    handler: ({ user }) =>
      db.vehicleType.findMany({
        where: user.role === 'ADMIN' ? {} : { isActive: true },
        orderBy: [{ sortOrder: 'asc' }, { nameEn: 'asc' }],
        select: vehicleTypeSelect,
      }),
  }),
  route({
    method: 'post',
    path: '/vehicle-types',
    tag: 'Vehicle types',
    summary: 'Add a vehicle type',
    access: 'ADMIN',
    status: 201,
    body: z.object({ nameEn: text(60), nameHi: text(60), expectedOccupancy: occupancy }),
    response: vehicleTypeView,
    handler: async ({ body }) => {
      const code = body.nameEn.toUpperCase().replace(/[^A-Z0-9]+/g, '_').replace(/^_+|_+$/g, '').slice(0, 40);
      if (!code) throw invalid('nameEn', 'VALIDATION_ERROR', 'Enter the English name in English letters.');
      const last = await db.vehicleType.aggregate({ _max: { sortOrder: true } });
      return db.vehicleType
        .create({ data: { ...body, code, sortOrder: (last._max.sortOrder ?? 0) + 10 }, select: vehicleTypeSelect })
        .catch((error: unknown) => {
          if (isUniqueViolation(error)) throw conflict('VEHICLE_TYPE_EXISTS', 'This vehicle type already exists.');
          throw error;
        });
    },
  }),
  route({
    method: 'patch',
    path: '/vehicle-types/:id',
    tag: 'Vehicle types',
    summary: 'Edit a vehicle type; new occupancy applies to campaigns that are not completed',
    access: 'ADMIN',
    params: idParams,
    body: z.object({
      nameEn: text(60).optional(),
      nameHi: text(60).optional(),
      expectedOccupancy: occupancy.optional(),
      isActive: z.boolean().optional(),
    }),
    response: vehicleTypeView,
    handler: async ({ params, body }) => {
      if (!(await db.vehicleType.count({ where: params }))) throw notFound('Vehicle type');
      return withTransaction(async (tx) => {
        const type = await tx.vehicleType.update({ where: params, data: body, select: vehicleTypeSelect });
        if (body.expectedOccupancy !== undefined) {
          await tx.vehicleSubmission.updateMany({
            where: { vehicleTypeId: type.id, campaign: { status: { not: 'COMPLETED' } } },
            data: { expectedOccupancy: type.expectedOccupancy },
          });
        }
        return type;
      });
    },
  }),
];
