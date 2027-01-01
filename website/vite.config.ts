import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwind from '@tailwindcss/vite'
import { specification } from './src/developers/contracts/openapi.ts'
import { site } from './src/data/site.ts'

export default defineConfig(({ command, isPreview }) => ({
  base: command === 'build' || isPreview ? site.pathname : '/',
  define: { 'import.meta.env.VITE_SITE_URL': JSON.stringify(site.href) },
  build: { copyPublicDir: true },
  plugins: [
    react(),
    tailwind(),
    {
      name: 'roomsense-draft-spec',
      configureServer(server) {
        server.middlewares.use('/developers/openapi.json', (_req, res) => {
          res.setHeader('Content-Type', 'application/json')
          res.end(JSON.stringify(specification(), null, 2))
        })
      },
    },
  ],
}))
