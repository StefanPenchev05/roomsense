import { test } from 'node:test'
import assert from 'node:assert/strict'
import { publication } from '../src/data/site.ts'
test('project and custom domains resolve nested routes and assets', () => {
  for (const root of ['https://example.org', 'https://example.org/roomsense']) {
    const url = publication(root)
    assert.equal(new URL('download/', url).href, root + '/download/')
    assert.equal(new URL('mark.svg', url).href, root + '/mark.svg')
  }
  assert.throws(() => publication('http://example.org'))
})
