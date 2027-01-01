import { useEffect, useState } from 'react'
import { defaults } from './simulation/model'
import { Aggregation } from './components/Demos'
import { Link, useLocation } from 'react-router'
import { List, ChevronRight, ArrowLeft, ArrowRight, Download, Terminal } from 'lucide-react'
import { useText } from '../i18n/locale'
import { asset } from '../components/Brand'
import { Metadata } from '../components/Metadata'
import { groups, pages, bySlug, route, statusLabel, type Page } from './content/pages'
import { Navigation, Rail } from './components/Navigation'
import { Guide, Endpoint } from './components/Guide'
import { Request, ResponseExample } from './components/Code'
import { Landing } from './Landing'
import { Playground } from './Playground'

function Next({ page }: { page: Page }) {
  const { french: f } = useText()
  const index = pages.indexOf(page)
  return (
    <nav className="d-next" aria-label={f ? 'Parcourir les pages' : 'Browse pages'}>
      {[pages[index - 1], pages[index + 1]].map(
        (p, k) =>
          p && (
            <Link key={p.slug} to={route(p.slug)}>
              {k === 0 && <ArrowLeft size={16} />}
              {p.title[Number(f)]}
              {k === 1 && <ArrowRight size={16} />}
            </Link>
          ),
      )}
    </nav>
  )
}
function Contents({ page }: { page: Page }) {
  const { french: f } = useText()
  const { hash } = useLocation()
  const [active, setActive] = useState(page.sections[0]?.id)
  useEffect(() => {
    const sections = page.sections.map((s) => document.getElementById(s.id))
    const update = () => {
      const atEnd = window.scrollY + window.innerHeight >= document.documentElement.scrollHeight - 2
      const target = sections.find((el) => el?.id === hash.slice(1))
      const visible = sections.findLast((el) => el && el.getBoundingClientRect().top <= 125)
      setActive(
        atEnd && target && target.getBoundingClientRect().top >= 64
          ? target.id
          : (visible?.id ?? page.sections[0]?.id),
      )
    }
    update()
    window.addEventListener('scroll', update, { passive: true })
    return () => window.removeEventListener('scroll', update)
  }, [page, hash, f])
  const list = (
    <nav className="d-toc" aria-label={f ? 'Sur cette page' : 'On this page'}>
      <strong>
        <List size={16} />
        {f ? 'Sur cette page' : 'On this page'}
      </strong>
      {page.sections.map((s) => (
        <Link key={s.id} aria-current={active === s.id ? 'location' : undefined} to={'#' + s.id}>
          {s.title[Number(f)]}
        </Link>
      ))}
    </nav>
  )
  return (
    <>
      <div className="d-wide-toc">{list}</div>
      <details className="d-small-toc">
        <summary>{f ? 'Sur cette page' : 'On this page'}</summary>
        {list}
      </details>
    </>
  )
}
function Article({ page }: { page: Page }) {
  const { french: f } = useText(),
    i = Number(f)
  const id = page.operation
  const [query, change] = useState(() => (id ? defaults(id) : {}))
  const play = page.slug === 'playground'
  return (
    <div className={'d-article ' + (id ? 'd-ref' : play ? 'd-work' : '')}>
      <header className="d-heading">
        <div className="d-crumb">
          <Link to={route('')}>Docs</Link>
          <ChevronRight size={14} />
          {groups.find((g) => g.pages.includes(page))?.title[i] ?? page.title[i]}
        </div>
        <h1>{page.title[i]}</h1>
        <div className="d-status">
          {play ? (
            <>
              <Terminal size={15} />
              {f ? 'Mode simulation' : 'Simulation mode'}
            </>
          ) : (
            <>API v1 · {statusLabel[i]}</>
          )}
        </div>
        <p className="d-intro">{page.intro[i]}</p>
        {id && <Endpoint id={id} />}
      </header>
      {!play && (
        <aside
          className="d-context"
          id="samples"
          aria-label={f ? 'Compléments' : 'Related information'}
        >
          {id ? (
            <>
              <Link className="d-launch" to={route('playground') + '?op=' + id}>
                <Terminal size={16} />
                {f ? 'Simuler la requête' : 'Try in playground'}
                <ArrowRight size={16} />
              </Link>
              <Request id={id} query={query} />
              <ResponseExample key={JSON.stringify(query)} id={id} query={query} />
              <small>
                {f
                  ? 'Données fictives · Exécution côté serveur uniquement'
                  : 'Synthetic data · Server-side examples only'}
              </small>
            </>
          ) : (
            <Contents page={page} />
          )}
        </aside>
      )}
      <article className={page.slug === 'quickstart' ? 'd-steps' : undefined}>
        {play ? (
          <Playground />
        ) : (
          <Guide
            page={page}
            aggregation={id === 'aggregate' ? <Aggregation query={query} change={change} /> : null}
          />
        )}
      </article>
      <Next page={page} />
    </div>
  )
}
export default function Portal({ switchLanguage }: { switchLanguage: () => void }) {
  const { pathname, key } = useLocation()
  const { french: f } = useText(),
    i = Number(f)
  const page = bySlug(pathname.replace(/^\/developers\/?/, '').replace(/\/$/, ''))
  if (!page)
    return (
      <>
        <Metadata />
        <header className="d-top">
          <Link to={route('')}>RoomSense</Link>
        </header>
        <main id="main" className="d-docs">
          <h1>404</h1>
          <Link to={route('')}>Documentation</Link>
        </main>
      </>
    )
  const rail = page.slug && page.slug !== 'playground'
  return (
    <>
      <Metadata
        doc={{
          route: route(page.slug).slice(1, -1),
          heading: page.title[i] + ' · ' + (f ? 'Développeurs' : 'Developers'),
          description: page.intro[i],
        }}
      />
      <Navigation current={page} switchLanguage={switchLanguage} />
      <div className={'d-docs ' + (rail ? 'd-shell' : '')}>
        {rail && <Rail page={page} />}
        <main id="main" tabIndex={-1} className="outline-none">
          {page.slug ? (
            <Article key={page.slug === 'playground' ? key : page.slug} page={page} />
          ) : (
            <Landing />
          )}
          <div className="d-foot">
            <Link to="/">RoomSense</Link>
            <Link to={route('changelog')}>{f ? 'Journal' : 'Changelog'}</Link>
            <a href={asset('developers/openapi.json')} download>
              <Download size={15} /> OpenAPI 3.1
            </a>
          </div>
        </main>
      </div>
    </>
  )
}
