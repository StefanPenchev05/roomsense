import { BadgeCheck, Check, LockKeyhole, Network, Server, Workflow } from 'lucide-react'
import { type ReactNode, useId } from 'react'
import { defaults, rank } from '../data/demo'
import { metrics } from '../data/metrics'
import { useText } from '../i18n/locale'
import { journey } from '../i18n/journey'
import { Photo } from './Photo'
import { Overview } from './Overview'

function Sensors() {
  return (
    <>
      <div className="lab-view">
        <Photo name="lab" />
      </div>
      <div className="sensor-view">
        <Photo name="sensor" />
        <span className="sensing">
          <i />
        </span>
      </div>
    </>
  )
}

function Arduino() {
  const { lang } = useText()
  return (
    <>
      <div className="micro-board">
        <Photo name="hardware" />
        <svg viewBox="0 0 680 426">
          {[
            'M119 221l36 -11 26 15 42 -13 26 21 24 -7 33 31',
            'M132 235l22 -7 23 14 42 -14 22 17 26 -9 29 24',
            'M130 248l24 -8 19 14 44 -15 20 18 26 -9 20 16',
          ].map((d) => (
            <Signal d={d} key={d} />
          ))}
        </svg>
      </div>
      <div className="payload">
        <small>{journey[lang].packet}</small>
        <code>
          {'{'}
          <br />
          &nbsp; "device_id": <em>"node-01"</em>,<br />
          &nbsp; "message_id": <em>"boot42-100"</em>,<br />
          &nbsp; "temperature_c": <b>{metrics[0].value}</b>
          <br />
          {'}'}
        </code>
      </div>
    </>
  )
}

// A single coordinate system keeps the packet and the processing layers aligned.
function Blueprint({ children }: { children: ReactNode }) {
  const id = useId()
  return (
    <svg className="blueprint" viewBox="0 0 800 440" fill="none">
      <defs>
        <linearGradient id={id} x2="1" y2="1">
          <stop stopColor="#609aff" />
          <stop offset=".47" stopColor="#1c489e" />
          <stop offset="1" stopColor="#0d1933" />
        </linearGradient>
      </defs>
      <g fill={'url(#' + id + ')'}>{children}</g>
    </svg>
  )
}

function Signal({ d }: { d: string }) {
  return (
    <g fill="none" strokeLinecap="round">
      <path d={d} stroke="#6597f1" strokeOpacity=".44" strokeWidth="1.5" />
      <path
        d={d}
        className="packet"
        pathLength="1"
        stroke="#abdfff"
        strokeWidth="3.5"
        strokeDasharray=".062 1"
        strokeDashoffset="-.52"
      />
    </g>
  )
}
function Gateway() {
  const { lang } = useText()
  return (
    <Blueprint>
      <g className="tunnel">
        {Array.from({ length: 19 }, (_, i) => (
          <ellipse
            key={i}
            cx={100 + i * 33}
            cy="212"
            rx={36 + Math.sin(i * 0.18) * 13}
            ry={92 + Math.sin(i * 0.18) * 64}
            fill="none"
            stroke="#659dff"
            strokeWidth={i % 3 === 0 ? 2 : 1}
            opacity={0.15 + Math.sin(i * 0.18) * 0.58}
          />
        ))}
      </g>
      {[-2, -1, 0, 1, 2].map((n) => (
        <Signal
          key={n}
          d={`M18 ${212 + n * 27} C250 ${212 + n * 27} 235 212 400 212 S550 ${212 + n * 27} 780 ${212 + n * 27}`}
        />
      ))}
      <g className="gate-lock">
        <rect x="320" y="130" width="160" height="164" rx="40" stroke="#99c9ff" strokeWidth="2" />
        <rect x="329" y="139" width="142" height="146" rx="32" fill="#091e46" stroke="#74a7ff" />
        <LockKeyhole x={365} y={156} width={70} height={70} strokeWidth={1.5} color="#dcecff" />
        <text x="400" y="261">
          TLS
        </text>
      </g>
      <text className="confirmed" x="400" y="410">
        ✓ {journey[lang].channel}
      </text>
    </Blueprint>
  )
}

