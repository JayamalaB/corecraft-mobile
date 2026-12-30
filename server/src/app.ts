import express from 'express';
import helmet from 'helmet';
import cors from 'cors';
import pinoHttp from 'pino-http';
import { env } from './config/env.js';
import { requestId } from './shared/middleware/requestId.js';
import { errorHandler, notFound } from './shared/middleware/errorHandler.js';
import { logger } from './shared/utils/logger.js';
import apiRouter from './routes/index.js';
import filesRouter from './routes/files.js';
import { FILES_URL_PATH } from './modules/files/files.service.js';
import { generateOpenApiDocument } from './docs/registry.js';

export function createApp() {
  const app = express();

  // On the VPS, Apache (same machine) forwards requests to us, so every request comes
  // from 127.0.0.1. Trusting the local proxy makes req.ip the real client IP (from the
  // X-Forwarded-For header) — otherwise the per-IP OTP limit would count all users together.
  app.set('trust proxy', 'loopback');

  // Security
  app.use(helmet());
  app.use(
    cors({
      origin: env.CORS_ORIGINS.split(','),
      credentials: true,
    }),
  );

  // Logging
  app.use(pinoHttp({ logger }));

  // Request ID
  app.use(requestId);

  // Body parsing
  app.use(express.json({ limit: '1mb' }));
  app.use(express.urlencoded({ extended: true }));

  // API routes (health check: GET /api/v1/public/health)
  app.use('/api/v1', apiRouter);

  // Uploaded files (KYC photos): https://chat.neuralarc.com/server/uploads/kyc/<name>
  app.use(FILES_URL_PATH, filesRouter);

  // OpenAPI docs
  app.get('/api/docs.json', (_req, res) => {
    res.json(generateOpenApiDocument());
  });
  app.get('/api/docs', (_req, res) => {
    // Relative, so it also works under a sub-path (chat.neuralarc.com/corecraft/api/docs).
    const spec = `docs.json`;
    res.send(`<!DOCTYPE html>
<html>
  <head>
    <title>CoreCraft API Docs</title>
    <meta charset="utf-8"/>
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css">
  </head>
  <body>
    <div id="swagger-ui"></div>
    <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js"></script>
    <script>
      SwaggerUIBundle({ url: '${spec}', dom_id: '#swagger-ui', presets: [SwaggerUIBundle.presets.apis] });
    </script>
  </body>
</html>`);
  });

  // 404 + error handler
  app.use(notFound);
  app.use(errorHandler);

  return app;
}
