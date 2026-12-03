import tailwindcss from '@tailwindcss/vite'
import { tanstackStart } from '@tanstack/react-start/plugin/vite'
import viteReact from '@vitejs/plugin-react'
import { nitro } from 'nitro/vite'
import { defineConfig } from 'vite'

const config = defineConfig({
  resolve: { tsconfigPaths: true },
  plugins: [
    // Prerendering is done by prerender.mjs after the build; the built-in one never
    // starts the server it crawls under nitro v3 and silently emits no HTML.
    tanstackStart({ prerender: { enabled: false } }),
    nitro({ rollupConfig: { external: [/^@sentry\//] } }),
    tailwindcss(),
    viteReact(),
  ],
})

export default config
