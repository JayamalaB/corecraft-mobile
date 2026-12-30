import express from 'express';
import helmet from 'helmet';
import cors from 'cors';
import path from 'path';
import pinoHttp from 'pino-http';
import { env } from './config/env.js';
import { requestId } from './shared/middleware/requestId.js';
import { errorHandler, notFound } from './shared/middleware/errorHandler.js';
import { logger } from './shared/utils/logger.js';
import apiRouter from './routes/index.js';
import { generateOpenApiDocument } from './docs/registry.js';

export function createApp() {
  const app = express();

  // Trust reverse proxy (nginx on VPS) so req.protocol returns 'https'
  app.set('trust proxy', true);

  // Serve uploaded files — allow cross-origin image loads from web app
  app.use('/uploads', express.static(path.join(process.cwd(), 'uploads'), {
    setHeaders: (res) => {
      res.set('Access-Control-Allow-Origin', '*');
    },
  }));

  // Security
  app.use(helmet());
  const allowedOrigins = env.CORS_ORIGINS.split(',').map((o) => o.trim());
  app.use(
    cors({
      origin: (origin, cb) => {
        // Allow requests with no origin (mobile apps, curl) and all localhost in dev
        if (!origin || /^http:\/\/localhost(:\d+)?$/.test(origin)) {
          return cb(null, true);
        }
        if (allowedOrigins.includes(origin)) return cb(null, true);
        cb(new Error(`CORS: origin ${origin} not allowed`));
      },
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

  // API routes
  app.use('/api/v1', apiRouter);

  // OpenAPI docs
  app.get('/api/docs.json', (_req, res) => {
    res.json(generateOpenApiDocument());
  });
  app.get('/api/docs', (_req, res) => {
    const spec = `/api/docs.json`;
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
