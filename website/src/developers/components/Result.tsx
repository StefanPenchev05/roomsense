import { useState } from 'react'
import { ArrowDownLeft, ArrowUp, ArrowRight } from 'lucide-react'
import { useText } from '../../i18n/locale'
import { series, type Result } from '../simulation/model'
import { statuses } from '../contracts/status'
import { Code, json, CopyButton } from './Code'
import { Trend } from './Trend'

function JsonNode({ name, value, depth = 0 }: { name: string; value: unknown; depth?: number }) {
  const [expanded, expand] = useState(depth < 2)
  if (value === null || typeof value !== 'object')
    return (
      <div>
        <code>{name}</code> <samp>{json(value)}</samp>
      </div>
    )
  const entries = Object.entries(value)
  return (
    <details open={expanded} onToggle={(e) => expand(e.currentTarget.open)}>
      <summary>
        <code>{name}</code>{' '}
        <small>
          {Array.isArray(value) ? '[' + entries.length + ']' : '{' + entries.length + '}'}
        </small>
      </summary>
      {expanded &&
        entries.map(([key, v]) => <JsonNode key={key} name={key} value={v} depth={depth + 1} />)}
    </details>
  )
}
export function Views({
  labels,
  active,
  change,
  name,
}: {
  labels: string[]
  active: number
  change: (n: number) => void
  name: string
}) {
  return (
    <div className="d-tabs" role="group" aria-label={name}>
      {labels.map((label, index) => (
        <button
          type="button"
          aria-pressed={active === index}
          key={label}
          onClick={() => change(index)}
        >
          {label}
        </button>
      ))}
    </div>
  )
}
export function ResponsePanel({
  result,
  chart,
  advance,
}: {
  result: Result | null
  chart: boolean
  advance?: () => void
}) {
  const { french: f } = useText()
  const [view, setView] = useState(0)
  const labels = f ? ['JSON', 'Arbre', 'En-têtes'] : ['JSON', 'Tree', 'Headers']
  if (chart) labels.push(f ? 'Courbe' : 'Chart')
  const title = f ? 'Réponse' : 'Response'
  const body = result ? json(result.body) : ''
  const headers =
    result &&
    [
      'Content-Type: ' + (result.status === 200 ? 'application/json' : 'application/problem+json'),
      ...Object.entries('headers' in result ? result.headers : {}).map(([k, v]) => k + ': ' + v),
    ].join('\n')
  return (
    <section className="d-results d-panel" aria-label={title}>
      <div className="d-panel-bar">
        <h2>
          <ArrowDownLeft size={17} />
          {title}
        </h2>
        <div role="status" tabIndex={-1} id="result">
          {result && (
            <b className={result.status === 200 ? 'd-ok' : 'd-error'}>
              {result.status} {statuses[result.status][0]}
            </b>
          )}
        </div>
        {result && view !== 0 && <CopyButton text={body} label="JSON" />}
      </div>
      {result ? (
        <div className="d-return">
          <Views labels={labels} active={view} change={setView} name={title} />
          {result.status !== 200 && (
            <div className="d-warning">
              <strong>{result.body.code}</strong>
              <p>{statuses[result.status][f ? 2 : 1]}</p>
              {'Retry-After' in result.headers && (
                <code>Retry-After: {result.headers['Retry-After']}</code>
              )}
            </div>
          )}
          {advance && (
            <div className="d-advance">
              <code>meta.next_cursor</code>
              <button type="button" onClick={advance}>
                {f ? 'Page suivante' : 'Next page'}
                <ArrowRight size={14} />
              </button>
            </div>
          )}
          {view === 0 && <Code label={f ? 'Réponse simulée' : 'Simulated response'} text={body} />}
          {view === 1 && (
            <div className="d-tree d-json" tabIndex={0}>
              <JsonNode name="JSON" value={result.body} />
            </div>
          )}
          {view === 2 && headers && (
            <Code label={f ? 'En-têtes simulés' : 'Simulated headers'} text={headers} />
          )}
          {view === 3 && <Trend rows={series(result)} />}
        </div>
      ) : (
        <p className="d-blank">
          {f
            ? 'Lancez la simulation pour voir la réponse.'
            : 'Run the simulation to see the response.'}
        </p>
      )}
      <a className="d-back" href="#request">
        <ArrowUp size={15} />
        {f ? 'Revenir à la requête' : 'Back to request'}
      </a>
    </section>
  )
}
