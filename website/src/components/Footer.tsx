import { ArrowRight, ArrowUpRight } from 'lucide-react'
import { Link } from 'react-router'
import { Brand, asset } from './Brand'
import { paths } from './Header'
import { available } from '../data/releases'
import { repository } from '../data/repository'
import { pages } from '../i18n/pages'
import { useText } from '../i18n/locale'
export function Closing() {
  const { lang, t } = useText()
  return (
    <section className="closing">
      <img width="1862" height="845" loading="lazy" src={asset('hall.webp')} alt="" />
      <h2>{pages[lang].close}</h2>
      <Link to={available ? '/download/' : '/#ranking'} className="btn primary mt-8">
        {available ? t.nav[5] : t.explore}
        <ArrowRight size={18} />
      </Link>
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
          </div>
          <div>
            <Link to={paths[3]}>{t.nav[3]}</Link>
            <Link to={paths[4]}>{t.nav[4]}</Link>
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
