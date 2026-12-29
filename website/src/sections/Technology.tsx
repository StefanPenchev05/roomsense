import { useState } from 'react'
import { Link } from 'react-router'
import {
  ArrowRight,
  Cpu,
  Database,
  GitFork,
  LockKeyhole,
  Monitor,
  Network,
  Radio,
  Server,
} from 'lucide-react'
import { technology } from '../i18n/technology'
import { useText } from '../i18n/locale'
import { Photo } from '../components/Photo'
import '../styles/technology.css'
const icons = [Radio, Cpu, LockKeyhole, Server, Network, Database, GitFork, Monitor]
export function Technology({ detail = false }: { detail?: boolean }) {
  const { lang } = useText()
  const s = technology[lang]
  const [step, set] = useState(0)
  const [board, select] = useState(0)
  return (
    <section className="tech-zone">
      <div className="wrap-site">
        <div className="boards">
          <div>
            <h2>{s.hardware}</h2>
            <div className="mt-8">
              {s.boards.map(([name, body], i) => (
                <button
                  className="board-info"
                  key={name}
                  onClick={() => select(i)}
                  aria-pressed={i === board}
                >
                  <b>{name}</b>
                  <span>{body}</span>
                </button>
              ))}
            </div>
          </div>
          <figure className="reveal-mask">
            <div className="board-art">
              <Photo name="hardware" alt={s.alt} />
              <div className={'pin pin-' + board} key={board}>
                {s.boards[board][0]}
              </div>
            </div>
            <figcaption className="mt-5 text-sm text-muted">{s.note}</figcaption>
          </figure>
        </div>
        <div className="space-site" id="flow">
          <div className="split">
            <h2>{s.flow}</h2>
            <p>{s.caption}</p>
          </div>
          <ol className="flow">
            {s.steps.map(([name], i) => {
              const Icon = icons[i]
              return (
                <li key={i} className={i <= step ? 'passed' : ''}>
                  <button
                    aria-pressed={i === step}
                    aria-controls="explanation"
                    onClick={() => set(i)}
                  >
                    <Icon />
                    <span>{name}</span>
                  </button>
                </li>
              )
            })}
          </ol>
          <div id="explanation" className="description" aria-live="polite">
            <div key={step}>
              <h3>{s.steps[step][0]}</h3>
              <p>{s.steps[step][1]}</p>
            </div>
          </div>
          {detail ? (
            <>
              <p className="mt-6 max-w-3xl text-sm text-muted">{s.access}</p>
              <div className="split mt-24 items-start">
                <h2>{s.why}</h2>
                <p>{s.math}</p>
              </div>
            </>
          ) : (
            <Link to="/technology/" className="text-link">
              {s.next}
              <ArrowRight size={17} />
            </Link>
          )}
        </div>
      </div>
    </section>
  )
}
