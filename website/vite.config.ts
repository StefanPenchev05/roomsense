import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwind from '@tailwindcss/vite'
import { site } from './src/data/site.ts'

export default defineConfig(({ command, isPreview }) => ({
  base: command === 'build' || isPreview ? site.pathname : '/',
  define: { 'import.meta.env.VITE_SITE_URL': JSON.stringify(site.href) },
  build: { copyPublicDir: true },
  plugins: [react(), tailwind()],
}))
