import { z } from 'zod';
import type { RouteDefinition } from './route.ts';

type Json = Record<string, unknown>;

function schemaOf(schema: z.ZodType, io: 'input' | 'output'): Json {
  const { $schema: _, ...json } = z.toJSONSchema(schema, { io, unrepresentable: 'any' }) as Json;
  return json;
}

function parameters(schema: z.ZodType | undefined, location: 'path' | 'query'): Json[] {
  if (!schema) return [];
  const json = schemaOf(schema, 'input') as { properties?: Record<string, Json>; required?: string[] };
  return Object.entries(json.properties ?? {}).map(([name, property]) => ({
    name,
    in: location,
    required: location === 'path' || (json.required ?? []).includes(name),
    schema: property,
  }));
}

const errorResponse = (description: string) => ({
  description,
  content: { 'application/json': { schema: { $ref: '#/components/schemas/Error' } } },
});

function successContent(route: RouteDefinition): Json {
  if (route.produces) return { [route.produces]: { schema: { type: 'string', format: 'binary' } } };
  const item = route.response ? schemaOf(route.response, 'output') : { type: 'null' };
  const properties: Json = route.paginated
    ? { data: { type: 'array', items: item }, meta: { $ref: '#/components/schemas/PageMeta' } }
    : { data: item };
  return { 'application/json': { schema: { type: 'object', required: Object.keys(properties), properties } } };
}

function operation(route: RouteDefinition): Json {
  const protectedRoute = route.access !== 'PUBLIC';
  const fields = route.body && (schemaOf(route.body, 'input') as { properties?: Json; required?: string[] });
  const content = route.consumes
    ? {
        [route.consumes]: {
          schema: {
            ...fields,
            type: 'object',
            required: ['photo', ...(fields?.required ?? [])],
            properties: { photo: { type: 'string', format: 'binary' }, ...fields?.properties },
          },
        },
      }
    : fields && { 'application/json': { schema: fields } };
  return {
    tags: [route.tag],
    summary: route.summary,
    description: `Access: ${{ PUBLIC: 'public', ANY: 'any signed-in user', ADMIN: 'administrator', MANDAL_PRESIDENT: 'mandal president' }[route.access]}.`,
    security: protectedRoute ? [{ bearer: [] }] : [],
    parameters: [
      ...parameters(route.params, 'path'),
      ...parameters(route.query, 'query'),
      ...(route.idempotent
        ? [{ name: 'Idempotency-Key', in: 'header', required: true, schema: { type: 'string', format: 'uuid' } }]
        : []),
    ],
    ...(content ? { requestBody: { required: true, content } } : {}),
    responses: {
      [String(route.status ?? 200)]: { description: 'Success', content: successContent(route) },
      ...(protectedRoute
        ? { 401: errorResponse('Not signed in, or the session ended'), 403: errorResponse('Not allowed') }
        : {}),
      ...(route.params ? { 404: errorResponse('Not found') } : {}),
      ...(route.method === 'get' ? {} : { 409: errorResponse('Conflicts with the current state') }),
      ...(route.body || route.query ? { 422: errorResponse('Invalid details') } : {}),
      429: errorResponse('Too many requests'),
    },
  };
}

/** Built from the same definitions that serve requests, so the docs cannot go stale. */
export function buildOpenApi(routes: RouteDefinition[]): Json {
  const paths: Record<string, Json> = {};
  for (const route of routes) {
    const path = route.path.replace(/:(\w+)/g, '{$1}');
    paths[path] = { ...paths[path], [route.method]: operation(route) };
  }
  return {
    openapi: '3.1.0',
    info: { title: 'RallyTrack API', version: '1.0.0', description: 'Campaign vehicle management.' },
    servers: [{ url: '/api/v1' }],
    paths,
    components: {
      securitySchemes: { bearer: { type: 'http', scheme: 'bearer', bearerFormat: 'JWT' } },
      schemas: {
        PageMeta: schemaOf(
          z.object({ total: z.number().int(), page: z.number().int(), pageSize: z.number().int() }),
          'output',
        ),
        Error: schemaOf(
          z.object({
            error: z.object({
              code: z.string(),
              message: z.string(),
              details: z.unknown().optional(),
              requestId: z.string(),
            }),
          }),
          'output',
        ),
      },
    },
  };
}
