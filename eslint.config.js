import js from '@eslint/js';
import globals from 'globals';

export default [
  js.configs.recommended, // ESLint's built-in recommended rules
  {
    files: ['**/*.mjs'],
    languageOptions: {
      ecmaVersion: 'latest',
      sourceType: 'module',
      globals: { ...globals.browser } // document, window, localStorage, fetch...
    },
    rules: {
      'no-unused-vars': 'warn',
      'no-var': 'error',
      'prefer-const': 'warn',
      eqeqeq: 'error'
    }
  }
];