function Backend() {
  const { lang } = useText()
  const s = journey[lang]
  return (
    <Blueprint>
      {s.checks.map((title, i) => (
        <g transform={'translate(' + i * 56 + ' ' + i * 101 + ')'} key={i}>
          <Signal d={`M0 94H140l30 -21H${620 - i * 45}l30 -21h58`} />
          <g className="slab">
            <path d="M132 74l89 -51h303l-88 51v55H132z" fill="#102442" stroke="#5d94df" />
            <path d="M436 74l88 -51v52l-88 54z" fill="#162e59" stroke="#5d94df" />
            <path d="M132 74l89 -51h303l-88 51z" stroke="#8ebdff" />
            <circle cx="162" cy="102" r="6" fill="#63efc4" />
            <text x="186" y="111" textAnchor="start">
              {title}
            </text>
            {Array.from({ length: 6 }, (_, j) => (
              <path
                key={j}
                d={`M${449 + j * 12} ${79 - j * 7}v25`}
                stroke="#609cec"
                strokeWidth="3"
              />
            ))}
          </g>
        </g>
      ))}
      <text x="400" y="411" className="pending">
        {s.pending}
      </text>
    </Blueprint>
  )
}
function Broker() {
  const { lang } = useText()
  const s = journey[lang]
  return (
    <Blueprint>
      {[-2, -1, 0, 1, 2].map((i) => (
        <Signal
          key={i}
          d={`M115 197C210 197 230 ${197 + i * 63} 350 197H450C570 ${197 + i * 63} 590 197 690 197`}
        />
      ))}
      {[Server, Network, Workflow].map((Icon, i) => {
        const x = 115 + i * 285
        return (
          <g key={i} transform={'translate(' + x + ' 197)'}>
            <g className="hub">
              {i === 1 && (
                <>
                  <circle r="102" fill="none" stroke="#396cd4" />
                  <circle
                    r="118"
                    fill="none"
                    stroke="#477acf"
                    strokeDasharray="2 12"
                    strokeWidth="6"
                  />
                </>
              )}
              <circle r={i === 1 ? 80 : 55} stroke="#a3caff" strokeWidth="2" />
              <circle r={i === 1 ? 70 : 47} fill="#0c1a34" />
              <Icon x={-25} y={-25} width={50} height={50} color="#c6e1ff" strokeWidth={1.6} />
            </g>
            <text y={i === 1 ? 164 : 107}>{[s.gateway, 'Mosquitto', s.worker][i]}</text>
          </g>
        )
      })}
      <text className="pending" x="400" y="409">
        {s.received} · {s.pending}
      </text>
    </Blueprint>
  )
}

function Archive() {
  const { lang } = useText()
  const s = journey[lang]
  const points =
    '316,268 357,239 397,248 439,199 481,208 522,183 562,179 603,149 644,162 684,121 728,109'
  return (
    <Blueprint>
      {[0, 1, 2].map((i) => (
        <g key={i} transform={'translate(0 ' + (2 - i) * 58 + ')'}>
          <g className="disk">
            <path d="M44 120a93 30 0 0 0 186 0v52a93 30 0 0 1-186 0Z" stroke="#81adff" />
            <ellipse
              cx="137"
              cy="120"
              rx="93"
              ry="30"
              fill="#224899"
              stroke="#a6cfff"
              strokeWidth="2"
            />
            <circle cx="198" cy="166" r="5" fill="#8affda" />
          </g>
        </g>
      ))}
      <Signal d="M231 211H258L315 268" />
      <text x="139" y="380" className="confirmed">
        ✓ {s.saved}
      </text>
      {[0, 1, 2, 3, 4].map((i) => (
        <path key={i} d={'M315 ' + (109 + i * 49) + 'H729'} stroke="#94bbff" strokeOpacity=".22" />
      ))}
      <polygon points={points + ' 728,305 316,305'} opacity=".24" className="history-fill" />
      <polyline
        points={points}
        fill="none"
        stroke="#81bbff"
        strokeWidth="5"
        pathLength="1"
        className="history-line"
      />
      <g className="commit-point">
        <circle cx="728" cy="109" r="18" fill="#659aff" opacity=".3" />
        <circle cx="728" cy="109" r="9" fill="#c6e9ff" />
        <text x="691" y="72">
          {metrics[0].value.toLocaleString(lang)} °C
        </text>
      </g>
      <text x="316" y="344">
        09:00
      </text>
      <text x="728" y="344">
        10:00
      </text>
      <text x="522" y="398">
        {s.history}
      </text>
    </Blueprint>
  )
}

const { weights, ranked } = rank(defaults)
function Decision() {
  const { lang, t } = useText()
  const s = journey[lang]
  return (
    <div className="weighting">
      <div className="qualified">
        <BadgeCheck />
        {s.eligible}
      </div>
      <div className="influence">
        <div>
          <strong>{s.factor}</strong>
          {metrics.map(({ color, icon: Icon }, i) => (
            <div className="factor" key={i}>
              <Icon style={{ color }} />
              {t.metrics[i]}
              <b>
                {weights[i].toLocaleString(lang, { style: 'percent', maximumFractionDigits: 1 })}
              </b>
            </div>
          ))}
        </div>
        <div>
          <strong>{s.best}</strong>
          {ranked.map(({ name, score }) => (
            <div className="place" key={name}>
              <div>
                {name}
                <b>{score.toLocaleString(lang, { maximumFractionDigits: 1 })}</b>
              </div>
              <div>
                <i style={{ width: score + '%' }} />
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}

function Desktop() {
  const { lang } = useText()
  return (
    <div className="terminal">
      <Overview />
      <strong className="recommend">
        <Check />
        {journey[lang].best} · {ranked[0].name}
      </strong>
    </div>
  )
}
const art = [Sensors, Arduino, Gateway, Backend, Broker, Archive, Decision, Desktop]
export function TelemetryArt({ step }: { step: number }) {
  return (
    <div className="telemetry-art" aria-hidden="true" inert>
      {art.map((Frame, i) => (
        <div key={i} className="shot" data-visible={i === step}>
          <div className="lens">
            <Frame />
          </div>
        </div>
      ))}
    </div>
  )
}
