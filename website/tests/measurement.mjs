/* global document, scrollBy, innerHeight, innerWidth, getComputedStyle */
import assert from 'node:assert/strict'

// Sample the actual drawing and the navigation separately. A correct caption
// alone can mask a stale GSAP frame after a resize or direct selection.
export async function checkMeasurement(page, reduced) {
  const section = page.locator('#flow')
  const nodes = section.locator('.flow button')
  const resume = section.locator('.resume')
  const contents = [
    '.sensor-view',
    '.payload',
    '.gate-lock',
    '.slab',
    '.hub',
    '.commit-point',
    '.qualified',
    '.recommend',
  ]
  const count = await nodes.count()
  assert.equal(count, 8)
  const seek = (i) =>
    section.evaluate(
      (el, progress) => {
        const start = el.getBoundingClientRect().top - 76
        scrollBy(0, start + (el.offsetHeight + 76 - innerHeight) * progress)
      },
      (i + 0.67) / count,
    )
  async function frame(index) {
    await page.waitForFunction(
      (i) =>
        Array.from(document.querySelectorAll('#flow .shot')).every(
          (el, n) =>
            Number(getComputedStyle(el).opacity) === Number(n === i) &&
            el.dataset.visible === String(n === i),
        ),
      index,
    )
    await page.waitForFunction(
      (selector) => Number(getComputedStyle(document.querySelector(selector)).opacity) === 1,
      contents[index],
    )
    assert.equal(await nodes.nth(index).getAttribute('aria-pressed'), 'true')
    assert.equal(await section.locator('h3').textContent(), await nodes.nth(index).textContent())
    assert.match(await section.locator('.sample').textContent(), /22[,.]4 °C/)
    assert.ok(
      await section.evaluate((el) => {
        const film = el.querySelector('.film').getBoundingClientRect()
        const buttons = Array.from(el.querySelectorAll('.flow button'))
        const pinned = el.classList.contains('following')
        return (
          document.documentElement.scrollWidth <= innerWidth &&
          buttons.every((button) => {
            const box = button.getBoundingClientRect()
            return (
              box.top >= film.bottom &&
              box.left >= 0 &&
              box.right <= innerWidth &&
              (!pinned || (film.top >= 68 && box.bottom <= innerHeight))
            )
          })
        )
      }),
      'Stage controls must clear the canvas and fit the viewport',
    )
  }

  await page.setViewportSize({ width: 1440, height: 900 })
  if (!reduced) {
    await page.locator('#flow.following').waitFor()
    // The classroom should be visible before the close-up, even after refresh.
    await section.evaluate((el) => scrollBy(0, el.getBoundingClientRect().top - 0.65 * innerHeight))
    await page.waitForFunction(
      () => getComputedStyle(document.querySelector('.sensor-view')).opacity === '0',
    )
    for (const i of [0, 1, 2, 3, 4, 5, 6, 7, 6, 5, 4, 3, 2, 1, 0]) {
      await seek(i)
      await frame(i)
    }
    await nodes.nth(6).click()
    await nodes.nth(3).click()
    await nodes.nth(5).press('Enter')
    await seek(7)
    await frame(5)
    await resume.click()
    await frame(7)
  } else {
    assert.equal(await page.locator('#flow.following').count(), 0)
    await section.evaluate((el) => el.scrollIntoView())
    await nodes.nth(4).press('Enter')
    await frame(4)
    assert.equal(await resume.isVisible(), false)
  }
  await nodes.nth(5).click()
  for (const width of [768, 390, 375]) {
    await page.setViewportSize({ width, height: 844 })
    await page.locator('#flow.following').waitFor({ state: 'detached' })
    await frame(5)
    for (const i of [7, 1, 4, 6, 5]) {
      await nodes.nth(i).click()
      await frame(i)
    }
  }
  await page.setViewportSize({ width: 1440, height: 900 })
  if (!reduced) {
    await page.locator('#flow.following').waitFor()
    await seek(2)
    await frame(5)
    await resume.click()
    await frame(2)
  }
}
