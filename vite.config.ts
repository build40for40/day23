import { fileURLToPath, URL } from 'node:url'

import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

export default defineConfig({
  base: '/day23/',
  build: {
    outDir: 'dist/day23',
  },
  server: {
    host: true,
    proxy: {
      '/day23/api': 'http://localhost:8787',
    },
  },
  plugins: [vue()],
  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url)),
    },
  },
})
