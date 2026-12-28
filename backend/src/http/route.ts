import type { Request, RequestHandler, Response } from 'express';
import { z } from 'zod';
import { config } from '../config.ts';
import type { UserRole } from '../generated/prisma/enums.ts';
import { type AuthUser, authenticate } from './authenticate.ts';
import { ApiError, forbidden } from './errors.ts';

type Access = 'PUBLIC' | 'ANY' | UserRole;
type Parsed<S> = S extends z.ZodType ? z.output<S> : undefined;

interface Context<P, Q, B, A extends Access> {
  params: Parsed<P>;
  query: Parsed<Q>;
  body: Parsed<B>;
  user: A extends 'PUBLIC' ? undefined : AuthUser;
  req: Request;
  res: Response;
}

export interface RouteDefinition {
  method: 'get' | 'post' | 'patch' | 'delete';
  path: string;
  tag: string;
  summary: string;
  access: Access;
  params?: z.ZodType;
  query?: z.ZodType;
  body?: z.ZodType;
  response?: z.ZodType;
  status?: number;
  paginated?: boolean;
  idempotent?: boolean;
  /** Set for routes that stream a file or accept multipart data. */
  produces?: string;
  consumes?: string;
  middleware?: RequestHandler[];
  handler: (context: never) => Promise<unknown>;
}

export interface Page<T> {
  items: T[];
  total: number;
  page: number;
  pageSize: number;
}

/** Declares an endpoint once: access rule, validation, docs and handler together. */
export function route<
  A extends Access,
  P extends z.ZodType | undefined = undefined,
  Q extends z.ZodType | undefined = undefined,
  B extends z.ZodType | undefined = undefined,
>(
  definition: Omit<RouteDefinition, 'params' | 'query' | 'body' | 'access' | 'handler'> & {
    access: A;
    params?: P;
    query?: Q;
    body?: B;
    handler: (context: Context<P, Q, B, A>) => Promise<unknown>;
  },
): RouteDefinition {
  return definition as unknown as RouteDefinition;
}

function parse(schema: z.ZodType | undefined, value: unknown): unknown {
  if (!schema) return undefined;
  const result = schema.safeParse(value ?? {});
  if (result.success) return result.data;
  const details = result.error.issues.map((i) => ({ field: i.path.join('.'), message: i.message }));
  throw new ApiError(422, 'VALIDATION_ERROR', 'Some details are missing or not valid.', details);
}

/** Access is checked before any body parsing, so strangers cannot make the server do work. */
export function guard(access: Access): RequestHandler {
  return async (req, res, next) => {
    if (access !== 'PUBLIC') {
      const user = await authenticate(req);
      if (access !== 'ANY' && user.role !== access) throw forbidden();
      res.locals.user = user;
    }
    next();
  };
}

export function toHandler(definition: RouteDefinition): RequestHandler {
  return async (req, res) => {
    const result = await definition.handler({
      params: parse(definition.params, req.params),
      query: parse(definition.query, req.query),
      body: parse(definition.body, req.body),
      user: res.locals.user,
      req,
      res,
    } as never);

    if (definition.produces) return;
    if (definition.paginated) {
      const { items, ...meta } = result as Page<unknown>;
      checkResponse(definition, items);
      res.status(definition.status ?? 200).json({ data: items, meta });
      return;
    }
    checkResponse(definition, result);
    res.status(definition.status ?? 200).json({ data: result ?? null });
  };
}

/** In tests, fail loudly if a response drifts from the documented schema. */
function checkResponse(definition: RouteDefinition, data: unknown): void {
  if (config.NODE_ENV !== 'test' || !definition.response) return;
  const schema = definition.paginated ? z.array(definition.response) : definition.response;
  const result = schema.safeParse(JSON.parse(JSON.stringify(data)));
  if (!result.success) {
    throw new Error(`${definition.method} ${definition.path} breaks its schema: ${result.error.message}`);
  }
}

export function idempotencyKey(req: Request): string {
  const result = z.uuid().safeParse(req.get('Idempotency-Key'));
  if (!result.success) {
    throw new ApiError(400, 'IDEMPOTENCY_KEY_REQUIRED', 'Send a UUID in the Idempotency-Key header.');
  }
  return result.data.toLowerCase();
}
