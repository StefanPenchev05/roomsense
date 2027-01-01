/* global document,navigator */
import assert from 'node:assert/strict'
import { chromium, webkit } from 'playwright'
import { preview } from 'vite'
import { site } from '../src/data/site.ts'
import { pages } from '../src/developers/content/pages.ts'
import { ids, reference, operations } from '../src/developers/contracts/api.ts'
import { languages } from '../src/developers/examples/requests.ts'

export async function checkDevelopers(browser, root) {
  const errors = []
  const context = await browser.newContext({
    viewport: { width: 1440, height: 940 },
    reducedMotion: 'reduce',
  })
  const p = await context.newPage()
  p.setDefaultTimeout(7500)
  p.on('pageerror', (err) => errors.push(p.url() + ' ' + err.message))
  p.on('console', (m) => {
    if (['warning', 'error'].includes(m.type())) errors.push(m.text())
  })
  p.on('request', (req) => {
    if (!req.url().startsWith(root) && !req.url().startsWith('data:')) errors.push(req.url())
  })
  p.on('response', (r) => {
    if (r.status() >= 400) errors.push(r.url())
  })
  const doc = root + 'developers/'
  const visit = async (slug) => {
    const r = await p.goto(doc + (slug ? slug + '/' : ''))
    assert.ok([200, 304].includes(r.status()))
    await p.evaluate(() => document.fonts.ready)
  }
  const title = p.locator('main h1')
  const switchLang = p.locator('.language')
  const fit = async () => {
    assert.equal(
      await p.evaluate(() => document.documentElement.scrollWidth),
      p.viewportSize().width,
      p.url(),
    )
    assert.equal(await p.locator('vite-error-overlay').count(), 0)
  }
  await p.goto(root)
  await p.locator('.wide a[href$="/developers/"]').click()
  await p.locator('.d-hero').waitFor()
  await p.locator('.d-console .d-tabs button').nth(2).click()
  assert.equal(JSON.parse(await p.locator('.d-console pre').textContent()).metric, 'co2')
  await p.locator('.d-console-footer a').click()
  await p.waitForURL(/playground.*op=latest/)
  await p.reload()
  await p.waitForFunction(() => document.querySelector('[name=endpoint]')?.value === 'latest')
  assert.match(await p.locator('[name=room] option:checked').innerText(), /Studio B/)
  await visit('')
  await p.locator('.d-metrics button').nth(2).click()
  assert.match(await p.locator('figcaption').innerText(), /ppm/)
  await p.locator('.d-hero .d-primary').click()
  await p.waitForURL(doc + 'quickstart/')
  const rail = p.locator('.d-rail')
  const gettingStarted = rail.locator('summary').first()
  await gettingStarted.focus()
  await p.keyboard.press('Enter')
  assert.equal(await rail.locator('[aria-current]').isVisible(), false)
  await p.keyboard.press('Enter')
  await rail.getByText('Authentication', { exact: true }).click()
  await p.waitForURL(doc + 'authentication/')
  await rail.getByText('Quickstart', { exact: true }).click()
  await p.locator('.d-wide-toc a[href$="#authenticate"]').click()
  await p.waitForFunction(() => document.activeElement?.id === 'authenticate')
  assert.ok(await p.locator('#authenticate').evaluate((el) => el.getBoundingClientRect().top >= 64))
  await p.keyboard.press('Control+k')
  const field = p.locator('dialog[open] input')
  await field.fill('missing-entry-99999')
  await p.locator('.d-empty').waitFor()
  await field.fill('ppm')
  await p.locator('.d-hits mark').first().waitFor()
  await field.fill('INVALID_RESOLUTION')
  assert.equal(await p.locator('.d-hits mark').first().textContent(), 'INVALID_RESOLUTION')
  await p.keyboard.press('ArrowDown')
  await p.keyboard.press('Enter')
  await p.waitForURL(doc + 'errors/')
  await p.keyboard.press('Meta+k')
  await field.fill('/rooms/{id}/measurements/latest')
  await p.keyboard.press('Enter')
  await p.waitForURL(doc + reference('latest') + '/')
  const sidebar = p.locator('.d-context')
  assert.ok(
    await sidebar
      .locator('pre')
      .last()
      .evaluate((pre) => pre.clientHeight > 120 && pre.scrollWidth < pre.clientWidth * 2),
  )
  for (const language of languages) {
    await sidebar.getByTitle(language, { exact: true }).click()
    assert.ok((await sidebar.locator('pre').first().textContent()).includes('ROOMSENSE_API_KEY'))
  }
  await sidebar.locator('select').last().selectOption('401')
  assert.match(await sidebar.locator('pre').last().textContent(), /MISSING_KEY/)
  if (browser.browserType() === chromium) {
    await context.grantPermissions(['clipboard-write', 'clipboard-read'])
    await p.locator('.d-endpoint .d-copy').click()
    assert.equal(
      await p.evaluate(() => navigator.clipboard.readText()),
      await p.locator('.d-endpoint code').first().textContent(),
    )
    for (const index of [0, 1]) {
      await sidebar.locator('.d-copy').nth(index).click()
      await sidebar.getByText('Copied').first().waitFor()
      assert.equal(
        await p.evaluate(() => navigator.clipboard.readText()),
        await sidebar.locator('pre').nth(index).textContent(),
      )
    }
  }
  const wrap = sidebar.getByRole('button', { name: 'Wrap lines' }).first()
  await wrap.click()
  assert.equal(await wrap.getAttribute('aria-pressed'), 'false')
  assert.ok(
    await sidebar
      .locator('pre')
      .first()
      .evaluate((pre) => pre.scrollWidth > pre.clientWidth),
  )
  await p.locator('.d-tree summary').first().click()
  await p.locator('.d-tree summary').nth(1).click()
  await p.locator('.d-tree').getByText('room_id', { exact: true }).waitFor()
  await p.locator('.d-launch').click()
  const endpoint = p.locator('[name=endpoint]')
  assert.equal(await endpoint.inputValue(), 'latest')
  await p.reload()
  await p.waitForFunction(() => document.querySelector('[name=endpoint]')?.value === 'latest')
  const run = async (status) => {
    await p.locator('button[type=submit]').click()
    await p.locator('#result b').waitFor()
    assert.match(await p.locator('#result').innerText(), new RegExp('^' + status))
    return JSON.parse(await p.locator('.d-results pre').last().textContent())
  }
  for (const id of ids) {
    await endpoint.selectOption(id)
    await run(200)
    assert.ok((await p.locator('.d-config>a').textContent()).includes(operations[id].resource))
  }
  await p.locator('.d-request').getByText('Code', { exact: true }).click()
  assert.match(await p.locator('.d-request pre').innerText(), /ROOMSENSE_API_KEY/)
  await p.locator('.d-request').getByText('Headers', { exact: true }).click()
  assert.match(await p.locator('.d-request pre').innerText(), /Authorization: Bearer/)
  await endpoint.selectOption('history')
  await p.locator('.d-request').getByRole('button', { name: 'Auth', exact: true }).click()
  const scenario = p.locator('[name=scenario]')
  for (const [key, status] of [
    ['MISSING_KEY', 401],
    ['INVALID_KEY', 401],
    ['INSUFFICIENT_SCOPE', 403],
    ['ROOM_NOT_FOUND', 404],
    ['RESTRICTED_METRIC', 403],
    ['RATE_LIMITED', 429],
  ]) {
    await scenario.selectOption(key)
    assert.equal((await run(status)).code, key)
  }
  await p.locator('.d-results').getByText('Headers', { exact: true }).click()
  assert.match(await p.locator('.d-results pre').textContent(), /Retry-After: 1/)
  await scenario.selectOption('normal')
  await p.locator('.d-request').getByText('Parameters', { exact: true }).click()
  await p.locator('[name=limit]').fill('2')
  const first = await run(200)
  assert.equal(first.data.length, 2)
  await p.locator('.d-results').getByText('Tree', { exact: true }).click()
  await p.locator('.d-json summary').nth(2).click()
  await p.locator('.d-json').getByText('value', { exact: true }).first().waitFor()
  await p.locator('.d-results').getByText('Chart', { exact: true }).click()
  await p.locator('.d-results figure').waitFor()
  const slider = p.locator('.d-trend input')
  await slider.press('Home')
  assert.equal(await slider.inputValue(), '0')
  await p.setViewportSize({ width: 390, height: 844 })
  assert.ok(await p.locator('.d-plot').evaluate((plot) => plot.scrollWidth <= plot.clientWidth + 1))
  await fit()
  await p.setViewportSize({ width: 1440, height: 940 })
  await p.getByRole('button', { name: 'Next page' }).click()
  assert.equal(await p.locator('[name=cursor]').inputValue(), first.meta.next_cursor)
  await p.locator('[name=to]').fill('2027-01-01T10:00')
  assert.equal((await run(400)).code, 'INVALID_RANGE')
  await endpoint.selectOption('aggregate')
  await p.locator('[name=interval]').selectOption('60')
  assert.equal((await run(400)).code, 'INVALID_RESOLUTION')
  await p.locator('[name=interval]').selectOption('900')
  assert.equal((await run(200)).data.length, 4)
  await visit('publication')
  const demo = p.locator('.d-demo')
  await demo.getByText(/Publishable/).waitFor()
  await demo.locator('[type=time]').fill('12:07')
  await demo.getByText(/Waiting for release/).waitFor()
  await demo.locator('select').last().selectOption('private')
  await demo.getByText(/Access denied/).waitFor()
  await visit(reference('aggregate'))
  assert.equal(await demo.locator('tbody tr').count(), 4)
  await demo.locator('select').last().selectOption('300')
  assert.equal(await demo.locator('tbody tr').count(), 11)
  await demo.locator('[name=metric]').selectOption('noise')
  const buckets = JSON.parse(await sidebar.locator('pre').last().textContent()).data
  assert.equal(buckets.length, 11)
  assert.ok(buckets.every((r) => r.metric === 'noise' && r.value === r.max))
  assert.match(await sidebar.locator('pre').first().textContent(), /interval=300/)
  await visit('pagination')
  await demo.getByText('Next page').click()
  await demo.getByText('Page 2').waitFor()
  await visit('rate-limits')
  await demo.getByText('Send 10').click()
  await demo.getByText('Send 1', { exact: true }).click()
  await demo.getByText(/429/).waitFor()
  await demo.getByText('+1 s').click()
  await demo.getByText('Send 1', { exact: true }).click()
  await demo.getByText(/200 OK/).waitFor()
  for (const page of pages) {
    await visit(page.slug)
    assert.match(await p.title(), /Developers/)
    if (page.slug) assert.equal(await title.textContent(), page.title[0])
    await fit()
    await p.setViewportSize({ width: 375, height: 812 })
    await p.reload()
    await switchLang.click()
    await p.locator('html[lang=fr]').waitFor()
    if (page.slug) assert.equal(await title.textContent(), page.title[1])
    await fit()
    await p.setViewportSize({ width: 1440, height: 940 })
  }
  await p.setViewportSize({ width: 390, height: 844 })
  await p.locator('.d-mobile').click()
  await p.keyboard.press('Escape')
  await p.locator('dialog[open]').waitFor({ state: 'hidden' })
  assert.ok(await p.locator('.d-mobile').evaluate((el) => document.activeElement === el))
  await p.locator('.d-mobile').click()
  await p.locator('dialog[open]').getByText('Simulateur API').click()
  await p.locator('.d-work').waitFor()
  await fit()
  assert.equal(await title.textContent(), 'Simulateur API')
  await p.emulateMedia({ reducedMotion: 'no-preference' })
  await visit('api-reference')
  for (const width of [390, 768, 1024, 1440, 1920]) {
    await p.setViewportSize({ width, height: 860 })
    await fit()
  }
  await context.close()
  assert.deepEqual(errors, [])
}

if (import.meta.main) {
  const server = await preview({ preview: { host: '127.0.0.1', port: 0, open: false } })
  try {
    for (const engine of [chromium, webkit]) {
      const browser = await engine.launch()
      try {
        await checkDevelopers(
          browser,
          'http://127.0.0.1:' + server.httpServer.address().port + site.pathname,
        )
      } finally {
        await browser.close()
      }
    }
  } finally {
    await server.close()
  }
}
