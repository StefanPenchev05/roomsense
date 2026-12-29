import { test } from 'node:test'
import assert from 'node:assert/strict'
import { defaults, history, rank } from '../src/data/demo.ts'
test('priorities change winners, never eligibility', () => {
  const winners = new Set<string>()
  for (const v of [defaults, [1, 10, 1, 1], [1, 1, 1, 10], [10, 10, 10, 10]]) {
    const { ranked, weights } = rank(v)
    winners.add(ranked[0].name)
    assert.deepEqual(ranked.map((r) => r.name).sort(), ['Forum', 'Lab 204', 'Studio'])
    assert.ok(Math.abs(weights.reduce((a, b) => a + b) - 1) < 1e-10)
    assert.ok(ranked.every((r) => r.score <= 100 && r.score >= 0))
  }
  assert.equal(winners.size, 3)
  assert.throws(() => rank([0, 0, 0, 0]))
})
test('six hours is the end of the day series, including a crossing in the lab only', () => {
  assert.deepEqual(history(6), history(24).slice(-13))
  assert.ok(history(6).some((row) => row.lab > 1000))
  assert.ok(history(24).every((row) => row.studio < 1000))
})
