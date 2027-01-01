import { useState, type ReactNode } from 'react'
import { Copy, Check } from 'lucide-react'
import { useText } from '../../i18n/locale'
import { languages, snippet, type Language } from '../examples/requests'
import type { Operation, Query } from '../contracts/api'
import { statusesFor, examplesFor, problem, statuses, type Status } from '../contracts/status'
import { simulate } from '../simulation/model'

const tokens =
  /("(?:[^"\\]|\\.)*"|\b(?:async|await|fn|use|import|from|const|let|int|auto|return|while|if|struct|new|throw|break|None|True|null|false|true|curl|print|Authorization|Bearer)\b|\b\d+(?:\.\d+)?\b)/g
function syntax(text: string) {
  if (text.length > 20000) return text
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
export function Code({
  text,
  label,
  children,
}: {
  text: string
  label: string
  children?: ReactNode
}) {
  const { french: f } = useText()
  const [saved, setSaved] = useState('')
  const hint = f ? 'Copier' : 'Copy'
  async function copy() {
    try {
      await navigator.clipboard.writeText(text)
      setSaved(f ? 'Copié' : 'Copied')
    } catch {
      setSaved(f ? 'Copie impossible' : 'Copy failed')
    }
    setTimeout(() => setSaved(''), 2000)
  }
  return (
    <div className="d-code">
      <div>
        <strong>{label}</strong>
        {children}
        <button aria-label={hint + ' · ' + label} type="button" onClick={copy} title={hint}>
          <span role="status">{saved}</span>
          {saved && saved.length < 8 ? <Check size={16} /> : <Copy size={16} />}
        </button>
      </div>
      <pre tabIndex={0} aria-label={label}>
        <code>{syntax(text)}</code>
      </pre>
    </div>
  )
}
export function Request({ id, query }: { id: Operation; query?: Query }) {
  const [language, set] = useState<Language>('cURL')
  const { french: f } = useText()
  return (
    <Code label={f ? 'Requête' : 'Request'} text={snippet(language, id, query)}>
      <select
        aria-label={f ? 'Langage' : 'Language'}
        value={language}
        onChange={(e) => set(e.target.value as Language)}
      >
        {languages.map((l) => (
          <option key={l}>{l}</option>
        ))}
      </select>
    </Code>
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
    <Code label={f ? 'Exemple' : 'Example'} text={text}>
      <select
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
