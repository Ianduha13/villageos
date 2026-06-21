import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    coverage: {
      provider: 'v8',
      reporter: ['text', 'lcov'],
      // Count ALL source files (even un-imported ones) so the thresholds below
      // actually bite the moment feature code lands in Sprints 1-6. Without this,
      // v8 only measures files a test imported, making the gate a silent no-op.
      all: true,
      include: ['apps/**/src/**/*.{js,ts}'],
      exclude: ['**/__tests__/**', '**/*.test.*', '**/*.config.*'],
      thresholds: {
        lines: 80,
        branches: 80,
        functions: 80,
        statements: 80,
        // CCI-v0 is the research signal — hold it to a higher bar (plan §7.4)
        'apps/api/src/metrics/cci*.{js,ts}': {
          lines: 95,
          branches: 95,
          functions: 95,
          statements: 95,
        },
      },
    },
  },
});
