/* global document, innerWidth */
import assert from 'node:assert/strict'

export async function checkPriorities(page) {
  const chart = page.locator('.donut svg')
  const sliders = page.locator('.controls input')
  const winner = page.locator('.winner strong')
  await page.locator('#ranking').evaluate((el) => el.scrollIntoView())
  await chart.waitFor()
  assert.equal(await sliders.count(), 4)
  async function measure() {
    return chart.evaluate((svg) => {
      const box = svg.getBoundingClientRect()
      const controls = svg.closest('.controls')
      const panel = controls.getBoundingClientRect()
      const labels = Array.from(controls.querySelectorAll('label'))
      return {
        // The parent scales during its scroll entrance. Check layout stability
        // in CSS pixels and use the rendered rectangles for collision checks.
        layoutWidth: svg.clientWidth,
        width: box.width,
        height: box.height,
        fits:
          box.left >= panel.left - 1 &&
          box.right <= panel.right + 1 &&
          labels.every((label) => {
            const bounds = label.getBoundingClientRect()
            return (
              (box.right < bounds.left || box.bottom < bounds.top) &&
              bounds.right <= panel.right + 1 &&
              label.scrollWidth <= label.clientWidth + 1 &&
              label.querySelector('input').clientWidth > 120 &&
              label.querySelector('strong').textContent.includes('%')
            )
          }),
        overflow: document.documentElement.scrollWidth > innerWidth,
      }
    })
  }
  for (const width of [1728, 961, 768, 375, 1440]) {
    await page.setViewportSize({ width, height: width === 1728 ? 1094 : 900 })
    await page.locator('.controls').evaluate((el) => el.scrollIntoView({ block: 'center' }))
    const before = await measure()
    assert.ok(
      before.width >= 135 && before.width <= 201 && Math.abs(before.width - before.height) < 1,
      JSON.stringify(before),
    )
    assert.ok(before.fits && !before.overflow, JSON.stringify(before))
    for (let i = 0; i < 4; i++) {
      const slider = sliders.nth(i)
      await slider.press('End')
      assert.equal(await slider.inputValue(), '10')
      if (i === 3) assert.match(await winner.textContent(), /Studio/)
      const current = await measure()
      assert.ok(
        current.fits && current.layoutWidth === before.layoutWidth,
        JSON.stringify({ width, i, before, current }),
      )
      await page.locator('.reset').click()
      assert.match(await winner.textContent(), /Lab 204/)
    }
  }
  for (const summary of await page.locator('#ranking summary').all()) await summary.click()
  await page.locator('.compare table').waitFor()
  await page.locator('.language').click()
  await page.locator('html[lang=fr]').waitFor()
  for (const width of [375, 561, 961, 1024, 1920]) {
    await page.setViewportSize({ width, height: 900 })
    const m = await measure()
    assert.ok(m.fits && !m.overflow, JSON.stringify(m))
  }
}
