/* global document */
import { checkDevelopers } from './developers.mjs'
import { checkCinema, checkFallback, checkTouch } from './cinema.mjs'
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
async function open(width, reducedMotion = 'reduce') {
  const p = await browser.newPage({ viewport: { width, height: 900 }, reducedMotion })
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
async function checkRoles(p, lang) {
  const fr = lang === 'fr'
  const section = p.locator('#roles')
  const names = fr
    ? ['Administrateur', 'Opérateur', 'Lecteur']
    : ['Administrator', 'Operator', 'Viewer']
  const matrix = section.getByRole('table', {
    name: fr ? 'Matrice des permissions proposées' : 'Proposed permission matrix',
  })
  await matrix.waitFor()
  assert.deepEqual(await section.locator('h3').allTextContents(), names)
  const columns = matrix.getByRole('columnheader')
  assert.deepEqual(
    await columns.evaluateAll((cells) =>
      cells.slice(1).map((cell) => cell.getAttribute('aria-label')),
    ),
    names,
  )
  const yes = fr ? 'Autorisé' : 'Allowed'
  const no = fr ? 'Non autorisé' : 'Not allowed'
  const rows = await matrix
    .locator('tbody tr')
    .evaluateAll((rows) => rows.map((row) => Array.from(row.cells, (cell) => cell.textContent)))
  assert.deepEqual(
    rows.map((row) => row.slice(1)),
    [
      ...Array(4).fill([yes, yes, yes]),
      ...Array(3).fill([yes, yes, no]),
      ...Array(3).fill([yes, no, no]),
    ],
  )
  assert.equal(
    rows[4][0],
    fr ? 'Acquitter les alertes opérationnelles' : 'Acknowledge operational alerts',
  )
  assert.ok(
    await matrix.evaluate((table) => table.offsetWidth <= table.parentElement.clientWidth + 1),
  )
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
  assert.deepEqual(
    await people.locator('.person-story').allTextContents(),
    team.map((member) => member.profile[lang].story),
  )
  assert.equal(
    await people.locator('.monogram').count(),
    team.filter((member) => !member.portrait).length,
  )
  const portraits = []
  for (const image of await people.locator('img').all()) {
    await image.scrollIntoViewIfNeeded()
    await image.evaluate((img) => img.decode())
    portraits.push([await image.getAttribute('alt'), await image.getAttribute('src')])
  }
  assert.deepEqual(
    portraits,
    team
      .filter((member) => member.portrait)
      .map((member) => [member.name, site.pathname + member.portrait]),
  )
  await checkWidth(p)
}
async function checkChapters(p) {
  await p.locator('.roster.tracking').waitFor()
  const buttons = p.locator('.team-dial button')
  const last = team.length - 1
  for (const i of [0, Math.floor(last / 2), last, 1]) {
    await p
      .locator('.person-copy')
      .nth(i)
      .evaluate((el) => el.scrollIntoView({ block: 'center' }))
    await p.locator('.current #member-' + i).waitFor()
    assert.equal(await buttons.nth(i).getAttribute('aria-current'), 'step')
  }
  await buttons.first().press('Enter')
  await p.locator('.team-dial button:first-child[aria-current="step"]').waitFor()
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
  await checkRoles(page, 'en')
  await checkTeam(page, 'en')
  await page.getByRole('link', { name: 'Meet the team' }).click()
  await page.locator('.team-page').waitFor()
  await checkTeam(page, 'en')
  await page.locator('header').getByText('Technology', { exact: true }).first().click()
  await page.reload()
  await page.getByRole('button', { name: 'PostgreSQL', exact: true }).click()
  assert.equal(await page.locator('#explanation h3').textContent(), 'PostgreSQL')
  await checkWidth(page)
  await page.getByRole('link', { name: 'Roles and permissions' }).click()
  await page.waitForURL(root + 'product/#roles')
  await checkRoles(page, 'en')
  await page.waitForFunction(() => document.activeElement.id === 'roles')
  await page.close()
  for (const width of [375, 390, 768, 1024, 1920]) {
    const mobile = await open(width)
    await checkWidth(mobile)
    await mobile.getByLabel(/Switch to French/).click()
    await mobile.locator('html[lang=fr]').waitFor()
    await checkRoles(mobile, 'fr')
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
  const story = await open(1440, 'no-preference')
  await checkFallback(browser, root)
  await checkTouch(browser, root)
  await checkCinema(story, root)
  await checkChapters(story)
  await story.getByRole('link', { name: 'Meet the team' }).click()
  await story.locator('.team-page').waitFor()
  await checkChapters(story)
  await story.emulateMedia({ reducedMotion: 'reduce' })
  await story.locator('.team-dial').waitFor({ state: 'hidden' })
  await checkTeam(story, 'en')
  await story.close()
  await checkDevelopers(browser, root)
  assert.deepEqual(errors, [])
} finally {
  await browser.close()
  await server.close()
}
