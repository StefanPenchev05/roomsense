import { useState, useSyncExternalStore } from 'react'
import { useText } from '../i18n/locale'
import { Link, useLocation } from 'react-router'
import { Play, RotateCcw, ArrowUpRight, LockKeyhole } from 'lucide-react'
import { route } from './content/pages'
import {
  contract,
  ids,
  operations,
  urlFor,
  reference,
  type Operation,
  type Query,
  parameters,
} from './contracts/api'
import { auth } from './examples/requests'
import { now, defaults, iso, options, rooms, simulate, type Scenario } from './simulation/model'
import { MetricField } from './components/Demos'
import { EndpointPath, Code, Request, CopyButton } from './components/Code'
import { ResponsePanel, Views } from './components/Result'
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
// Pages prerenders the default request. Apply query presets only after hydration.
const subscribe = () => () => {}
export function Playground() {
  const location = useLocation()
  const search = useSyncExternalStore(
    subscribe,
    () => location.search,
    () => '',
  )
  return <Workspace key={search} search={search} />
}
function Workspace({ search }: { search: string }) {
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
  const [panel, setPanel] = useState(0)
  const [run, count] = useState(0)
  function reset(op: Operation) {
    setPanel(0)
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

  const cursor =
    result?.status === 200 && result.body.meta && 'next_cursor' in result.body.meta
      ? result.body.meta.next_cursor
      : null

  const url = urlFor(id, query)
  const title = f ? 'Requête' : 'Request'
  function submit(q: Query) {
    set(simulate(id, q, scenario))
    count(run + 1)
    if (matchMedia('(max-width: 900px)').matches) {
      requestAnimationFrame(() => {
        const panel = document.getElementById('result')
        panel?.focus({ preventScroll: true })
        panel?.closest('section')?.scrollIntoView({ block: 'start' })
      })
    }
  }
  return (
    <div className="d-play">
      <form
        onSubmit={(e) => {
          e.preventDefault()
          submit(query)
        }}
      >
        <div className="d-send" id="request" tabIndex={-1}>
          <div className="d-target">
            <span className="d-method">GET</span>
            <label>
              <span className="sr-only">{f ? 'Opération' : 'Endpoint'}</span>
              <select
                name="endpoint"
                value={id}
                onChange={(e) => reset(e.target.value as Operation)}
              >
                {ids.map((k) => (
                  <option key={k} value={k}>
                    {operations[k].title[i]}
                  </option>
                ))}
              </select>
            </label>
          </div>
          <div className="d-url">
            <code>{url}</code>
            <CopyButton text={url} label="URL" />
          </div>
          <div className="d-buttons">
            <button type="submit" className="d-primary">
              <Play size={16} />
              {f ? 'Lancer la simulation' : 'Run simulation'}
            </button>
          </div>
        </div>
        <section className="d-panel d-request" aria-label={title}>
          <div className="d-panel-bar">
            <h2>
              <ArrowUpRight size={17} />
              {title}
            </h2>
            <button type="button" onClick={() => reset(id)}>
              <RotateCcw size={14} />
              {f ? 'Réinitialiser' : 'Reset'}
            </button>
          </div>
          <Views
            name={title}
            labels={
              f
                ? ['Paramètres', 'Accès', 'En-têtes', 'Code']
                : ['Parameters', 'Auth', 'Headers', 'Code']
            }
            active={panel}
            change={setPanel}
          />
          <div className="d-config">
            <Link to={route(reference(id))}>
              <span className="d-method">GET</span>
              <EndpointPath id={id} />
              <ArrowUpRight size={15} />
            </Link>
            {panel === 0 && (
              <>
                {params.length ? (
                  <div className="d-fields">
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
                                ·{' '}
                                {r.metrics.length === 1
                                  ? r.metrics[0]
                                  : f
                                    ? '4 mesures'
                                    : '4 metrics'}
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
                    {params.includes('metric') && (
                      <MetricField value={query.metric!} change={(metric) => update({ metric })} />
                    )}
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
                    {params.includes('from') &&
                      (['from', 'to'] as const).map((k) => (
                        <label key={k}>
                          {k === 'from' ? (f ? 'Début' : 'From') : f ? 'Fin' : 'To'} · UTC
                          <input
                            name={k}
                            type="datetime-local"
                            value={query[k]?.slice(0, 16)}
                            onChange={(e) =>
                              update({ [k]: e.target.value ? e.target.value + ':00Z' : '' })
                            }
                          />
                        </label>
                      ))}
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
                ) : (
                  <p>
                    {f
                      ? 'Aucun paramètre pour cette opération.'
                      : 'This endpoint takes no parameters.'}
                  </p>
                )}
                <button type="button" className="d-access" onClick={() => setPanel(1)}>
                  <LockKeyhole size={15} />
                  {scenarios[scenario][i]} · {scope}
                </button>
              </>
            )}
            {panel === 1 && (
              <>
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

                <p>
                  {f
                    ? 'Sélectionnez un scénario pour simuler l’accès. Aucune clé réelle n’est utilisée.'
                    : 'Select a scenario to simulate access. The playground never uses a real key.'}
                </p>
                <Code text={auth} label={f ? 'Format attendu' : 'Expected format'} wrap />
              </>
            )}
            {panel === 2 && (
              <>
                <Code
                  text={
                    scenario === 'MISSING_KEY'
                      ? 'Accept: application/json'
                      : 'Accept: application/json\n' +
                        (scenario === 'INVALID_KEY'
                          ? 'Authorization: Bearer INVALID_DEMO_KEY'
                          : auth)
                  }
                  label={f ? 'En-têtes simulés' : 'Simulated headers'}
                  wrap
                />
                <p>
                  {f
                    ? 'Choisissez le scénario dans Accès.'
                    : 'Choose an authentication scenario under Auth.'}
                </p>
              </>
            )}
            {panel === 3 && <Request id={id} query={query} />}
            <small>
              {panel !== 0 && scope + ' · '}
              {f ? 'Horloge fixe' : 'Fixed clock'} {iso(now)}
              <br />
              {f
                ? '24 h de données fictives, délai de 15 min. Les exemples montrent une requête authentifiée. Les scénarios ne changent que la simulation.'
                : '24 hours of synthetic readings, delayed 15 min. Code shows the authenticated request. Scenarios affect only the simulation.'}
            </small>
            <div className="d-buttons d-run-mobile">
              <button type="button" onClick={() => submit(query)} className="d-primary">
                <Play size={15} />
                {f ? 'Lancer la simulation' : 'Run simulation'}
              </button>
            </div>
          </div>
        </section>
      </form>
      <ResponsePanel
        key={run}
        result={result}
        chart={result?.status === 200 && (id === 'history' || id === 'aggregate')}
        advance={
          cursor
            ? () => {
                const q = { ...query, cursor }
                edit(q)
                submit(q)
              }
            : undefined
        }
      />
    </div>
  )
}
