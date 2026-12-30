import { useState, type CSSProperties } from 'react'
import { motion, useReducedMotion } from 'motion/react'
import { RotateCcw } from 'lucide-react'
import { metrics } from '../data/metrics'
import { rank, rooms, defaults } from '../data/demo'
import { useText } from '../i18n/locale'
import { product } from '../i18n/product'
import { Comparison } from '../charts/Radar'

export function Ranking() {
  const { t, lang } = useText()
  const s = product[lang]
  const [values, set] = useState(defaults)
  const [more, show] = useState(false)
  const reduce = useReducedMotion()
  const { ranked, weights } = rank(values)
  const winner = ranked[0]
  const fit: readonly number[] = winner.fit
  return (
    <div className="demo-box">
      <div className="experiment">
        <div>
          <div className="flex items-center justify-between gap-2">
            <h3>{s.weight}</h3>
            <button className="reset" onClick={() => set(defaults)}>
              <RotateCcw size={14} />
              {s.reset}
            </button>
          </div>
          <div className="controls">
            <div className="donut" aria-hidden="true">
              <svg viewBox="0 0 100 100" width="100" height="100">
                {weights.map((weight, i) => {
                  const start = weights.slice(0, i).reduce((a, b) => a + b, 0)
                  return (
                    <circle
                      key={i}
                      pathLength="100"
                      cx="50"
                      cy="50"
                      r="41"
                      fill="none"
                      stroke={metrics[i].color}
                      strokeWidth="17"
                      strokeDasharray={weight * 100 + ' 100'}
                      strokeDashoffset={-start * 100}
                      transform="rotate(-90 50 50)"
                    />
                  )
                })}
              </svg>
              <b>
                {weights.reduce((sum, w) => sum + w, 0).toLocaleString(lang, { style: 'percent' })}
              </b>
            </div>
            <div>
              {metrics.map(({ color, icon: Icon }, i) => (
                <label key={i}>
                  <span>
                    <Icon size={18} style={{ color }} />
                    {t.metrics[i]}
                    <strong>
                      {weights[i].toLocaleString(lang, {
                        style: 'percent',
                        maximumFractionDigits: 1,
                      })}
                    </strong>
                  </span>
                  <input
                    type="range"
                    min="1"
                    max="10"
                    value={values[i]}
                    aria-label={t.metrics[i]}
                    aria-valuetext={values[i] + '/10 · ' + (weights[i] * 100).toFixed(1) + '%'}
                    style={{ color, '--pct': ((values[i] - 1) * 100) / 9 + '%' } as CSSProperties}
                    onChange={(event) => set(values.with(i, Number(event.target.value)))}
                  />
                </label>
              ))}
            </div>
          </div>
        </div>
        <div>
          <h3>{s.rank}</h3>
          <ol className="bars">
            {ranked.map(({ name, score }, i) => (
              <motion.li
                layout={!reduce ? 'position' : false}
                transition={{ duration: 0.25 }}
                key={name}
              >
                <div className="flex justify-between">
                  <span>
                    {i + 1}. {name}
                  </span>
                  <strong>{score.toLocaleString(lang, { maximumFractionDigits: 1 })} / 100</strong>
                </div>
                <div className="bar">
                  <div style={{ transform: 'scaleX(' + score / 100 + ')' }} />
                </div>
              </motion.li>
            ))}
          </ol>
          <div className="winner" aria-live="polite" aria-atomic="true">
            <div
              className="progress"
              style={{ background: 'conic-gradient(#57dbc6 ' + winner.score + '%,#293448 0)' }}
            >
              <b>{Math.round(winner.score)}%</b>
            </div>
            <div key={winner.name} className="winner-copy">
              <strong>
                {s.best} · {winner.name}
              </strong>
              <p>
                {s.strong} · {t.metrics[fit.indexOf(Math.max(...winner.fit))]}
              </p>
              <p>
                {s.weak} · {t.metrics[fit.indexOf(Math.min(...winner.fit))]}
              </p>
            </div>
          </div>
        </div>
      </div>
      <details onToggle={(e) => show(e.currentTarget.open)}>
        <summary>{s.compare}</summary>
        {more && <Comparison />}
      </details>
      <details>
        <summary>{s.checks} (3)</summary>
        {rooms.map(
          (room) =>
            room.block && (
              <p key={room.name}>
                {room.name} · {s.reasons[room.block]}
              </p>
            ),
        )}
      </details>
      <p className="mt-4 text-sm text-muted">
        {t.demo} · {s.model}
      </p>
    </div>
  )
}
