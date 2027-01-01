import { useState } from 'react'
import { useText } from '../../i18n/locale'
import { metrics } from '../contracts/api'
import { type Reading } from '../simulation/model'

const time = (r: Reading) => (r.period_start ?? r.observed_at)!
export function Trend({ rows, raw = [] }: { rows: Reading[]; raw?: Reading[] }) {
  const { french: f } = useText()
  const [selected, setSelected] = useState<number>()
  if (!rows.length)
    return (
      <p className="d-note">
        {f ? 'Aucune valeur publiable dans cette plage.' : 'No publishable readings in this range.'}
      </p>
    )
  const index = Math.min(selected ?? rows.length - 1, rows.length - 1)
  const current = rows[index]
  const points = rows.concat(raw)
  const values = points.map((r) => r.value)
  const min = Math.floor(Math.min(...values)),
    max = Math.max(min + 1, Math.ceil(Math.max(...values)))
  const first = Math.min(Date.parse(time(rows[0])), Date.parse(time(raw[0] ?? rows[0])))
  const last = Math.max(
    Date.parse(rows.at(-1)!.period_end ?? time(rows.at(-1)!)),
    Date.parse(time(raw.at(-1) ?? rows.at(-1)!)),
  )
  const tick = (t: number) => new Date(t).toISOString().slice(11, last - first > 360000 ? 16 : 19)
  function inspect(clientX: number, bounds: DOMRect) {
    const px = ((clientX - bounds.left) / bounds.width) * 500
    const at = first + ((px - 6) / 488) * (last - first)
    let lo = 0,
      hi = rows.length - 1
    while (lo < hi) {
      const mid = Math.ceil((lo + hi) / 2)
      if (Date.parse(time(rows[mid])) <= at) lo = mid
      else hi = mid - 1
    }
    setSelected(lo)
  }
  const x = (t: string) => 6 + (488 * (Date.parse(t) - first)) / (last - first || 1)
  const y = (v: number) => 10 + (130 * (max - v)) / (max - min)
  const colour = 'var(--color-' + current.metric + ')'
  const step = rows[0].period_end
    ? Date.parse(rows[0].period_end) - Date.parse(time(rows[0]))
    : 10000
  const line = rows
    .map((r, i) => {
      const start = time(r),
        end = r.period_end
      const gap = !i || Date.parse(start) - Date.parse(time(rows[i - 1])) > step
      return (gap ? 'M' : 'L') + x(start) + ' ' + y(r.value) + (end ? 'H' + x(end) : '')
    })
    .join('')
  const selectedX = x(time(current))
  const label = metrics[current.metric].name[Number(f)]
  const quality = current.quality === 'valid' ? (f ? 'Valide' : 'Valid') : f ? 'Partiel' : 'Partial'
  return (
    <figure className="d-trend">
      <figcaption>
        <span>
          <i style={{ background: colour }} />
          {label} · Simulation
        </span>
        <b>
          {current.value} {current.unit}
        </b>
      </figcaption>
      <div className="d-plot" aria-hidden="true">
        <div>
          <span>{max}</span>
          <span>{(max + min) / 2}</span>
          <span>{min}</span>
        </div>
        <svg
          viewBox="0 0 500 150"
          preserveAspectRatio="none"
          onPointerDown={(e) => inspect(e.clientX, e.currentTarget.getBoundingClientRect())}
          onPointerMove={(e) => {
            if (e.pointerType === 'mouse')
              inspect(e.clientX, e.currentTarget.getBoundingClientRect())
          }}
        >
          {[10, 42.5, 75, 107.5, 140].map((h) => (
            <path key={h} d={'M0 ' + h + 'H500'} stroke="var(--color-line)" strokeDasharray="4 5" />
          ))}
          {!raw.length &&
            rows.map(
              (r) =>
                r.period_end && (
                  <rect
                    key={time(r)}
                    x={x(time(r))}
                    width={x(r.period_end) - x(time(r))}
                    y={y(r.value)}
                    height={140 - y(r.value)}
                    fill={colour}
                    opacity={0.13}
                  />
                ),
            )}
          {raw.map((r) => (
            <circle
              key={time(r)}
              cx={x(time(r))}
              cy={y(r.value)}
              r={1.85}
              opacity={0.8}
              fill="var(--color-muted)"
            />
          ))}
          <path
            d={line}
            stroke={colour}
            strokeWidth="2.5"
            vectorEffect="non-scaling-stroke"
            fill="none"
            strokeLinejoin="round"
          />
          <path d={'M' + selectedX + ' 5V145'} stroke="var(--color-subtle)" strokeDasharray="3 4" />
          {['white', colour].map((stroke, k) => (
            <path
              key={stroke}
              d={'M' + selectedX + ' ' + y(current.value) + 'h0.01'}
              stroke={stroke}
              strokeWidth={k ? 8 : 11}
              vectorEffect="non-scaling-stroke"
              strokeLinecap="round"
            />
          ))}
        </svg>
      </div>
      <div className="d-axis">
        <span>{tick(first)}</span>
        <span>UTC</span>
        {last !== first && <span>{tick(last)}</span>}
      </div>
      <input
        aria-label={f ? 'Examiner un point' : 'Inspect point'}
        aria-valuetext={
          time(current) + ' · ' + current.value + ' ' + current.unit + ' · ' + quality
        }
        style={{ accentColor: colour }}
        type="range"
        min={0}
        max={rows.length - 1}
        value={index}
        onChange={(e) => setSelected(+e.target.value)}
      />
      <div className="d-readout">
        <span>
          {time(current).replace('T', ' ')}
          {current.period_end ? ' – ' + current.period_end.slice(11, 19) + 'Z' : ''}
        </span>
        <span>
          {quality} · {index + 1}/{rows.length}
        </span>
      </div>
      <details>
        <summary>{f ? 'Valeurs exactes' : 'Exact values'}</summary>
        <div className="d-scroll" tabIndex={0}>
          <table>
            <thead>
              <tr>
                <th>UTC</th>
                <th>{current.unit}</th>
                <th>{f ? 'Qualité' : 'Quality'}</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((r) => (
                <tr key={time(r)}>
                  <td>{time(r).replace('T', ' ')}</td>
                  <td>{r.value}</td>
                  <td>
                    {r.quality === 'partial' ? (f ? 'Partiel' : 'Partial') : f ? 'Valide' : 'Valid'}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
    </figure>
  )
}
