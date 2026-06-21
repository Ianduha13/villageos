import js from '@eslint/js';
import security from 'eslint-plugin-security';

export default [
  { ignores: ['node_modules', 'coverage', 'dist', 'build', '.husky/_'] },
  js.configs.recommended,
  security.configs.recommended,
  {
    languageOptions: { ecmaVersion: 2023, sourceType: 'module' },
  },
  {
    // CommonJS config files (e.g. .lintstagedrc.cjs) use module.exports/require.
    files: ['**/*.cjs'],
    languageOptions: {
      sourceType: 'commonjs',
      globals: {
        module: 'readonly',
        require: 'readonly',
        process: 'readonly',
        __dirname: 'readonly',
      },
    },
  },
];
