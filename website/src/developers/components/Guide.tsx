import type { ReactNode } from 'react'
import { Link2 } from 'lucide-react'
import { Link } from 'react-router'
import { useText } from '../../i18n/locale'
import { route, type Page, type Widget } from '../content/pages'
import {
  api,
  ids,
  contract,
  operations,
  required,
  parameters,
  metricNames,
  metrics,
  pathFor,
  reference,
  type Operation,
  type Param,
} from '../contracts/api'
import { statusesFor, codes, problemNames, problem, problems, statuses } from '../contracts/status'
import { schemas, type Schema } from '../contracts/schemas'
import { auth, pythonPages, jsPages, pandas, dashboard, snippet } from '../examples/requests'
import { defaults, rooms } from '../simulation/model'
import { Pagination, Publication, Rate } from './Demos'
import { CopyButton, Code, json, Request } from './Code'

function Parameter({ name }: { name: Param }) {
  const { french: f } = useText()
  const { schema, description } = parameters[name]
  return (
    <div>
      <dt>
        <code>{name}</code>
        <small>
          {schema.type}
          {'format' in schema && ' · ' + schema.format}
        </small>
        <span className={required(name) ? 'd-required' : ''}>
          {required(name) ? (f ? 'Obligatoire' : 'Required') : f ? 'Facultatif' : 'Optional'}
        </span>
      </dt>
      <dd>
        {description[Number(f)]}
        {'enum' in schema && (
          <div className="d-enum">
            {schema.enum.map((v) => (
              <code key={v}>{v}</code>
            ))}
          </div>
        )}
        {'default' in schema && (
          <div className="d-enum">
            <code>
              {schema.minimum}–{schema.maximum}
            </code>{' '}
            {f ? 'Par défaut' : 'Default'} <code>{schema.default}</code>
          </div>
        )}
      </dd>
    </div>
  )
}
function Fields({ id }: { id: Operation }) {
  const { french: f } = useText()
  const { params } = contract(id)
  if (!params.length)
    return <p>{f ? 'Aucun paramètre de chemin ou de requête.' : 'No path or query parameters.'}</p>
  return [true, false].map((path) => {
    const keys = params.filter((k) => (k === 'id') === path)
    return keys.length ? (
      <div key={String(path)} className="d-params">
        <h3>{path ? (f ? 'Chemin' : 'Path') : f ? 'Requête' : 'Query'}</h3>
        <dl className="d-def">
          {keys.map((k) => (
            <Parameter key={k} name={k} />
          ))}
        </dl>
      </div>
    ) : null
  })
}
function Tree({ schema, name }: { schema: Schema; name: string }) {
  const { french: f } = useText()
  const { properties, items, oneOf, format, type } = schema
  const label = (
    <>
      <code>{name}</code>{' '}
      <small>{format ?? (oneOf ? 'oneOf' : Array.isArray(type) ? type.join(' | ') : type)}</small>
    </>
  )
  if (!properties && !items && !oneOf)
    return (
      <div>
        {label}
        {schema.minimum != null && <small> · ≥ {schema.minimum}</small>}
        {schema.maximum != null && <small> · ≤ {schema.maximum}</small>}
        {schema.enum && <small> · {schema.enum.join(', ')}</small>}
      </div>
    )
  return (
    <details>
      <summary>{label}</summary>
      {properties &&
        Object.entries(properties).map(([field, s]) => (
          <Tree name={field} schema={s} key={field} />
        ))}
      {items && <Tree schema={items} name="[]" />}
      {oneOf?.map((s, i) => (
        <Tree key={i} name={i ? (f ? 'Période' : 'Period') : f ? 'Brute' : 'Raw'} schema={s} />
      ))}
    </details>
  )
}
export function Http({ id }: { id?: Operation }) {
  const { french: f } = useText()
  return (
    <div className="d-http">
      {(id ? statusesFor(id) : codes).map((n) => (
        <details key={n}>
          <summary>
            <code className={n >= 400 ? 'd-error' : 'd-ok'}>{n}</code> {statuses[n][0]}
          </summary>
          <p>{statuses[n][f ? 2 : 1]}</p>
          {!id &&
            problemNames
              .filter((k) => problems[k][0] === n)
              .map((k) => <Code key={k} label={k} text={json(problem(k).body)} />)}
        </details>
      ))}
    </div>
  )
}
function Block({ name, page }: { name: Exclude<Widget, 'aggregation'>; page: Page }) {
  const { french: f } = useText()
  const i = Number(f)
  const l = api.limits
  switch (name) {
    case 'directory':
      return (
        <>
          <code>{api.host}</code>
          <div className="d-directory">
            {ids.map((id) => (
              <Link key={id} to={route(reference(id))}>
                <span className="d-method">{api.method}</span>
                <div>
                  {operations[id].title[i]}
                  <code>{pathFor(id)}</code>
                </div>
              </Link>
            ))}
          </div>
        </>
      )
    case 'auth':
      return <Code label="HTTP" text={auth} />
    case 'format':
      return (
        <Code
          label={f ? 'Proposition' : 'Proposed'}
          text="rs_live_<key_identifier>_<random_secret>"
        />
      )
    case 'cache':
      return <Code label="HTTP" text={'If-None-Match: "demo-period-1205"'} />
    case 'fields':
      return <Fields id={page.operation!} />
    case 'schema':
      return (
        <div className="d-tree">
          <Tree name="200" schema={schemas[page.operation!]} />
        </div>
      )
    case 'status':
      return <Http id={page.operation} />
    case 'errors':
      return <Http />
    case 'scopes':
      return (
        <dl className="d-def">
          {[...new Set(ids.map((id) => operations[id].scope))].map((scope) => (
            <div key={scope}>
              <dt>
                <code>{scope}</code>
              </dt>
              <dd>
                {ids
                  .filter((id) => operations[id].scope === scope)
                  .map((id) => (
                    <Link className="d-link" key={id} to={route(reference(id))}>
                      {operations[id].title[i]}
                    </Link>
                  ))}
              </dd>
            </div>
          ))}
        </dl>
      )
    case 'limits':
      return (
        <table>
          <thead>
            <tr>
              <th>{f ? 'Ressource' : 'Resource'}</th>
              <th>{f ? 'Proposition' : 'Proposed'}</th>
            </tr>
          </thead>
          <tbody>
            {[
              [f ? 'Requêtes par clé' : 'Requests per key', l.perMinute + ' / min'],
              [f ? 'Rafale' : 'Burst', l.burst],
              [f ? 'Taille de page par défaut' : 'Default page size', l.page],
              [f ? 'Taille maximale' : 'Maximum page size', l.maxPage],
              [f ? 'Historique brut maximal' : 'Maximum raw history', l.historyHours + ' h'],
              [
                f ? 'Plage agrégée maximale' : 'Maximum aggregate range',
                l.aggregateDays + (f ? ' j' : ' d'),
              ],
              [f ? 'Tranches maximales' : 'Maximum buckets', l.buckets],
              [f ? 'Délai maximal' : 'Request timeout', l.timeout + ' s'],
            ].map(([label, value]) => (
              <tr key={label}>
                <td>{label}</td>
                <td>{value}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )
    case 'metricsTable':
      return (
        <dl className="d-def">
          {metricNames.map((k) => (
            <div key={k}>
              <dt>
                {metrics[k].name[i]} · <code>{k}</code>
              </dt>
              <dd>
                <small>
                  {f ? 'Télémétrie' : 'Telemetry'} {metrics[k].source} → {metrics[k].unit}
                </small>
                <p>{metrics[k].detail[i]}</p>
              </dd>
            </div>
          ))}
        </dl>
      )
    case 'publication':
      return <Publication />
    case 'pagination':
      return <Pagination />
    case 'rate':
      return <Rate />
    case 'python':
    case 'pandas':
      return <Code label="Python" text={name === 'python' ? pythonPages : pandas} />
    case 'javascript':
    case 'dashboard':
      return <Code label="JavaScript" text={name === 'javascript' ? jsPages : dashboard} />
    case 'rust':
      return <Code label="Rust" text={snippet('Rust', 'latest')} />
    case 'cpp':
      return <Code label="C++" text={snippet('C++', 'latest')} />
    default:
      return (
        <>
          <Request
            id={name}
            query={name === 'latest' ? { ...defaults(name), id: rooms[1].id } : undefined}
          />
          <Link className="d-link" to={route(reference(name))}>
            {operations[name].title[i]} →
          </Link>
        </>
      )
  }
}
export function Endpoint({ id }: { id: Operation }) {
  const { french: f } = useText()
  return (
    <div className="d-endpoint">
      <div>
        <span className="d-method">{api.method}</span>
        <code>
          {pathFor(id)
            .split('/')
            .slice(1)
            .map((part, k) => (
              <span key={k}>
                <wbr />/{part}
              </span>
            ))}
        </code>
        <CopyButton text={pathFor(id)} label={f ? 'Chemin' : 'Endpoint'} />
      </div>
      <div>
        <Link to={route('authentication')}>{f ? 'Portée requise' : 'Required scope'}</Link>
        <code>{operations[id].scope}</code>
      </div>
    </div>
  )
}
export function Guide({ page, aggregation }: { page: Page; aggregation: ReactNode }) {
  const { french: f } = useText()
  const i = Number(f)
  const id = page.operation
  return (
    <>
      {page.sections.map((section, index) => (
        <section key={section.id} id={section.id}>
          <h2>
            <Link to={'#' + section.id}>
              {page.slug === 'quickstart' ? (
                <>
                  <span className="d-number">{index + 1}</span>
                  {section.title[i].replace(/^\d+\. /, '')}
                </>
              ) : (
                section.title[i]
              )}
              <Link2 size={16} aria-hidden="true" />
            </Link>
          </h2>
          <p>{section.body[i]}</p>
          {section.widget === 'aggregation'
            ? aggregation
            : section.widget && <Block name={section.widget} page={page} />}
        </section>
      ))}
      {id && (
        <div className="d-more">
          {['publication', 'rate-limits', 'pagination', 'errors'].map((slug, k) => (
            <Link className="d-link" key={slug} to={route(slug)}>
              {
                (f
                  ? ['Publication', 'Quotas', 'Pagination', 'Erreurs']
                  : ['Publication', 'Rate limits', 'Pagination', 'Errors'])[k]
              }
            </Link>
          ))}
        </div>
      )}
    </>
  )
}
