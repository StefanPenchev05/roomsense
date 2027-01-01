import { ArrowRight, ArrowUpRight } from 'lucide-react'
import { Link } from 'react-router'
import { Brand } from './Brand'
import { Theatre } from './Theatre'
import { scenes } from '../i18n/scenes'
import { access } from '../i18n/access'
import { paths } from './Header'
import { available } from '../data/releases'
import { repository } from '../data/repository'
import { pages } from '../i18n/pages'
import { useText } from '../i18n/locale'
export function Closing() {
  const { lang, t } = useText()
  return (
    <section className="closing">
      <Theatre />
      <div className="wrap-site outro">
        <h2>{scenes[lang].close}</h2>
        <div className="actions">
          <Link to={available ? '/download/' : '/product/'} className="btn primary">
            {available ? t.nav[5] : scenes[lang].view}
            <ArrowRight size={18} />
          </Link>
          {!available && (
            <Link className="release-status" to="/download/">
              {pages[lang].soon} · {pages[lang].status}
            </Link>
          )}
        </div>
      </div>
    </section>
  )
}
export function Footer() {
  const { lang, t } = useText()
  const s = pages[lang]
  return (
    <footer>
      <div className="wrap-site">
        <div className="foot-grid">
          <div>
            <Link to="/" className="text-2xl">
              <Brand />
            </Link>
            <p className="mt-4 max-w-[32ch] text-sm text-muted">{s.tag}</p>
          </div>
          <div>
            {paths.slice(0, 3).map((href, i) => (
              <Link to={href} key={i}>
                {t.nav[i]}
              </Link>
            ))}
            <Link to="/product/#roles">{access[lang].link}</Link>
          </div>
          <div>
            <Link to={paths[3]}>{t.nav[3]}</Link>
            <Link to={paths[4]}>{t.nav[4]}</Link>
            <Link to="/developers/">{lang === 'fr' ? 'Développeurs' : 'Developers'}</Link>
            <a href={repository}>
              GitHub <ArrowUpRight size={14} />
            </a>
          </div>
          <div>
            <Link to="/download/">
              {t.nav[5]}
              <ArrowRight size={15} />
            </Link>
            <p className="text-sm text-muted">{available ? pages[lang].soon : s.status}</p>
          </div>
        </div>
        <div className="border-t border-line py-6 text-sm text-muted">© 2026 RoomSense</div>
      </div>
    </footer>
  )
}
