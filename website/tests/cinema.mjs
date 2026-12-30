/* global document, scrollBy, innerHeight, scrollY, getComputedStyle */
import assert from 'node:assert/strict'

// Sample the actual pinned scroll ranges rather than waiting on fixed delays.
async function seek(page, selector, progress) {
  await page.locator(selector).evaluate((el, n) => {
    scrollBy(0, el.getBoundingClientRect().top + (el.offsetHeight - innerHeight) * n)
  }, progress)
}
async function opacity(page, selector, visible) {
  await page.waitForFunction(
    ([selector, visible]) =>
      Array.from(document.querySelectorAll(selector)).every(
        (el) => Number(getComputedStyle(el).opacity) === (visible ? 1 : 0),
      ),
    [selector, visible],
  )
}

export async function checkCinema(page, root) {
  await page.locator('.hero.directed').waitFor()
  await opacity(page, '.anchor-point', false)
  await page.locator('.scroll-cue a').click()
  await opacity(page, '.anchor-point', true)
  await page.waitForFunction(
    () => scrollY > 560 && !document.documentElement.classList.contains('lenis-scrolling'),
  )
  await seek(page, '.hero', 0.96)
  await opacity(page, '.app-stage .tile', true)
  await page.getByRole('button', { name: /Humidity/ }).click()
  await page.getByText('Humidity trend').waitFor()
  await seek(page, '.hero', 0)
  await opacity(page, '.anchor-point', false)
  await opacity(page, '.app-stage .tile', false)
  await page.locator('.scroll-cue a').focus()
  await page.keyboard.press('Tab')
  await page.waitForFunction(() => scrollY > 1050)
  await page.keyboard.press('Shift+Tab')
  await page.waitForFunction(() => scrollY === 0)
  await page.locator('.see-how').click()
  await page.waitForFunction(
    () =>
      !document.documentElement.classList.contains('lenis-scrolling') &&
      Math.abs(document.querySelector('#how').getBoundingClientRect().top - 80) < 2,
  )
  // The last chapter completes at center 61%, after the list bottom enters view.
  await page
    .locator('.sequence .explain')
    .last()
    .evaluate((el) => el.scrollIntoView({ block: 'center' }))
  await opacity(page, '.result strong', true)
  await opacity(page, '.frame-2', true)
  await seek(page, '.sequence', 0)
  await opacity(page, '.frame-0', true)
  await opacity(page, '.frame-1, .frame-2', false)
  await page.locator('#flow.following').waitFor()
  const nodes = page.locator('.flow button')
  for (const i of [0, 1, 2, 3, 4, 5, 6, 7, 3, 0]) {
    await seek(page, '#flow', (i + 0.5) / 8)
    await page.waitForFunction(
      (index) =>
        document.querySelectorAll('.flow button')[index].getAttribute('aria-pressed') === 'true',
      i,
    )
  }
  await nodes.nth(5).click()
  await seek(page, '#flow', 1)
  await page.locator('.resume').waitFor()
  assert.equal(await page.locator('#explanation h3').textContent(), 'PostgreSQL')
  await page.locator('.resume').click()
  await page.getByRole('heading', { name: 'Flutter desktop' }).waitFor()
  await page.locator('.language').click()
  await page.getByRole('heading', { name: 'Bureau Flutter' }).waitFor()
  await page.locator('.language').click()
  await page.setViewportSize({ width: 768, height: 1024 })
  await page.locator('.hero.directed').waitFor({ state: 'detached' })
  await opacity(page, '.anchor-point', true)
  await page.setViewportSize({ width: 1440, height: 900 })
  await page.locator('.hero.directed').waitFor()
  await page.goto(root + '#features')
  await page.reload()
  await page.locator('.hero.directed').waitFor()
  // Both lazy demos change the height above the next scroll destination.
  // Wait for the real content before checking the anchor and leaving Features.
  await page.locator('#history .history').waitFor()
  await page.locator('#ranking .donut').waitFor()
  await page.waitForFunction(
    () => Math.abs(document.querySelector('#features').getBoundingClientRect().top - 80) < 5,
  )
}

export async function checkFallback(browser, root) {
  const page = await browser.newPage({
    javaScriptEnabled: false,
    viewport: { width: 1440, height: 900 },
  })
  await page.goto(root)
  assert.equal(await page.locator('.hero.directed,.sequenced,.following').count(), 0)
  for (const selector of ['.reading', '.decision-frame', '.person', '.closing h2']) {
    for (const item of await page.locator(selector).all()) assert.ok(await item.isVisible())
  }
  await page.getByText(/Mosquitto routes/).waitFor()
  await page.close()
}

export async function checkTouch(browser, root) {
  const page = await browser.newPage({
    viewport: { width: 390, height: 844 },
    hasTouch: true,
    isMobile: true,
  })
  await page.goto(root, { waitUntil: 'networkidle' })
  await page.locator('.scroll-cue a').tap()
  assert.equal(await page.locator('.directed').count(), 0)
  await page.locator('.app-stage .tile').last().tap()
  await page.getByText('Noise trend').waitFor()
  await page.locator('.toggle').tap()
  await page.locator('#nav-panel a').nth(1).tap()
  await page.getByRole('button', { name: '24 hours' }).tap()
  await page.locator('.flow button').nth(5).tap()
  assert.equal(await page.locator('#explanation h3').textContent(), 'PostgreSQL')
  await page.close()
}
