import { defineConfig } from 'oxfmt'

export default defineConfig({
  jsxSingleQuote: true,
  semi: false,
  singleQuote: true,
  sortImports: {
    groups: [
      'builtin',
      'external',
      ['internal', 'subpath'],
      ['parent', 'sibling', 'index'],
      'style',
    ],
    newlinesBetween: true,
  },
  ignorePatterns: ['dist/**', '.output/**', 'src/routeTree.gen.ts'],
})
