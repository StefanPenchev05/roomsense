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
