import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    include: ['tests/**/*.test.ts'],
    globalSetup: 'tests/support/global-setup.ts',
    // Runs before each file: gives it its own database and upload folder.
    setupFiles: 'tests/support/isolate.ts',
    testTimeout: 20_000,
    hookTimeout: 30_000,
  },
});
