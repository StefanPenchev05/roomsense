import console from 'node:console'
import { chromium, webkit } from 'playwright'
import { checkMeasurement } from './measurement.mjs'
import { preview } from 'vite'
import { site } from '../src/data/site.ts'
import { checkPriorities } from './layout.mjs'
const server = await preview({ preview: { host: '127.0.0.1', port: 0, open: false } })
const root = 'http://127.0.0.1:' + server.httpServer.address().port + site.pathname
try {
  for (const engine of [webkit, chromium]) {
    const browser = await engine.launch()
    try {
      for (const reducedMotion of ['reduce', 'no-preference']) {
        console.log(engine.name(), reducedMotion)
        const page = await browser.newPage({
          viewport: { width: 1728, height: 1094 },
          reducedMotion,
        })
        const errors = []
        page.on('pageerror', (error) => errors.push(error))
        page.setDefaultTimeout(9000)
        await page.goto(root, { waitUntil: 'networkidle' })
        await checkPriorities(page)
        await checkMeasurement(page, reducedMotion === 'reduce')
        await page.close()
        if (errors.length) throw errors[0]
      }
    } finally {
      await browser.close()
    }
  }
} finally {
  await server.close()
}
