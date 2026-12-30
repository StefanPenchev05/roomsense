import { Check, Cpu, AudioLines } from 'lucide-react'
import { metrics } from '../data/metrics'
import { story } from '../i18n/story'
import { scenes } from '../i18n/scenes'
import { useText } from '../i18n/locale'
import { Photo } from './Photo'

function Sense() {
  const { lang, t } = useText()
  return (
    <>
      <Photo name="seminar" />
      <div className="capture">
        {metrics.map(({ icon: Icon, color, value, unit }, i) => (
          <span key={unit}>
            <Icon style={{ color }} />
            <span className="sr-only">{t.metrics[i]}</span>
            {value.toLocaleString(lang)} {unit}
          </span>
        ))}
      </div>
      <svg className="feed" aria-hidden="true" viewBox="0 0 400 180" preserveAspectRatio="none">
        {metrics.map(({ color, unit }, i) => (
          <g key={unit} fill="none" stroke={color}>
            <path
              pathLength="1"
              opacity=".8"
              d={`M${50 + i * 100} 0v45 Q${50 + i * 100} 90 200 90V180`}
            />
            <path
              pathLength="1"
              strokeWidth="4"
              strokeDasharray=".055 1"
              d={`M${50 + i * 100} 0v45 Q${50 + i * 100} 90 200 90V180`}
            />
          </g>
        ))}
      </svg>
      <span className="sensor">
        <Cpu />
        Arduino
      </span>
    </>
  )
}

function Understand() {
  const { lang } = useText()
  const s = scenes[lang]
  const values = [48, 49, 47, 51, 43, 45, 43, 39, 42, 37, 39, 36, 38]
  const points = values.map((v, i) => [i * 32, (52 - v) * 6])
  return (
    <div className="evaluation">
      <p>{s.history}</p>
      <strong>
        <AudioLines />
        38 dBA
      </strong>
      <svg viewBox="-4 -4 392 116" aria-hidden="true">
        {[0, 1, 2, 3].map((i) => (
          <path key={i} d={`M0 ${i * 36}h384`} stroke="#ffffff20" />
        ))}
        <polyline
          points={points.join(' ')}
          pathLength="1"
          fill="none"
          stroke="var(--color-noise)"
          strokeWidth="2.5"
        />
        {points.map(([x, y]) => (
          <circle key={x} cx={x} cy={y} r={4} fill="#ffb365" />
        ))}
      </svg>
      <div className="checks">
        <span>
          <Check />
          16 {s.seats}
        </span>
        <span>
          <Check />
          {s.current}
        </span>
      </div>
    </div>
  )
}

// Illustrative contributions in points. Eligibility is checked before either score.
const contributions = [
  [18, 9, 18, 49],
  [15, 8, 14, 24],
]
function Decide() {
  const { lang, t } = useText()
  const s = scenes[lang]
  return (
    <div className="result">
      <p>{s.contribution}</p>
      {story[lang].rooms.map((room, i) => (
        <div className="score" key={room}>
          <div>
            {room}
            <b>{contributions[i].reduce((a, b) => a + b)} / 100</b>
          </div>
          <div className="parts">
            {contributions[i].map((points, j) => (
              <span key={j} style={{ width: points + '%', background: metrics[j].color }}>
                <span className="sr-only">
                  {t.metrics[j]} +{points}
                </span>
              </span>
            ))}
          </div>
          <small>
            <AudioLines />
            {t.metrics[3]} · {i ? 55 : 38} dBA <b>+{contributions[i][3]}</b>
          </small>
        </div>
      ))}
      <strong>
        <Check />
        {s.best} · {story[lang].rooms[0]}
      </strong>
    </div>
  )
}
const frames = [Sense, Understand, Decide]
export function DecisionFrame({ index }: { index: number }) {
  const { lang, t } = useText()
  const [, , title, reading] = story[lang].stages[index]
  const Frame = frames[index]
  return (
    <figure className={'decision-frame frame-' + index}>
      <figcaption>
        {title}
        <small>{t.demo}</small>
      </figcaption>
      <Frame />
      <p className="sr-only">{reading}</p>
    </figure>
  )
}
