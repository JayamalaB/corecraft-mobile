// @ts-check
import tseslint from '@typescript-eslint/eslint-plugin';
import tsparser from '@typescript-eslint/parser';

const sharedRules = {
  ...tseslint.configs['recommended'].rules,
  '@typescript-eslint/no-unused-vars': ['error', { argsIgnorePattern: '^_' }],
  '@typescript-eslint/explicit-function-return-type': 'off',
  '@typescript-eslint/no-explicit-any': 'warn',
  'no-console': 'warn',
};

export default [
  {
    files: ['src/**/*.ts'],
    languageOptions: {
      parser: tsparser,
      parserOptions: {
        project: 'F:/corecraft-mobile/server/tsconfig.json',
      },
    },
    plugins: { '@typescript-eslint': tseslint },
    rules: sharedRules,
  },
  {
    files: ['tests/**/*.ts', 'scripts/**/*.ts'],
    languageOptions: {
      parser: tsparser,
      parserOptions: {
        project: 'F:/corecraft-mobile/server/tsconfig.test.json',
      },
    },
    plugins: { '@typescript-eslint': tseslint },
    rules: sharedRules,
  },
];
