import { available } from '../data/releases'
import { pages } from '../i18n/pages'
import { useEffect, useRef, useState } from 'react'
import { Link, useLocation } from 'react-router'
import { Download, Globe2, Menu, X } from 'lucide-react'
import { useText } from '../i18n/locale'
import { Brand } from './Brand'

export const paths = ['/product/', '/#features', '/#how', '/technology/', '/team/', '/download/']
export function Header({ switchLanguage }: { switchLanguage: () => void }) {
  const { t, french, lang } = useText()
  const { pathname, hash } = useLocation()
  const [open, setOpen] = useState(false)
  const [compact, setCompact] = useState(false)
  const toggle = useRef<HTMLButtonElement>(null)
  useEffect(() => {
    const update = () => setCompact(window.scrollY > 30)
    update()
    window.addEventListener('scroll', update, { passive: true })
    return () => window.removeEventListener('scroll', update)
  }, [])
  const item = (path: string, i: number) => (
    <Link
      key={path}
      to={path}
      aria-current={
        path === (pathname.endsWith('/') ? pathname : pathname + '/') + hash ? 'page' : undefined
      }
      onClick={() => setOpen(false)}
    >
      {t.nav[i]}
      {i === 5 && !available && <small className="ml-3 text-muted">{pages[lang].status}</small>}
    </Link>
  )
  const developerLink = (
    <Link to="/developers/" onClick={() => setOpen(false)}>
      {french ? 'Développeurs' : 'Developers'}
    </Link>
  )
  return (
    <header
      className={['mast', compact ? 'compact' : '', open ? 'expanded' : ''].join(' ')}
      onKeyDown={(e) => {
        if (e.key === 'Escape' && open) {
          setOpen(false)
          toggle.current?.focus()
        }
      }}
      onBlur={(e) => {
        if (!e.currentTarget.contains(e.relatedTarget)) setOpen(false)
      }}
    >
      <a href="#main" className="sr-only focus:not-sr-only focus:absolute focus:bg-night">
        {t.skip}
      </a>
      <div className="mast-row wrap-site">
        <Link to="/" className="flex items-center text-[22px]" onClick={() => setOpen(false)}>
          <Brand />
        </Link>
        <nav className="wide">
          {paths.slice(0, 5).map(item)}
          {developerLink}
        </nav>
        <div className="flex items-center gap-3 sm:gap-6">
          <button
            className="language"
            onClick={switchLanguage}
            aria-label={(french ? 'FR' : 'EN') + ' · ' + t.language}
          >
            <Globe2 size={16} />
            {french ? 'FR' : 'EN'}
          </button>
          <Link
            to="/download/"
            onClick={() => setOpen(false)}
            className="download"
            title={available ? t.nav[5] : pages[lang].status}
            aria-current={pathname.startsWith('/download') ? 'page' : undefined}
          >
            <Download size={16} strokeWidth={2.2} />
            {t.nav[5]}
          </Link>
          <button
            ref={toggle}
            aria-label={t.menu}
            aria-expanded={open}
            aria-controls="nav-panel"
            className="toggle"
            onClick={() => setOpen(!open)}
          >
            {open ? <X /> : <Menu />}
          </button>
        </div>
      </div>
      <nav id="nav-panel" hidden={!open}>
        {paths.slice(0, 5).map(item)}
        {developerLink}
        {item(paths[5], 5)}
      </nav>
    </header>
  )
}
