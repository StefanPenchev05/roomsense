import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router'
import {
  ChevronDown,
  Download,
  Globe2,
  Menu,
  Search,
  X,
  ArrowUpRight,
  BookOpen,
  Layers,
  Compass,
  Library,
  SquareTerminal,
  GitBranch,
  CornerDownLeft,
  FileText,
  Hash,
  SearchX,
} from 'lucide-react'
import { repository } from '../../data/repository'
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
      keywords: terms,
      text: norm([slug, ...title, ...terms, ...intro].join(' ')),
    },
    ...page.sections.map((s) => ({
      label: s.title,
      href: route(slug) + '#' + s.id,
      extra: '',
      keywords: [],
      text: norm([...s.title, ...s.body].join(' ')),
    })),
  ]
}
const entries = pages.flatMap((page) => index(page).map((item) => ({ ...item, page })))

function Highlight({ text, words }: { text: string; words: string[] }) {
  const source = norm(text)
  const ranges = []
  for (let i = 0; i < source.length;) {
    const match = words.find((w) => w && source.startsWith(w, i))
    if (match) {
      ranges.push([i, i + match.length])
      i += match.length
    } else i++
  }
  let end = 0
  const marked = ranges.map(([start, to]) => {
    const before = text.slice(end, start)
    end = to
    return (
      <span key={start}>
        {before}
        <mark>{text.slice(start, to)}</mark>
      </span>
    )
  })
  return (
    <>
      {marked}
      {text.slice(end)}
    </>
  )
}
function SearchResults({
  results,
  words,
  close,
}: {
  results: typeof entries
  words: string[]
  close: () => void
}) {
  const { french: f } = useText(),
    i = Number(f)
  const labels = f ? ['Pages', 'Opérations', 'Sections'] : ['Pages', 'Endpoints', 'Sections']
  const grouped = new Map<string, typeof entries>()
  for (const item of results.slice(0, 30)) {
    const group = labels[item.extra ? 1 : item.href.includes('#') ? 2 : 0]
    if (!grouped.has(group)) grouped.set(group, [])
    grouped.get(group)!.push(item)
  }
  return (
    <nav aria-label={f ? 'Résultats' : 'Results'}>
      {!results.length && (
        <div className="d-empty" role="status">
          <SearchX size={28} />
          <b>{f ? 'Aucun résultat' : 'No results found'}</b>
          <p>
            {f
              ? 'Essayez une mesure, un chemin ou un code HTTP.'
              : 'Try a metric, endpoint path or HTTP code.'}
          </p>
        </div>
      )}
      {[...grouped].map(([label, items]) => (
        <div key={label} className="d-hits">
          <strong>{label}</strong>
          {items.map((item) => {
            const isSection = item.href.includes('#')
            const keyword = item.keywords.find((k) =>
              words.some((w) => w && norm(k).includes(w) && !norm(item.extra).includes(w)),
            )
            const hint = isSection
              ? item.page.title[i]
              : [item.extra, keyword].filter(Boolean).join(' · ')
            return (
              <Link key={item.href} to={item.href} onClick={close}>
                {item.extra ? (
                  <span className="d-method">GET</span>
                ) : isSection ? (
                  <Hash size={16} />
                ) : (
                  <FileText size={16} />
                )}
                <div>
                  <Highlight text={item.label[i]} words={words} />
                  {hint && (
                    <small>
                      <Highlight text={hint} words={words} />
                    </small>
                  )}
                </div>
                <CornerDownLeft size={15} />
              </Link>
            )
          })}
        </div>
      ))}
    </nav>
  )
}
function Sidebar({ current, close }: { current: Page; close?: () => void }) {
  const { french: f } = useText(),
    i = Number(f)
  const icons = [BookOpen, Layers, Compass, Library]
  return (
    <nav className="d-menu" aria-label="Documentation">
      {close && (
        <Link className="d-mobile-play" to={route('playground')} onClick={close}>
          <SquareTerminal size={16} />
          {f ? 'Simulateur API' : 'API playground'}
        </Link>
      )}
      {groups.map((g, index) => {
        const Icon = icons[index]
        return (
          <details key={g.title[0]} open>
            <summary>
              <Icon size={16} />
              {g.title[i]}
              <ChevronDown size={14} />
            </summary>
            <div>
              {g.pages.map((p) => (
                <Link
                  aria-current={p === current ? 'page' : undefined}
                  className={p.operation ? 'd-nested' : ''}
                  key={p.slug}
                  to={route(p.slug)}
                  onClick={close}
                >
                  {p.operation && <span className="d-method">GET</span>}
                  {p.slug === ''
                    ? 'Introduction'
                    : p.slug === 'api-reference'
                      ? f
                        ? 'Vue générale'
                        : 'Overview'
                      : p.title[i]}
                </Link>
              ))}
            </div>
          </details>
        )
      })}
      <a href={asset('developers/openapi.json')} download>
        <Download size={15} /> OpenAPI 3.1 <small>JSON</small>
      </a>
      {close && (
        <>
          <a href={repository}>
            <GitBranch size={16} />
            GitHub <ArrowUpRight size={14} />
          </a>
          <Link to="/" onClick={close}>
            {f ? 'Site RoomSense' : 'RoomSense website'} <ArrowUpRight size={14} />
          </Link>
        </>
      )}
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
  const categories = ['quickstart', 'api-reference', 'playground', 'changelog']
  const active = current.slug.startsWith('api-reference')
    ? 1
    : current.slug === 'playground'
      ? 2
      : current.slug === 'changelog'
        ? 3
        : 0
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
            {categories.map((s, k) => (
              <Link
                key={s}
                to={route(s)}
                aria-current={k === active ? (s === current.slug ? 'page' : 'location') : undefined}
              >
                {
                  (f
                    ? ['Documentation', 'Référence API', 'Simulateur', 'Journal']
                    : ['Documentation', 'API reference', 'Playground', 'Changelog'])[k]
                }
              </Link>
            ))}
          </nav>
          <div className="d-tools">
            {button}
            <a className="d-repo" href={repository}>
              <GitBranch size={15} />
              GitHub
              <ArrowUpRight size={13} />
            </a>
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
            const next =
              index < 0 && e.key === 'ArrowUp'
                ? links.length - 1
                : index + (e.key === 'ArrowDown' ? 1 : -1)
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
            onChange={(e) => {
              setQuery(e.target.value)
              dialog.current?.querySelector('nav')?.scrollTo(0, 0)
            }}
          />
          <button aria-label={close} onClick={() => dialog.current?.close()}>
            <X size={20} />
          </button>
        </div>
        <SearchResults results={results} words={terms} close={() => dialog.current?.close()} />
        <div className="d-palette-foot">
          <span>↑ ↓ &nbsp; {f ? 'Parcourir' : 'Navigate'}</span>
          <span>↵ &nbsp; {f ? 'Ouvrir' : 'Open'}</span>
          <span>Esc &nbsp; {close}</span>
        </div>
      </dialog>
    </>
  )
}
export function Rail({ page }: { page: Page }) {
  const ref = useRef<HTMLDivElement>(null)
  useEffect(() => {
    const rail = ref.current
    const current = rail?.querySelector('a[aria-current]')
    if (!rail || !current) return
    const { top, bottom } = current.getBoundingClientRect()
    const frame = rail.getBoundingClientRect()
    if (top < frame.top || bottom > frame.bottom)
      rail.scrollTop += top - frame.top - frame.height / 2
  }, [page])
  return (
    <div ref={ref} className="d-rail">
      <Sidebar key={page.slug} current={page} />
    </div>
  )
}
