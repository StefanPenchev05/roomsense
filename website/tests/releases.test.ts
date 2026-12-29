import { test } from 'node:test'
import assert from 'node:assert/strict'
import { published, type Release } from '../src/data/releases.ts'
const fixture: Release = {
  version: '1.0',
  date: '2026-03-01',
  notes: 'Fixture',
  installers: [
    {
      platform: 'Linux',
      architecture: 'x64',
      url: 'https://example.org/test.zip',
      requirements: 'Test',
      size: '2 MB',
    },
  ],
}
test('requires a published release and at least one installer', () => {
  assert.deepEqual(published({ available: false, releases: [fixture] }), [])
  assert.deepEqual(published({ available: true, releases: [{ ...fixture, installers: [] }] }), [])
  assert.deepEqual(published({ available: true, releases: [fixture] }), [fixture])
})
test('rejects invalid URLs, credentials, duplicate builds and malformed checksums', () => {
  for (const patch of [
    { url: 'javascript:void(0)' },
    { url: 'https://example.org/a?token=test' },
    { sha256: 'xyz' },
  ]) {
    assert.throws(() =>
      published({
        available: true,
        releases: [{ ...fixture, installers: [{ ...fixture.installers[0], ...patch }] }],
      }),
    )
  }
  assert.throws(() =>
    published({
      available: true,
      releases: [{ ...fixture, installers: fixture.installers.concat(fixture.installers) }],
    }),
  )
})
