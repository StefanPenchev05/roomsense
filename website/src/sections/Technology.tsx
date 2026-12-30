import { useEffect, useRef, useState } from 'react'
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
  Thermometer,
} from 'lucide-react'
import { technology } from '../i18n/technology'
import { scenes } from '../i18n/scenes'
import { metrics } from '../data/metrics'
import { useText } from '../i18n/locale'
import { Photo } from '../components/Photo'
import { TelemetryArt } from '../components/TelemetryArt'
import { journey } from '../i18n/journey'
import '../styles/technology.css'
import '../styles/journey.css'

const icons = [Radio, Cpu, LockKeyhole, Server, Network, Database, GitFork, Monitor]

function Board() {
  const { lang } = useText()
  const s = technology[lang]
  const [board, select] = useState(0)
  return (
    <div className="boards">
      <div className="board-copy">
        <h2>{s.hardware}</h2>
        <div className="mt-8">
          {s.boards.map(([name, body], i) => (
            <button
              className="board-info"
              key={i}
              onClick={() => select(i)}
              aria-pressed={i === board}
            >
              <b>{name}</b>
              <span>{body}</span>
            </button>
          ))}
        </div>
      </div>
      <figure>
        <div className="board-art">
          <div className={'macro macro-' + board}>
            <Photo name="hardware" alt={s.alt} />
          </div>
          <div className={'pin pin-' + board} key={board}>
            {s.boards[board][0]}
          </div>
        </div>
        <figcaption>{s.note}</figcaption>
      </figure>
      <svg className="wire" viewBox="0 0 1000 200" preserveAspectRatio="none" aria-hidden="true">
        <path
          pathLength="1"
          d="M578 1v42q0 15-15 15H88Q62 58 62 84v116"
          fill="none"
          stroke="#30456b"
        />
        <path
          pathLength="1"
          d="M578 1v42q0 15-15 15H88Q62 58 62 84v116"
          fill="none"
          stroke="#92bbff"
          strokeWidth="2"
          strokeDasharray=".16 1"
        />
      </svg>
    </div>
  )
}
function Journey({ detail }: { detail: boolean }) {
  const { lang, t } = useText()
  const s = technology[lang]
  const root = useRef<HTMLDivElement>(null)
  const [position, setPosition] = useState(0)
  const [selection, select] = useState<number | null>(null)
  const step = selection ?? position
  const manual = selection !== null
  const copy = journey[lang]
  const choose = (index: number | null) => {
    select(index)
    root.current?.dispatchEvent(new CustomEvent('roomsense:inspect', { detail: index }))
  }
  useEffect(() => {
    const el = root.current!
    function update(e: Event) {
      setPosition((e as CustomEvent<number>).detail)
    }
    el.addEventListener('roomsense:sample', update)
    return () => el.removeEventListener('roomsense:sample', update)
  }, [])
  return (
    <div id="flow" className={detail ? 'explainer' : 'journey'} ref={root}>
      <div className="flow-stage">
        {detail ? (
          <div className="split">
            <h2>{s.flow}</h2>
            <p>{s.caption}</p>
          </div>
        ) : (
          <div className="journey-title">
            <h2>{s.flow}</h2>
            <div className="sample">
              <strong>
                <Thermometer />
                {metrics[0].value.toLocaleString(lang)} °C
              </strong>
              <span>{t.demo}</span>
            </div>
          </div>
        )}
        {detail ? (
          <div className="sample">
            <strong>
              <Thermometer />
              {metrics[0].value.toLocaleString(lang)} °C
            </strong>
            <span>{t.demo}</span>
          </div>
        ) : (
          <div className="film">
            <TelemetryArt step={step} />
            <div
              className="scene-copy"
              id="explanation"
              aria-live={manual ? 'polite' : 'off'}
              aria-atomic="true"
            >
              <div className="scene-index">
                <b>0{step + 1}</b>
                <span>/</span>0{s.steps.length}
              </div>
              <h3>{s.steps[step][0]}</h3>
              <p>{copy.captions[step]}</p>
            </div>
            {step < 2 && <small className="render-note">{copy.concept}</small>}
          </div>
        )}
        <div className="journey-track">
          <svg
            className="trace-line"
            aria-hidden="true"
            viewBox="0 0 700 16"
            preserveAspectRatio="none"
          >
            <path d="M0 8H700" stroke="#273d60" strokeWidth="1.5" />
            <path
              pathLength="1"
              d="M0 8H700"
              stroke="#7fabff"
              strokeWidth="2"
              strokeDasharray="1"
              strokeDashoffset={1 - step / 7}
            />
          </svg>
          <span className="traveller" aria-hidden="true" style={{ left: (step / 7) * 100 + '%' }} />
          <ol className="flow">
            {s.steps.map(([name], i) => {
              const Icon = icons[i]
              return (
                <li key={i} className={i <= step ? 'passed' : ''}>
                  <button
                    aria-pressed={i === step}
                    aria-controls="explanation"
                    onClick={() => choose(i)}
                  >
                    <Icon />
                    <span>{name}</span>
                  </button>
                </li>
              )
            })}
          </ol>
        </div>
        {detail && (
          <div id="explanation" className="description" aria-live={manual ? 'polite' : 'off'}>
            <div key={step}>
              <h3 data-index={'0' + (step + 1)}>{s.steps[step][0]}</h3>
              <p>{s.steps[step][1]}</p>
            </div>
          </div>
        )}
        <noscript>
          <ol>
            {s.steps.slice(1).map(([name, body]) => (
              <li key={name}>
                <b>{name}</b>
                <p>{body}</p>
              </li>
            ))}
          </ol>
        </noscript>
        {!detail && (
          <div className="journey-foot">
            <p>
              {copy.proposal} · {copy.simulation}
            </p>
            {manual && (
              <button className="resume" onClick={() => choose(null)}>
                {scenes[lang].resume}
              </button>
            )}
            <Link to="/technology/" className="text-link">
              {s.next}
              <ArrowRight size={17} />
            </Link>
          </div>
        )}
      </div>
    </div>
  )
}

export function Technology({ detail = false }: { detail?: boolean }) {
  const { lang } = useText()
  const s = technology[lang]
  return (
    <section className="tech-zone">
      <div className="wrap-site">
        <Board />
        <Journey detail={detail} />
        {detail && (
          <div className="pb-28">
            <p className="max-w-3xl text-sm text-muted">{s.access}</p>
            <div className="split mt-24 items-start">
              <h2>{s.why}</h2>
              <p>{s.math}</p>
            </div>
          </div>
        )}
      </div>
    </section>
  )
}
