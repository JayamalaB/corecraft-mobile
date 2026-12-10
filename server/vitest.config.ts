import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    globals: true,
    setupFiles: ['./tests/setup.ts'],
    environment: 'node',
    testTimeout: 30000,
    hookTimeout: 30000,
    env: {
      NODE_ENV: 'test',
      MONGO_URI: 'mongodb://localhost:27017/corecraft_test',
      REDIS_URL: 'redis://localhost:6379',
      JWT_ACCESS_SECRET: 'test_access_secret_at_least_32_characters_long',
      JWT_REFRESH_SECRET: 'test_refresh_secret_at_least_32_characters_long',
      CORS_ORIGINS: 'http://localhost:3000',
      MIN_CUSTOMER_APP_VERSION: '1.0.0',
      MIN_PROFESSIONAL_APP_VERSION: '1.0.0',
    },
  },
});
