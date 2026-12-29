import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwind from '@tailwindcss/vite'
import { site } from './src/data/site.ts'

export default defineConfig(({ command, isPreview }) => ({
  base: command === 'build' || isPreview ? site.pathname : '/',
  plugins: [react(), tailwind()],
}))
