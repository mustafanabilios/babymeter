import { defineConfig } from 'oxlint'

export default defineConfig({
  plugins: [
    'eslint',
    'import',
    'jsx-a11y',
    'node',
    'oxc',
    'promise',
    'react',
    'react-perf',
    'typescript',
    'unicorn',
    'vitest',
  ],
  env: {
    browser: true,
    node: true,
  },
  ignorePatterns: ['dist/**', '.output/**', 'src/routeTree.gen.ts'],
  options: {
    typeAware: true,
    typeCheck: true,
  },
})
