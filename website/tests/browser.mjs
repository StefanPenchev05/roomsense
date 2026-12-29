/* global document */
import assert from 'node:assert/strict'
import { chromium } from 'playwright'
import { preview } from 'vite'
import { available } from '../src/data/releases.ts'
import { site } from '../src/data/site.ts'
import { team } from '../src/data/team.ts'

const browser = await chromium.launch()
const server = await preview({ preview: { host: '127.0.0.1', port: 0, open: false } })
const root = 'http://127.0.0.1:' + server.httpServer.address().port + site.pathname
const errors = []
async function open(width) {
  const p = await browser.newPage({ viewport: { width, height: 900 }, reducedMotion: 'reduce' })
  p.setDefaultTimeout(12000)
  p.on('pageerror', (error) => errors.push(error.message))
  p.on('console', (message) => {
    if (message.type() === 'error') errors.push(message.text())
  })
  p.on('response', (response) => {
    if (response.status() >= 400) errors.push(response.url())
  })
  await p.goto(root)
  await p.evaluate(() => document.fonts.ready)
  assert.match(await p.title(), /Better rooms/)
  return p
}
async function checkWidth(p) {
  assert.equal(await p.evaluate(() => document.documentElement.scrollWidth), p.viewportSize().width)
}
async function checkTeam(p, lang) {
  const people = p.locator('.person')
  assert.deepEqual(
    await people.getByRole('heading').allTextContents(),
    team.map((member) => member.name),
  )
  assert.deepEqual(
    await people.locator('p:first-of-type').allTextContents(),
    team.map((member) => member.profile[lang].role),
  )
  assert.equal(
    await people.locator('.monogram').count(),
    team.filter((member) => !member.portrait).length,
  )
  await p.locator('.roster').scrollIntoViewIfNeeded()
  const portraits = await people.locator('img').evaluateAll(async (images) => {
    await Promise.all(images.map((image) => image.decode()))
    return images.map((image) => [image.alt, image.getAttribute('src')])
  })
  assert.deepEqual(
    portraits,
    team
      .filter((member) => member.portrait)
      .map((member) => [member.name, site.pathname + member.portrait]),
  )
  await checkWidth(p)
}
try {
  const page = await open(1440)
  await page.getByRole('button', { name: /Humidity/ }).click()
  await page.getByText('Humidity trend').waitFor()
  await page.locator('header').getByText('Features', { exact: true }).first().click()
  await page.getByRole('button', { name: '24 hours' }).click()
  await page.getByText('View readings').click()
  assert.equal(await page.locator('.history tbody tr').count(), 49)
  await page.getByText('View readings').click()
  const winner = page.locator('.winner strong')
  assert.match(await winner.textContent(), /Lab 204/)
  await page.getByRole('slider', { name: 'Noise' }).press('End')
  assert.match(await winner.textContent(), /Studio/)
  await page.getByText('Reset').click()
  assert.match(await winner.textContent(), /Lab 204/)
  await page.getByText('Compare comfort ratings').click()
  await page.locator('.compare table').waitFor()
  await checkTeam(page, 'en')
  await page.getByRole('link', { name: 'Meet the team' }).click()
  await page.locator('.team-page').waitFor()
  await checkTeam(page, 'en')
  await page.locator('header').getByText('Technology', { exact: true }).first().click()
  await page.reload()
  await page.getByRole('button', { name: 'PostgreSQL', exact: true }).click()
  assert.equal(await page.locator('#explanation h3').textContent(), 'PostgreSQL')
  await checkWidth(page)
  await page.close()
  for (const width of [375, 390, 768, 1024, 1920]) {
    const mobile = await open(width)
    await checkWidth(mobile)
    await mobile.getByLabel(/Switch to French/).click()
    await mobile.locator('html[lang=fr]').waitFor()
    await checkTeam(mobile, 'fr')
    await mobile.getByRole('link', { name: 'Découvrir l’équipe' }).click()
    await mobile.locator('.team-page').waitFor()
    await checkTeam(mobile, 'fr')
    if (width < 1000) {
      const menu = mobile.getByRole('button', { name: 'Menu' })
      await menu.click()
      await mobile.keyboard.press('Escape')
      assert.equal(await menu.getAttribute('aria-expanded'), 'false')
      await menu.click()
      await mobile.locator('#nav-panel a').last().click()
    } else await mobile.locator('header .download').click()
    await mobile.locator('.download-page').waitFor()
    await checkWidth(mobile)
    await mobile.reload()
    await mobile.locator('.download-page').waitFor()
    assert.equal(await mobile.locator('.download-page select').first().isVisible(), available)
    if (!available) assert.equal(await mobile.locator('.download-page a').count(), 2)
    await mobile.close()
  }
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
