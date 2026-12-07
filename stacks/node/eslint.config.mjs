// imark-aidlc baseline ESLint flat config. Extend it with your framework's preset
// (angular-eslint, eslint-plugin-react, eslint-plugin-vue, typescript-eslint ...).
import js from '@eslint/js';

export default [
  { ignores: ['dist/**', 'build/**', 'coverage/**', 'node_modules/**', '.angular/**', '.next/**'] },
  js.configs.recommended,
  {
    rules: {
      'no-eval': 'error',
      'no-implied-eval': 'error',
      'no-new-func': 'error',
      'no-console': ['warn', { allow: ['warn', 'error'] }],
      'no-unused-vars': ['error', { argsIgnorePattern: '^_' }],
      eqeqeq: ['error', 'always'],
      complexity: ['warn', 12],
      'max-depth': ['warn', 4],
    },
  },
];
