import { ArrowRight, CirclePlay } from 'lucide-react'
import { Link } from 'react-router'
import { asset } from '../components/Brand'
import { Overview } from '../components/Overview'
import { useText } from '../i18n/locale'

export function Hero() {
  const { t } = useText()
  return (
    <section className="hero">
      <div className="scene" aria-hidden="true">
        <picture>
          <source
            width="920"
            height="1227"
            media="(max-width:650px)"
            srcSet={asset('hall-mobile.webp')}
          />
          <img
            src={asset('hall.webp')}
            width="1862"
            height="845"
            srcSet={asset('hall-sm.webp') + ' 900w, ' + asset('hall.webp') + ' 1862w'}
            sizes="100vw"
            fetchPriority="high"
            alt=""
          />
        </picture>
      </div>
      <div className="headline">
        <h1>
          {t.title[0]}
          <br />
          <span>{t.title[1]}</span>
        </h1>
        <p>{t.intro}</p>
        <div className="actions">
          <Link to="/product/" className="btn primary">
            {t.explore}
            <ArrowRight size={18} />
          </Link>
          <Link to="/#how" className="btn">
            <CirclePlay size={18} />
            {t.how}
          </Link>
        </div>
      </div>
      <Overview />
    </section>
  )
}
