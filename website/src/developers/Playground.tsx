import { useState } from 'react'
import { useText } from '../i18n/locale'
import { Link, useLocation } from 'react-router'
import { Play, RotateCcw } from 'lucide-react'
import { route } from './content/pages'
import {
  contract,
  ids,
  operations,
  pathFor,
  reference,
  type Operation,
  type Query,
  parameters,
} from './contracts/api'
import { statuses } from './contracts/status'
import {
  now,
  defaults,
  iso,
  options,
  rooms,
  simulate,
  series,
  type Scenario,
} from './simulation/model'
import { MetricField } from './components/Demos'
import { Code, Request, json } from './components/Code'
import { Trend } from './components/Trend'
const scenarios = {
  normal: ['Valid key', 'Clé valide'],
  MISSING_KEY: ['Missing key', 'Clé absente'],
  INVALID_KEY: ['Invalid key', 'Clé invalide'],
  INSUFFICIENT_SCOPE: ['Missing scope', 'Droits insuffisants'],
  ROOM_NOT_FOUND: ['Private room', 'Salle privée'],
  RESTRICTED_METRIC: ['Restricted metric', 'Mesure restreinte'],
  RATE_LIMITED: ['Rate limit', 'Quota atteint'],
  INTERNAL_ERROR: ['Server error', 'Erreur serveur'],
  UNAVAILABLE: ['Service unavailable', 'Service indisponible'],
}
export function Playground() {
  const { search } = useLocation()
  const preset = ids.find((id) => new URLSearchParams(search).get('op') === id) ?? 'history'
  const [id, select] = useState<Operation>(preset)
  const [query, edit] = useState<Query>(() => {
    const room = new URLSearchParams(search).get('room')
    return id === 'latest' && rooms.some((r) => r.id === room) ? { id: room! } : defaults(id)
  })
  const [scenario, setScenario] = useState<Scenario>('normal')
  const [result, set] = useState<ReturnType<typeof simulate> | null>(() => simulate(id, query))
  const { french: f } = useText(),
    i = Number(f)
  function reset(op: Operation) {
    select(op)
    edit(defaults(op))
    setScenario('normal')
    set(null)
  }
  function update(changes: Query) {
    edit({ ...query, ...('cursor' in query ? { cursor: '' } : {}), ...changes })
    set(null)
  }
  const { params, scope } = contract(id)
  const rows = result ? series(result) : []
  const cursor =
    result?.status === 200 && result.body.meta && 'next_cursor' in result.body.meta
      ? result.body.meta.next_cursor
      : null
  return (
    <div className="d-play">
      <form
        onSubmit={(e) => {
          e.preventDefault()
          set(simulate(id, query, scenario))
          if (matchMedia('(max-width: 1200px)').matches) {
            requestAnimationFrame(() => {
              const panel = document.getElementById('result')
              panel?.focus({ preventScroll: true })
              panel?.scrollIntoView({ block: 'start' })
            })
          }
        }}
      >
        <label>
          {f ? 'Opération' : 'Endpoint'}
          <select name="endpoint" value={id} onChange={(e) => reset(e.target.value as Operation)}>
            {ids.map((k) => (
              <option key={k} value={k}>
                {operations[k].title[i]}
              </option>
            ))}
          </select>
        </label>
        <Link to={route(reference(id))}>
          <code>GET {pathFor(id)}</code>
        </Link>
        <div className="d-fields">
          <label>
            {f ? 'Scénario' : 'Scenario'}
            <select
              name="scenario"
              value={scenario}
              onChange={(e) => {
                setScenario(e.target.value as Scenario)
                set(null)
              }}
            >
              {options(id).map((k) => (
                <option value={k} key={k}>
                  {scenarios[k][i]}
                </option>
              ))}
            </select>
          </label>
          {params.includes('metric') && (
            <MetricField value={query.metric!} change={(metric) => update({ metric })} />
          )}
          {params.includes('id') && (
            <>
              <label className="d-full">
                {f ? 'Salle fictive' : 'Sample room'}
                <select
                  name="room"
                  value={rooms.find((r) => r.id === query.id)?.id ?? ''}
                  onChange={(e) => update({ id: e.target.value })}
                >
                  <option value="">{f ? 'Autre UUID' : 'Custom UUID'}</option>
                  {rooms.map((r) => (
                    <option key={r.id} value={r.id}>
                      {r.name} ·{' '}
                      {r.minimum_resolution_seconds
                        ? r.minimum_resolution_seconds + ' s'
                        : f
                          ? 'Brute'
                          : 'Raw'}{' '}
                      · {r.metrics.length === 1 ? r.metrics[0] : f ? '4 mesures' : '4 metrics'}
                    </option>
                  ))}
                </select>
              </label>
              <label className="d-full">
                {f ? 'Identifiant public' : 'Public ID'}
                <input
                  name="id"
                  autoComplete="off"
                  maxLength={64}
                  value={query.id}
                  onChange={(e) => update({ id: e.target.value })}
                />
              </label>
            </>
          )}
          {params.includes('from') &&
            (['from', 'to'] as const).map((k) => (
              <label key={k}>
                {k === 'from' ? (f ? 'Début' : 'From') : f ? 'Fin' : 'To'} · UTC
                <input
                  name={k}
                  type="datetime-local"
                  value={query[k]?.slice(0, 16)}
                  onChange={(e) => update({ [k]: e.target.value ? e.target.value + ':00Z' : '' })}
                />
              </label>
            ))}
          {params.includes('interval') && (
            <label>
              {f ? 'Intervalle' : 'Interval'}
              <select
                name="interval"
                value={query.interval}
                onChange={(e) => update({ interval: e.target.value })}
              >
                {parameters.interval.schema.enum.map((n) => (
                  <option value={n} key={n}>
                    {n / 60} min
                  </option>
                ))}
              </select>
            </label>
          )}
          {params.includes('limit') && (
            <>
              <label>
                {f ? 'Taille de page' : 'Page size'}
                <input
                  name="limit"
                  type="number"
                  step="any"
                  placeholder={String(parameters.limit.schema.default)}
                  value={query.limit}
                  onChange={(e) => update({ limit: e.target.value })}
                />
              </label>
              <label>
                {f ? 'Curseur' : 'Cursor'}
                <input
                  name="cursor"
                  maxLength={100}
                  placeholder={f ? 'Facultatif' : 'Optional'}
                  value={query.cursor}
                  onChange={(e) => update({ cursor: e.target.value })}
                />
              </label>
            </>
          )}
        </div>
        <small>
          {scope} · {f ? 'Horloge fixe' : 'Fixed clock'} {iso(now)}
          <br />
          {f
            ? '24 h de données fictives, délai de 15 min. Les exemples montrent une requête authentifiée. Les scénarios ne changent que la simulation.'
            : '24 hours of synthetic readings, delayed 15 min. Code shows the authenticated request. Scenarios affect only the simulation.'}
        </small>
        <div className="d-buttons">
          <button className="d-primary" type="submit">
            <Play size={16} />
            {f ? 'Simuler la requête' : 'Run simulation'}
          </button>
          <button type="button" onClick={() => reset(id)}>
            <RotateCcw size={15} />
            {f ? 'Réinitialiser' : 'Reset'}
          </button>
        </div>
      </form>
      <div className="d-results">
        <Request id={id} query={query} />
        <div role="status" tabIndex={-1} id="result">
          {result ? (
            <>
              <b>
                {result.status} {statuses[result.status][0]}
              </b>
              {result.status !== 200 && (
                <>
                  <p>{statuses[result.status][f ? 2 : 1]}</p>
                  {'Retry-After' in result.headers && <code>Retry-After: 1</code>}
                </>
              )}
            </>
          ) : (
            <p>
              {f
                ? 'Lancez la simulation pour voir la réponse.'
                : 'Run the simulation to see the response.'}
            </p>
          )}
        </div>
        {result && (
          <>
            {result.status === 200 && (id === 'history' || id === 'aggregate') && (
              <Trend rows={rows} key={json(query)} />
            )}
            {cursor && (
              <div className="d-buttons">
                <button
                  onClick={() => {
                    const q = { ...query, cursor }
                    edit(q)
                    set(simulate(id, q, scenario))
                  }}
                >
                  {f ? 'Page suivante' : 'Next page'} →
                </button>
              </div>
            )}
            <Code label={f ? 'Réponse simulée' : 'Simulated response'} text={json(result.body)} />
          </>
        )}
      </div>
    </div>
  )
}
