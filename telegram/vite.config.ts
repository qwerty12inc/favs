import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

const CATALOG =
  'https://firebasestorage.googleapis.com/v0/b/favs-85f44.appspot.com/o/catalog%2Fcatalog.json?alt=media'

export default defineConfig({
  plugins: [react()],
  server: {
    // In production /api/catalog is a Cloudflare Pages Function (functions/api/catalog.ts).
    proxy: {
      '/api/catalog': {
        target: 'https://firebasestorage.googleapis.com',
        changeOrigin: true,
        rewrite: () => new URL(CATALOG).pathname + '?alt=media',
      },
    },
  },
})
