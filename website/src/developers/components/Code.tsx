import { useState, useRef, useEffect, type ReactNode } from 'react'
import { Copy, Check, WrapText } from 'lucide-react'
import { useText } from '../../i18n/locale'
import { languages, snippet, type Language } from '../examples/requests'
import { pathFor, type Operation, type Query } from '../contracts/api'
import { statusesFor, examplesFor, problem, statuses, type Status } from '../contracts/status'
import { simulate } from '../simulation/model'

const tokens =
  /("(?:[^"\\]|\\.)*"|\b(?:async|await|fn|def|match|pub|for|in|class|type|use|import|from|const|let|int|auto|return|while|if|struct|new|throw|break|None|True|null|false|true|curl|print|Authorization|Bearer|include|void|try|catch|export)\b|\b\d+(?:\.\d+)?\b)/g
export function syntax(text: string) {
  const parts = text.split(tokens)
  return parts.map((v, i) =>
    i % 2 ? (
      <span
        key={i}
        className={
          v[0] === '"' ? (parts[i + 1]?.startsWith(':') ? 'dk' : 'ds') : /^\d/.test(v) ? 'dn' : 'dw'
        }
      >
        {v}
      </span>
    ) : (
      v
    ),
  )
}

export function CopyButton({ text, label }: { text: string; label: string }) {
  const { french: f } = useText()
  const [saved, setSaved] = useState('')
  const timer = useRef<number>(undefined)
  useEffect(() => () => window.clearTimeout(timer.current), [])
  const hint = (f ? 'Copier' : 'Copy') + ' · ' + label
  async function copy() {
    try {
      await navigator.clipboard.writeText(text)
      setSaved(f ? 'Copié' : 'Copied')
    } catch {
      setSaved(f ? 'Copie impossible' : 'Copy failed')
    }
    window.clearTimeout(timer.current)
    timer.current = window.setTimeout(() => setSaved(''), 1800)
  }
  return (
    <button className="d-copy" aria-label={hint} type="button" onClick={copy} title={hint}>
      <span role="status">{saved}</span>
      {saved && saved.length < 8 ? <Check size={15} /> : <Copy size={15} />}
    </button>
  )
}

export function Code({
  text,
  label,
  children,
  languages,
  wrap = false,
}: {
  text: string
  label: string
  children?: ReactNode
  languages?: ReactNode
  wrap?: boolean
}) {
  const { french: f } = useText()
  const [wrapped, toggle] = useState(wrap)
  const wrapLabel = f ? 'Retour à la ligne' : 'Wrap lines'
  const lines = text.split('\n')
  return (
    <div className="d-code">
      <div className="d-code-bar">
        <strong>{label}</strong>
        {children}
        <button
          title={wrapLabel}
          type="button"
          aria-label={wrapLabel}
          aria-pressed={wrapped}
          onClick={() => toggle(!wrapped)}
        >
          <WrapText size={16} />
        </button>
        <CopyButton text={text} label={label} />
      </div>
      {languages}
      <pre className={wrapped ? 'd-wrap' : ''} tabIndex={0} aria-label={label} key={label}>
        <code>
          {text.length > 20000
            ? text
            : lines.length === 1
              ? syntax(text)
              : lines.map((l, i) => (
                  <span className="d-line" key={i} data-n={i + 1}>
                    {syntax(l)}
                    {i < lines.length - 1 ? '\n' : ''}
                  </span>
                ))}
        </code>
      </pre>
    </div>
  )
}

export function Request({ id, query }: { id: Operation; query?: Query }) {
  const [language, set] = useState<Language>('cURL')
  const { french: f } = useText()
  return (
    <Code
      label={(f ? 'Requête' : 'Request') + ' · ' + language}
      wrap
      text={snippet(language, id, query)}
      languages={
        <div className="d-tabs" role="group" aria-label={f ? 'Langage' : 'Language'}>
          {languages.map((l) => (
            <button
              type="button"
              key={l}
              title={l}
              aria-label={
                l === 'JavaScript' ? 'JS · JavaScript' : l === 'TypeScript' ? 'TS · TypeScript' : l
              }
              aria-pressed={l === language}
              onClick={() => set(l)}
            >
              {l === 'JavaScript' ? 'JS' : l === 'TypeScript' ? 'TS' : l}
            </button>
          ))}
        </div>
      }
    />
  )
}
export const json = (data: unknown) => JSON.stringify(data, null, 2)
export function ResponseExample({ id, query }: { id: Operation; query?: Query }) {
  const { french: f } = useText()
  const [status, set] = useState<Status>(200)
  const examples = examplesFor(id, status)
  const example =
    examples.find(
      (k) =>
        k ===
        (
          {
            aggregate: 'INVALID_RESOLUTION',
            history: 'INVALID_RANGE',
            rooms: 'INVALID_LIMIT',
            room: 'INVALID_ROOM',
            latest: 'INVALID_ROOM',
            metrics: 'INVALID_PARAMETER',
          } as const
        )[id],
    ) ?? examples[0]
  const text =
    status === 304
      ? 'HTTP/1.1 304 Not Modified'
      : json(example ? problem(example).body : simulate(id, query).body)
  return (
    <Code label={f ? 'Réponse' : 'Response'} text={text}>
      <select
        className={status >= 400 ? 'd-error' : 'd-ok'}
        value={status}
        aria-label={f ? 'Statut HTTP' : 'HTTP status'}
        onChange={(e) => set(Number(e.target.value) as Status)}
      >
        {statusesFor(id).map((n) => (
          <option key={n} value={n}>
            {n} {statuses[n][0]}
          </option>
        ))}
      </select>
    </Code>
  )
}

export function EndpointPath({ id }: { id: Operation }) {
  return (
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
  )
}
