import test from 'node:test'
import assert from 'node:assert/strict'
import { ids, pathFor, api, urlFor } from '../src/developers/contracts/api.ts'
import { specification } from '../src/developers/contracts/openapi.ts'
import {
  bucket,
  defaults,
  iso,
  now,
  publication,
  rooms,
  series,
  simulate,
} from '../src/developers/simulation/model.ts'
test('The draft contains only the six scoped, read-only operations and reproducible examples', () => {
  const spec = specification()
  assert.equal(Object.keys(spec.paths).length, 6)
  assert.equal(spec.servers[0].url, 'https://api.roomsense.example')
  for (const id of ids) {
    const route = spec.paths[pathFor(id)]
    assert.deepEqual(Object.keys(route), ['get'])
    assert.equal(route.get['x-status'], 'proposed')
    assert.equal(simulate(id).status, 200)
    assert.match(urlFor(id, defaults(id)), /^https:\/\/api\.roomsense\.example\/api\/v1\/public\//)
    assert.equal(Object.keys(route.get.responses).length, ['metrics', 'rooms'].includes(id) ? 8 : 9)
  }
})
test('Closed buckets wait for the full delay and raw publication keeps observation time', () => {
  const t = now - api.delay
  assert.equal(publication(t, 300, 900).published, false)
  assert.equal(publication(t - 1, 300, 900).published, true)
  assert.equal(publication(t, 0, 900).release, now)
  assert.deepEqual(bucket('temperature', t - 300, 300, false), {
    metric: 'temperature',
    value: 22.4,
    unit: 'degC',
    aggregation: 'mean',
    period_start: '2027-01-01T12:00:00Z',
    period_end: '2027-01-01T12:05:00Z',
    sample_count: 30,
    quality: 'valid',
  })
  const q = defaults('history')
  assert.equal(series(simulate('history', { ...q, from: iso(t), to: iso(now) })).length, 0)
  const raw = series(simulate('history', { ...q, id: rooms[2].id, from: iso(t - 20) }))
  assert.deepEqual(
    raw.map((r) => r.observed_at),
    [iso(t - 20), iso(t - 10)],
  )
})
test('Missing readings do not become zero and dBA is never averaged', () => {
  const records = series(simulate('history'))
  assert.equal(records.length, 12)
  assert.equal(records.find((r) => r.quality === 'partial')?.sample_count, 24)
  const noise = series(simulate('aggregate', { ...defaults('aggregate'), metric: 'noise' }))
  assert.equal(noise.length, 4)
  assert.ok(noise.every((r) => r.value === r.max && r.aggregation === 'max' && r.min! > 0))
})
test('Errors, access rules, time bounds and page limits', () => {
  const q = defaults('aggregate')
  for (const [changes, code] of [
    [{ id: 'bad' }, 400],
    [{ id: rooms[0].id, metric: 'co2' }, 403],
    [{ interval: '60' }, 400],
    [{ interval: '400' }, 400],
    [{ to: q.from }, 400],
    [{ from: '2026-12-01T00:00:00Z' }, 400],
    [{ id: rooms[2].id, from: '2026-12-02T13:00:00Z', interval: '60' }, 400],
  ] as const)
    assert.equal(simulate('aggregate', { ...q, ...changes }).status, code)
  for (const [scenario, code] of [
    ['MISSING_KEY', 401],
    ['INVALID_KEY', 401],
    ['INSUFFICIENT_SCOPE', 403],
    ['ROOM_NOT_FOUND', 404],
    ['RATE_LIMITED', 429],
  ] as const)
    assert.equal(simulate('latest', defaults('latest'), scenario).status, code)
  for (const limit of ['-2', '1.5', '1001', '0'])
    assert.equal(simulate('rooms', { limit }).status, 400)
})
test('Opaque cursors stay bound to the query and terminate', () => {
  const q = { ...defaults('history'), limit: '6' }
  const one = simulate('history', q)
  assert.ok(
    one.status === 200 &&
      one.body.meta &&
      'next_cursor' in one.body.meta &&
      one.body.meta.next_cursor,
  )
  const cursor = one.body.meta.next_cursor
  const two = simulate('history', { ...q, cursor })
  assert.ok(
    two.status === 200 &&
      two.body.meta &&
      'next_cursor' in two.body.meta &&
      two.body.meta.next_cursor === null,
  )
  assert.deepEqual([...series(one), ...series(two)], series(simulate('history')))
  assert.equal(simulate('history', { ...q, cursor, metric: 'humidity' }).status, 400)
})

import { pages } from '../src/developers/content/pages.ts'
import { languages, snippet } from '../src/developers/examples/requests.ts'
test('Each draft operation has one bilingual reference and six server-side clients', () => {
  assert.equal(new Set(pages.map((page) => page.slug)).size, 19)
  for (const id of ids) {
    assert.equal(pages.filter((p) => p.operation === id).length, 1)
    for (const lang of languages) {
      const source = snippet(lang, id)
      assert.ok(source.includes(urlFor(id, defaults(id))))
      assert.ok(source.includes('ROOMSENSE_API_KEY'))
      assert.ok(
        !snippet(lang, id, { id: '$(echo test)', cursor: '"; $(echo test)' }).includes(
          '$(echo test)',
        ),
      )
    }
  }
})
