import { OpenAPIRegistry, OpenApiGeneratorV3, extendZodWithOpenApi } from '@asteasolutions/zod-to-openapi';
import { z } from 'zod';

extendZodWithOpenApi(z);

export const registry = new OpenAPIRegistry();

// Register common schemas
registry.registerComponent('securitySchemes', 'BearerAuth', {
  type: 'http',
  scheme: 'bearer',
  bearerFormat: 'JWT',
});

export const errorSchema = registry.register(
  'Error',
  z.object({
    error: z.object({
      code: z.string(),
      message: z.string(),
      details: z.unknown().optional(),
    }),
  }),
);

export function generateOpenApiDocument() {
  const generator = new OpenApiGeneratorV3(registry.definitions);
  return generator.generateDocument({
    openapi: '3.0.0',
    info: {
      title: 'CoreCraft API',
      version: '1.0.0',
      description: 'CoreCraft home-services marketplace — REST API',
    },
    servers: [{ url: '/api/v1', description: 'V1' }],
    tags: [
      { name: 'health', description: 'Service health' },
      { name: 'auth', description: 'OTP authentication' },
      { name: 'catalogue', description: 'Public service catalogue' },
      { name: 'customer', description: 'Customer operations' },
      { name: 'professional', description: 'Professional operations' },
      { name: 'admin', description: 'Admin operations' },
    ],
  });
}
