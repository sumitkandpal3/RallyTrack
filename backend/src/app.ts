import { randomUUID } from 'node:crypto';
import express, { type ErrorRequestHandler, type Express } from 'express';
import helmet from 'helmet';
import { MulterError } from 'multer';
import { pinoHttp } from 'pino-http';
import swaggerUi from 'swagger-ui-express';
import { config } from './config.ts';
import { db } from './db.ts';
import { ApiError } from './http/errors.ts';
import { buildOpenApi } from './http/openapi.ts';
import { createRateLimits } from './http/rate-limits.ts';
import { guard, type RouteDefinition, toHandler } from './http/route.ts';
import { logger } from './logger.ts';
import { authRoutes } from './modules/auth.ts';
import { campaignRoutes } from './modules/campaigns.ts';
import { dashboardRoutes } from './modules/dashboard.ts';
import { imageRoutes } from './modules/images.ts';
import { managementRoutes } from './modules/management.ts';
import { submissionRoutes } from './modules/submissions.ts';

/** Turns known library errors into API errors; anything else stays a 500. */
function toApiError(error: unknown): ApiError | null {
  if (error instanceof ApiError) return error;
  if (error instanceof MulterError) {
    return error.code === 'LIMIT_FILE_SIZE'
      ? new ApiError(413, 'IMAGE_TOO_LARGE', `The photograph is larger than ${config.MAX_UPLOAD_MB} MB.`)
      : new ApiError(400, 'INVALID_UPLOAD', 'The upload was not valid.');
  }
  // body-parser and multipart parsing errors: malformed, truncated or oversized.
  const status = (error as { status?: unknown } | null)?.status;
  if (typeof status === 'number' && status >= 400 && status < 500) {
    return new ApiError(status, 'BAD_REQUEST', 'The request could not be read.');
  }
  return null;
}

export function createApp(): Express {
  const app = express();
  const limits = createRateLimits();
  const routes: RouteDefinition[] = [
    ...authRoutes(limits),
    ...managementRoutes,
    ...campaignRoutes,
    ...imageRoutes,
    ...submissionRoutes,
    ...dashboardRoutes,
  ];

  app.disable('x-powered-by');
  app.set('trust proxy', config.TRUST_PROXY_HOPS);
  app.use(helmet());
  app.use(
    pinoHttp({
      logger,
      genReqId: () => randomUUID(),
      autoLogging: { ignore: (req) => req.url === '/health' },
      // No query string: searches contain vehicle registration numbers.
      serializers: {
        req: (req) => ({ id: req.id, method: req.method, path: String(req.url).split('?')[0] }),
        res: (res) => ({ statusCode: res.statusCode }),
      },
    }),
  );

  app.get('/health', async (_req, res) => {
    const healthy = await db.$queryRaw`SELECT 1`.then(
      () => true,
      () => false,
    );
    res.status(healthy ? 200 : 503).json({ status: healthy ? 'ok' : 'unavailable' });
  });

  const api = express.Router();
  api.use(limits.general);
  if (config.ENABLE_API_DOCS) {
    const spec = buildOpenApi(routes);
    api.get('/openapi.json', (_req, res) => void res.json(spec));
    api.use('/docs', swaggerUi.serve, swaggerUi.setup(spec));
  }
  const json = express.json({ limit: '100kb' });
  for (const route of routes) {
    api[route.method](
      route.path,
      guard(route.access),
      ...(route.consumes ? [] : [json]),
      ...(route.middleware ?? []),
      toHandler(route),
    );
  }
  app.use('/api/v1', api);

  app.use((_req, _res, next) => next(new ApiError(404, 'NOT_FOUND', 'This address does not exist.')));

  const onError: ErrorRequestHandler = (error, req, res, _next) => {
    const known = toApiError(error);
    if (!known) req.log.error({ err: error }, 'request failed');
    if (res.headersSent) {
      res.destroy();
      return;
    }
    const e = known ?? new ApiError(500, 'INTERNAL_ERROR', 'Something went wrong. Please try again.');
    res.status(e.status).json({
      error: {
        code: e.code,
        message: e.message,
        ...(e.details === undefined ? {} : { details: e.details }),
        requestId: String(req.id),
      },
    });
  };
  app.use(onError);
  return app;
}
