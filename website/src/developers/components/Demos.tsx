import { useState } from 'react'
import { useText } from '../../i18n/locale'
import { api, metrics, metricNames, type Metric } from '../contracts/api'
import { defaults, now, iso, publication, series, simulate, rooms } from '../simulation/model'
import { Trend } from './Trend'
import { Code, json } from './Code'

export function MetricField({ value, change }: { value: string; change: (v: Metric) => void }) {
  const { french: f } = useText()
  return (
    <label>
      {f ? 'Mesure' : 'Metric'}
      <select name="metric" value={value} onChange={(e) => change(e.target.value as Metric)}>
        {metricNames.map((k) => (
          <option key={k} value={k}>
            {metrics[k].name[Number(f)]}
          </option>
        ))}
      </select>
    </label>
  )
}
export function Aggregation() {
  const { french: f } = useText()
  const [interval, set] = useState('900')
  const [metric, choose] = useState<Metric>('temperature')
  const q = {
    ...defaults('aggregate'),
    from: iso(now - api.delay - 3900),
    to: iso(now - api.delay - 300),
    metric,
    id: rooms[2].id,
    interval,
  }
  const raw = series(
    simulate('history', {
      ...defaults('history'),
      from: q.from,
      to: q.to,
      id: q.id,
      metric,
      limit: '500',
    }),
  )
  const rows = series(simulate('aggregate', q))
  return (
    <div className="d-demo">
      <div className="d-fields">
        <MetricField value={metric} change={choose} />
        <label>
          {f ? 'Intervalle' : 'Interval'}
          <select value={interval} onChange={(e) => set(e.target.value)}>
            {[300, 900, 1800, 3600].map((n) => (
              <option key={n} value={n}>
                {n / 60} min
              </option>
            ))}
          </select>
        </label>
      </div>
      <p aria-live="polite">
        {raw.length} {f ? 'lectures brutes (points)' : 'raw samples (dots)'} → {rows.length}{' '}
        {metric === 'noise' ? (f ? 'maxima' : 'peaks') : f ? 'moyennes' : 'means'}{' '}
        {f ? '(trait)' : '(line)'}
      </p>
      <Trend key={metric + interval} rows={rows} raw={raw} />
      <small>
        {f
          ? 'Une lecture toutes les 10 secondes. Les lacunes réduisent la couverture.'
          : 'One sample every 10 seconds. Gaps reduce coverage.'}
      </small>
    </div>
  )
}
export function Publication() {
  const { french: f } = useText()
  const [resolution, setResolution] = useState<number>(api.resolution)
  const [delay, setDelay] = useState<number>(api.delay)
  const [metric, choose] = useState<Metric>('temperature')
  const [time, setTime] = useState('12:02')
  const [access, setAccess] = useState('public')
  const start = Date.parse('2027-01-01T' + time + ':00Z') / 1000
  const { start: open, close, release, published } = publication(start, resolution, delay)
  const display = (n: number) => iso(n).slice(11, 16)
  return (
    <div className="d-demo">
      <strong>
        {f ? 'Horloge simulée' : 'Simulation clock'} · 2027-01-01 · {display(now)} UTC
      </strong>
      <div className="d-fields">
        <MetricField value={metric} change={choose} />
        <label>
          {f ? 'Observation UTC' : 'Observation UTC'}
          <input type="time" value={time} onChange={(e) => setTime(e.target.value)} />
        </label>
        <label>
          {f ? 'Résolution minimale' : 'Minimum resolution'}
          <select value={resolution} onChange={(e) => setResolution(+e.target.value)}>
            {[0, 300, 900, 1800, 3600].map((n) => (
              <option key={n} value={n}>
                {n ? n / 60 + ' min' : f ? 'Brute' : 'Raw'}
              </option>
            ))}
          </select>
        </label>
        <label>
          {f ? 'Délai' : 'Delay'}
          <select value={delay} onChange={(e) => setDelay(+e.target.value)}>
            {[0, 300, 900, 1800, 3600].map((n) => (
              <option key={n} value={n}>
                {n / 60} min
              </option>
            ))}
          </select>
        </label>
        <label>
          {f ? 'Visibilité' : 'Visibility'}
          <select value={access} onChange={(e) => setAccess(e.target.value)}>
            <option value="public">{f ? 'Publique' : 'Public'}</option>
            <option value="private">{f ? 'Salle privée' : 'Private room'}</option>
            <option value="restricted">{f ? 'Mesure restreinte' : 'Restricted metric'}</option>
          </select>
        </label>
      </div>
      {time ? (
        <div aria-live="polite">
          <ol className="d-timeline">
            <li>
              {f ? 'Lecture brute' : 'Raw reading'} <b>{display(start)}</b>
            </li>
            <li>
              {resolution ? (f ? 'Tranche' : 'Bucket') : f ? 'Sans agrégation' : 'No aggregation'}{' '}
              <b>
                {display(open)} – {display(close)}
              </b>
            </li>
            <li>
              {f ? 'Clôture' : 'Close'} <b>{display(close)}</b>
            </li>
            <li>
              {f ? 'Publication au plus tôt' : 'Earliest release'}{' '}
              <b>
                {display(release)}
                {iso(release).slice(0, 10) !== '2027-01-01' ? ' (+1d)' : ''}
              </b>
            </li>
          </ol>
          <b>
            {metrics[metric].name[Number(f)]} ·{' '}
            {access !== 'public'
              ? f
                ? 'Accès refusé'
                : 'Access denied'
              : published
                ? f
                  ? 'Publiable'
                  : 'Publishable'
                : f
                  ? 'En attente'
                  : 'Waiting for release'}
          </b>
        </div>
      ) : (
        <p>{f ? 'Choisissez une heure.' : 'Select a time.'}</p>
      )}
    </div>
  )
}
export function Pagination() {
  const { french: f } = useText()
  const [stack, setStack] = useState([''])
  const query = { ...defaults('history'), limit: '4', cursor: stack.at(-1) }
  const r = simulate('history', query)
  if (r.status !== 200 || !r.body.meta || !('next_cursor' in r.body.meta)) return null
  const next = r.body.meta.next_cursor
  return (
    <div className="d-demo">
      <p>Studio B · {f ? 'Simulation locale' : 'Local simulation'}</p>
      <div className="d-buttons">
        <button disabled={stack.length === 1} onClick={() => setStack(stack.slice(0, -1))}>
          {f ? 'Précédente' : 'Previous'}
        </button>
        <span aria-live="polite">Page {stack.length}</span>
        <button disabled={!next} onClick={() => next && setStack([...stack, next])}>
          {f ? 'Suivante' : 'Next page'}
        </button>
      </div>
      <div className="d-pages" aria-hidden>
        {series(simulate('history')).map((r, i) => (
          <i
            key={r.period_start}
            className={Math.floor(i / 4) === stack.length - 1 ? 'active' : ''}
          />
        ))}
      </div>
      <small>
        cursor = {query.cursor || '—'} → next_cursor = {next ?? 'null'}
      </small>
      <Code text={json(r.body)} label="JSON" />
    </div>
  )
}
export function Rate() {
  const { french: f } = useText()
  const { burst, perMinute } = api.limits
  const [state, set] = useState({ tokens: Number(burst), status: '' })
  const send = (n: number) =>
    set({
      tokens: Math.max(state.tokens - n, 0),
      status: state.tokens < n ? '429 · Retry-After: 1' : '200 OK',
    })
  return (
    <div className="d-demo">
      <p role="status">
        {state.tokens} / {burst} {f ? 'jetons simulés' : 'simulated tokens'} · {state.status}
      </p>
      <div className="d-pages" aria-hidden>
        {Array.from({ length: burst }, (_, i) => (
          <i key={i} className={i < state.tokens ? 'active' : ''} />
        ))}
      </div>
      <div className="d-buttons">
        <button onClick={() => send(1)}>{f ? 'Envoyer' : 'Send'} 1</button>
        <button onClick={() => send(burst)}>
          {f ? 'Envoyer' : 'Send'} {burst}
        </button>
        <button
          onClick={() =>
            set({ tokens: Math.min(burst, state.tokens + perMinute / 60), status: '' })
          }
        >
          +1 s
        </button>
        <button onClick={() => set({ tokens: burst, status: '' })}>
          {f ? 'Réinitialiser' : 'Reset'}
        </button>
      </div>
    </div>
  )
}
