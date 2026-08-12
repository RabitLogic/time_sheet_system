import { defineConfig } from 'vite'
import rabbita from '@rabbita/vite'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const configDir = path.dirname(fileURLToPath(import.meta.url))

export default defineConfig({
  // 相对路径，便于 Electron 通过 file:// 加载打包产物
  base: './',
  plugins: [
    rabbita({
      // MoonBit 模块根（含 moon.mod）
      moonModDir: path.resolve(configDir, '..'),
      // 主包相对模块根的路径
      main: 'web/main',
    }),
  ],
  server: {
    watch: { usePolling: true },
  },
})
