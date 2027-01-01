import Portal from './developers/Portal'
import { pages as docs, route as docRoute } from './developers/content/pages'
import { specification } from './developers/contracts/openapi'
import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { renderToString } from 'react-dom/server'
import { StaticRouter } from 'react-router'
import { routeNames } from './components/Metadata'
import { App } from './App'
import { site } from './data/site.ts'

const shell = await readFile('dist/index.html', 'utf8')
const urls: string[] = []
for (const route of [...routeNames, ...docs.map((d) => docRoute(d.slug).slice(1, -1)), '404']) {
  const path = route ? route + '/' : ''
  const location = site.pathname + path
  const page = renderToString(
    <StaticRouter basename={site.pathname} location={location}>
      <App Docs={Portal} />
    </StaticRouter>,
  )
  // React hoists metadata and image preloads to the front of the rendered tree.
  const start = page.search(/<!--\$-->|<header|<script/)
  if (start < 0 || !page.slice(0, start).includes('<title>') || !page.includes('<h1'))
    throw Error('Incomplete page ' + location)
  const html = shell
    .replace('</head>', () => page.slice(0, start) + '</head>')
    .replace('<div id="root"></div>', () => '<div id="root">' + page.slice(start) + '</div>')
  if (route === '404') await writeFile('dist/404.html', html)
  else {
    await mkdir('dist/' + path, { recursive: true })
    await writeFile('dist/' + path + 'index.html', html)
    if (route !== 'privacy') urls.push(new URL(path, site).href)
  }
}
await writeFile(
  'dist/sitemap.xml',
  '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n' +
    urls.map((url) => '<url><loc>' + url + '</loc></url>').join('\n') +
    '\n</urlset>\n',
)
await writeFile(
  'dist/robots.txt',
  'User-agent: *\nAllow: /\nSitemap: ' + new URL('sitemap.xml', site).href + '\n',
)

await writeFile('dist/developers/openapi.json', JSON.stringify(specification(), null, 2))
