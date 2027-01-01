import { pages as docs, route } from '../src/developers/content/pages.ts'
import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, existsSync } from 'node:fs'
import { site } from '../src/data/site.ts'

const pages = [
  ...docs.map((p) => route(p.slug).slice(1)),
  '',
  'product/',
  'technology/',
  'team/',
  'download/',
  'privacy/',
  '404.html',
]
const sitemap = readFileSync('dist/sitemap.xml', 'utf8')
for (const path of pages) {
  test('static ' + (path || 'home'), () => {
    const html = readFileSync('dist/' + path + (path.endsWith('.html') ? '' : 'index.html'), 'utf8')
    assert.match(html, /<h1[> ]/)
    assert.match(html, /<title>[^<]+RoomSense<\/title>/)
    assert.ok(html.includes('property="og:image" content="' + site.href + 'social.jpg"'))
    if (['privacy/', '404.html'].includes(path)) {
      assert.ok(html.includes('content="noindex"'))
      assert.ok(!sitemap.includes(site.href + path))
    } else {
      assert.ok(sitemap.includes(site.href + path + '</loc>'))
      assert.ok(html.includes('rel="canonical" href="' + site.href + path + '"'))
    }
    for (const [, url] of html.matchAll(/(?:src|href)="(\/[^"]*)"/g)) {
      assert.ok(url.startsWith(site.pathname), url)
      const file = url.slice(site.pathname.length).split(/[?#]/)[0]
      assert.ok(existsSync('dist/' + file), url)
    }
  })
}

test('The downloadable draft is generated under the Pages base', () => {
  const api = JSON.parse(readFileSync('dist/developers/openapi.json', 'utf8'))
  assert.equal(api.openapi, '3.1.0')
  assert.equal(api.servers[0].url, 'https://api.roomsense.example')
  assert.equal(Object.keys(api.paths).length, 6)
  assert.equal(api.paths['/api/v1/public/metrics'].get.responses[404], undefined)
  const latest = api.paths['/api/v1/public/rooms/{id}/measurements/latest'].get
  assert.equal(
    latest.responses[200].content['application/json'].example.data.measurements[0].value,
    22.4,
  )
})
