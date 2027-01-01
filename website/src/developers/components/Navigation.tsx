import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router'
import { ChevronDown, Download, Globe2, Menu, Search, X, ArrowUpRight } from 'lucide-react'
import { useText } from '../../i18n/locale'
import { asset, Brand } from '../../components/Brand'
import { groups, route, pages, type Page } from '../content/pages'
import { metricNames, metrics, contract, pathFor } from '../contracts/api'
import { problemNames, codes, statuses } from '../contracts/status'
const norm = (value: string) =>
  value
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replaceAll('₂', '2')
function index(page: Page) {
  const { operation, slug, title, intro } = page
  const terms: string[] = []
  if (operation)
    terms.push(pathFor(operation), contract(operation).scope, ...contract(operation).params)
  if (operation === 'metrics')
    for (const k of metricNames)
      terms.push(k, ...metrics[k].name, metrics[k].unit, metrics[k].source)
  if (slug === 'errors') terms.push(...problemNames, ...codes.map((n) => n + ' ' + statuses[n][0]))
  if (slug === 'authentication') terms.push('authorization bearer token scopes credentials')
  return [
    {
      label: title,
      href: route(slug),
      extra: operation ? pathFor(operation) : '',
      text: norm([slug, ...title, ...terms, ...intro].join(' ')),
    },
    ...page.sections.map((s) => ({
      label: s.title,
      href: route(slug) + '#' + s.id,
      extra: '',
      text: norm([...s.title, ...s.body].join(' ')),
    })),
  ]
}
const entries = pages.flatMap((page) => index(page).map((item) => ({ ...item, page })))
function Sidebar({ current, close }: { current: Page; close?: () => void }) {
  const { french: f } = useText(),
    i = Number(f)
  return (
    <nav className="d-menu" aria-label="Documentation">
      {groups.map((g) => (
        <details key={g.title[0]} open>
          <summary>
            {g.title[i]}
            <ChevronDown size={16} />
          </summary>
          {g.pages.map((p) => (
            <Link
              aria-current={p === current ? 'page' : undefined}
              key={p.slug}
              to={route(p.slug)}
              onClick={close}
            >
              {p.operation && <span className="d-method">GET</span>}
              {p.title[i]}
            </Link>
          ))}
        </details>
      ))}
      <a href={asset('developers/openapi.json')} download>
        <Download size={15} /> OpenAPI 3.1 · JSON
      </a>
    </nav>
  )
}
export function Navigation({
  current,
  switchLanguage,
}: {
  current: Page
  switchLanguage: () => void
}) {
  const { french: f, t } = useText(),
    i = Number(f)
  const dialog = useRef<HTMLDialogElement>(null)
  const drawer = useRef<HTMLDialogElement>(null)
  const input = useRef<HTMLInputElement>(null)
  const [query, setQuery] = useState('')
  const search = f ? 'Rechercher' : 'Search docs'
  const close = f ? 'Fermer' : 'Close'
  function open() {
    drawer.current?.close()
    dialog.current?.showModal()
    input.current?.focus()
    input.current?.select()
  }
  useEffect(() => {
    function handle(e: KeyboardEvent) {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault()
        open()
      }
    }
    document.addEventListener('keydown', handle)
    return () => document.removeEventListener('keydown', handle)
  }, [])
  const terms = norm(query.trim()).split(/\s+/)
  function rank(entry: (typeof entries)[number]) {
    const label = norm(entry.label[i]),
      term = norm(query.trim())
    if (label === term || entry.extra === term) return 0
    if (label.includes(term)) return 1
    if (entry.extra.includes(term)) return 2
    return entry.href.includes('#') ? 4 : 3
  }
  const results = query.trim()
    ? entries
        .filter((item) => terms.every((t) => item.text.includes(t)))
        .sort((a, b) => rank(a) - rank(b))
    : entries.filter((item) => !item.href.includes('#'))
  const button = (
    <button
      className="d-search"
      aria-keyshortcuts="Control+k Meta+k"
      onClick={(e) => {
        e.currentTarget.focus()
        open()
      }}
      aria-label={search}
    >
      <Search size={17} />
      <span>{search}</span>
      <kbd aria-hidden="true" />
    </button>
  )
  return (
    <>
      <header className="d-top">
        <div>
          <a href="#main" className="sr-only focus:not-sr-only focus:absolute focus:bg-night">
            {t.skip}
          </a>
          <button
            className="d-mobile"
            aria-label={t.menu}
            aria-haspopup="dialog"
            onClick={(e) => {
              e.currentTarget.focus()
              drawer.current?.showModal()
            }}
          >
            <Menu size={21} />
          </button>
          <Link to="/" className="d-brand">
            <Brand />
          </Link>
          <span className="d-slash">/</span>
          <Link className="d-home" to={route('')}>
            {f ? 'Développeurs' : 'Developers'}
          </Link>
          <nav aria-label={f ? 'Raccourcis' : 'Shortcuts'}>
            {['quickstart', 'api-reference', 'playground'].map((s, k) => (
              <Link key={s} to={route(s)} aria-current={current.slug === s ? 'page' : undefined}>
                {
                  (f
                    ? ['Guides', 'Référence API', 'Simulateur']
                    : ['Guides', 'API reference', 'Playground'])[k]
                }
              </Link>
            ))}
          </nav>
          <div className="d-tools">
            {button}
            <button
              onClick={switchLanguage}
              className="language"
              aria-label={(f ? 'FR' : 'EN') + ' · ' + t.language}
            >
              <Globe2 size={16} />
              {f ? 'FR' : 'EN'}
            </button>
          </div>
        </div>
      </header>
      <dialog className="d-modal d-drawer" ref={drawer} aria-label="Documentation">
        <div>
          <b>Documentation</b>
          <button aria-label={close} onClick={() => drawer.current?.close()}>
            <X />
          </button>
        </div>
        <Sidebar key={current.slug} current={current} close={() => drawer.current?.close()} />
      </dialog>
      <dialog
        className="d-modal"
        ref={dialog}
        aria-label={search}
        onKeyDown={(e) => {
          const links = Array.from(dialog.current!.querySelectorAll('a'))
          const index = links.indexOf(document.activeElement as HTMLAnchorElement)
          if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
            e.preventDefault()
            const next = index + (e.key === 'ArrowDown' ? 1 : -1)
            if (next < 0 || next >= links.length) input.current?.focus()
            else links[next].focus()
          } else if (e.key === 'Enter' && e.target === input.current) links[0]?.click()
        }}
      >
        <div>
          <Search size={20} />
          <input
            ref={input}
            aria-label={search}
            placeholder={search}
            value={query}
            onChange={(e) => setQuery(e.target.value)}
          />
          <button aria-label={close} onClick={() => dialog.current?.close()}>
            <X size={20} />
          </button>
        </div>
        <nav aria-label={f ? 'Résultats' : 'Results'}>
          {!results.length && <p role="status">{f ? 'Aucun résultat' : 'No results'}</p>}
          {results.slice(0, 30).map((item) => (
            <Link key={item.href} to={item.href} onClick={() => dialog.current?.close()}>
              <div>
                {item.label[i]}
                <small>{item.extra || (item.href.includes('#') ? item.page.title[i] : '')}</small>
              </div>
              <ArrowUpRight size={16} />
            </Link>
          ))}
        </nav>
      </dialog>
    </>
  )
}
export function Rail({ page }: { page: Page }) {
  return (
    <div className="d-rail">
      <Sidebar key={page.slug} current={page} />
    </div>
  )
}
