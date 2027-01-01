import { useLocation } from 'react-router'
import { useText } from '../i18n/locale'
import { pages } from '../i18n/pages'
import { technology } from '../i18n/technology'
import { product } from '../i18n/product'
import { available } from '../data/releases'
import { repository } from '../data/repository'
export const routeNames = ['', 'product', 'technology', 'team', 'download', 'privacy'] as const
export function Metadata({
  doc,
}: {
  doc?: { route: string; heading: string; description: string }
}) {
  const { pathname } = useLocation()
  const { lang, t } = useText()
  const p = pages[lang]
  const metadata = {
    '': [t.title.join(' '), t.intro],
    product: [t.nav[0], product[lang].intro],
    technology: [t.nav[3], technology[lang].intro],
    team: [t.nav[4], p.origin],
    download: [t.nav[5], available ? p.soon : p.wait],
    privacy: [p.privacy, p.review],
    '404': [p.lost, p.message],
  }
  const marketing = routeNames.find((name) => pathname.replace(/^\/|\/$/g, '') === name) ?? '404'
  const route = doc?.route ?? marketing
  const [heading, description] = doc ? [doc.heading, doc.description] : metadata[marketing]
  const title = heading + ' | RoomSense'
  const base = import.meta.env.VITE_SITE_URL
  const url = new URL(route ? route + '/' : '', base).href
  const image = new URL('social.jpg', base).href
  return (
    <>
      <title>{title}</title>
      <meta name="description" content={description} />
      {route === '404' || route === 'privacy' ? (
        <meta name="robots" content="noindex" />
      ) : (
        <link rel="canonical" href={url} />
      )}
      <meta property="og:type" content="website" />
      <meta property="og:title" content={title} />
      <meta property="og:description" content={description} />
      <meta property="og:image" content={image} />
      <meta property="og:url" content={url} />
      <meta property="og:locale" content={lang === 'en' ? 'en_GB' : 'fr_FR'} />
      <meta name="twitter:card" content="summary_large_image" />
      {route === '' && (
        <script
          type="application/ld+json"
          dangerouslySetInnerHTML={{
            __html: JSON.stringify({
              '@context': 'https://schema.org',
              '@type': 'SoftwareApplication',
              name: 'RoomSense',
              applicationCategory: 'EducationalApplication',
              description,
              url,
              image,
              sameAs: repository,
            }).replace(/</g, '\\u003c'),
          }}
        />
      )}
    </>
  )
}
