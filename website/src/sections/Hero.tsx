import { ArrowDown, ArrowRight, CirclePlay } from 'lucide-react'
import { Link } from 'react-router'
import { Overview } from '../components/Overview'
import { Theatre } from '../components/Theatre'
import { useText } from '../i18n/locale'
import { scenes } from '../i18n/scenes'
import { metrics } from '../data/metrics'
import { useId, type CSSProperties } from 'react'
import '../styles/hero.css'

function SignalField() {
  const id = useId()
  return (
    <svg
      className="signal-field"
      aria-hidden="true"
      viewBox="0 0 1000 390"
      preserveAspectRatio="none"
    >
      <defs>
        <linearGradient id={id}>
          <stop stopColor="#648aff" stopOpacity="0" />
          <stop offset=".38" stopColor="#639dff" />
          <stop offset=".64" stopColor="#afe5ff" />
          <stop offset="1" stopColor="#5888fa" stopOpacity=".4" />
        </linearGradient>
      </defs>
      <g stroke={'url(#' + id + ')'} fill="none" strokeLinecap="round">
        {Array.from({ length: 17 }, (_, i) => (
          <path
            key={i}
            d={`M-8 ${302 + i * 2} C 272 ${310 - i * 4} 340 ${20 + i * 15} 590 ${122 + i * 7} S 844 ${312 - i * 16} 1020 ${142 - i * 6}`}
            strokeDasharray={i === 5 ? 'none' : '0.5 ' + (6 + (i % 3))}
            strokeWidth={i % 4 === 0 ? 2 : 1.15}
            opacity={i === 5 ? 0.85 : 0.58}
          />
        ))}
      </g>
    </svg>
  )
}

function Discovery() {
  const { t, lang } = useText()
  return (
    <div className="discovery outline-none" tabIndex={-1} id="readings">
      <div className="reading-title">
        <h2>{scenes[lang].readings}</h2>
        <p>{scenes[lang].note}</p>
      </div>
      <div className="readings">
        {metrics.map(({ icon: Icon, color, value, unit }, i) => (
          <div key={unit} className="anchor-point" style={{ '--metric': color } as CSSProperties}>
            <span className="beam" aria-hidden="true" />
            <div className="reading">
              <span>
                <Icon size={18} />
                {t.metrics[i]}
              </span>
              <strong>
                {value.toLocaleString(lang)} <small>{unit}</small>
              </strong>
            </div>
          </div>
        ))}
      </div>
    </div>
  )
}

export function Hero() {
  const { t, lang } = useText()
  const s = scenes[lang]
  return (
    <section className="hero">
      <div className="hero-take">
        <div className="opening">
          <div className="scene">
            <Theatre opening />
          </div>
          <div className="field">
            <SignalField />
          </div>
          <div className="headline wrap-site">
            <h1>
              {s.title.map((line, i) => (
                <span key={i}>
                  <span>
                    {i === 1 ? ' ' : ''}
                    {line}
                  </span>
                </span>
              ))}
            </h1>
            <p>{t.intro}</p>
            <div className="actions">
              <Link to="/product/" className="btn primary">
                {t.explore}
                <ArrowRight size={18} />
              </Link>
              <Link to="/#how" className="see-how">
                <CirclePlay size={22} />
                {t.how}
              </Link>
            </div>
          </div>
          <div className="scroll-cue wrap-site">
            <Link to="/#readings">
              <ArrowDown size={17} />
              {s.scroll}
            </Link>
            <span aria-hidden="true">
              <i />
            </span>
          </div>
        </div>
        <Discovery />
        <div className="app-stage">
          <h2>{t.title.join(' ')}</h2>
          <Overview />
        </div>
      </div>
    </section>
  )
}
