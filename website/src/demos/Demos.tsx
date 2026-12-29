import { Component, type ReactNode, lazy, Suspense, useEffect, useRef, useState } from 'react'
import { useText } from '../i18n/locale'
import { product } from '../i18n/product'
import '../styles/demos.css'
const History = lazy(() => import('../charts/History'))
const Ranking = lazy(() => import('./Ranking').then((m) => ({ default: m.Ranking })))
class DemoBoundary extends Component<{ children: ReactNode; fallback: ReactNode }> {
  state = { failed: false }
  static getDerivedStateFromError() {
    return { failed: true }
  }
  render() {
    return this.state.failed ? this.props.fallback : this.props.children
  }
}
export function Demos() {
  const { lang, t } = useText()
  const s = product[lang]
  const fallbacks = s.fallback.map((content, i) => (
    <div className="demo-box" key={i}>
      <p>
        {t.demo} · {content}
      </p>
    </div>
  ))
  const ref = useRef<HTMLElement>(null)
  const [active, set] = useState(false)
  useEffect(() => {
    if (!('IntersectionObserver' in window)) {
      set(true)
      return
    }
    const observer = new IntersectionObserver(
      ([entry]) => {
        if (entry.isIntersecting) {
          set(true)
          observer.disconnect()
        }
      },
      { rootMargin: '750px' },
    )
    observer.observe(ref.current!)
    return () => observer.disconnect()
  }, [])
  return (
    <section id="features" className="wrap-site outline-none" ref={ref} tabIndex={-1}>
      {[
        [s.trends, s.body],
        [s.question, s.try],
      ].map(([title, body], i) => (
        <section className="demo-section" key={i} id={i ? 'ranking' : 'history'}>
          <div className="split">
            <h2>{title}</h2>
            <p>{body}</p>
          </div>
          <div className="demo-slot">
            <DemoBoundary fallback={fallbacks[i]}>
              <Suspense fallback={fallbacks[i]}>
                {active ? i ? <Ranking /> : <History /> : fallbacks[i]}
              </Suspense>
            </DemoBoundary>
          </div>
        </section>
      ))}
    </section>
  )
}
