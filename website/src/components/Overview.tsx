import { useId, useState } from 'react'
import {
  Activity,
  Bell,
  BellRing,
  ChartNoAxesCombined,
  ChevronDown,
  DoorOpen,
  Cpu,
  LayoutDashboard,
  Radio,
  Search,
  SlidersHorizontal,
  Sparkles,
  Sun,
  PanelLeft,
} from 'lucide-react'
import { useText } from '../i18n/locale'
import { metrics, samples } from '../data/metrics'
import { Brand } from './Brand'
import '../styles/overview.css'

const icons = [
  LayoutDashboard,
  Radio,
  ChartNoAxesCombined,
  Sparkles,
  SlidersHorizontal,
  DoorOpen,
  Cpu,
  BellRing,
  Activity,
]
function Spark({ index, large = false }: { index: number; large?: boolean }) {
  const id = useId()
  const points = samples[index]
  const w = large ? 450 : 164
  const coords = points.map((y, i) => [(i * w) / (points.length - 1), 52 - y])
  const d = coords.map(([x, y], i) => (i ? 'L' + x.toFixed(1) + ' ' + y : 'M0 ' + y)).join(' ')
  return (
    <svg
      className={large ? 'large-chart' : 'little-chart'}
      viewBox={'0 0 ' + w + ' 54'}
      preserveAspectRatio="none"
      aria-hidden="true"
      style={{ color: metrics[index].color }}
    >
      <defs>
        <linearGradient id={id} x2="0" y2="100%">
          <stop stopColor="currentColor" stopOpacity=".4" />
          <stop offset="1" stopColor="currentColor" stopOpacity="0" />
        </linearGradient>
      </defs>
      <path d={d + 'V54H0Z'} fill={'url(#' + id + ')'} />
      <path
        d={d}
        stroke="currentColor"
        fill="none"
        strokeWidth={large ? 2.5 : 1.75}
        strokeLinejoin="round"
        vectorEffect="non-scaling-stroke"
      />
    </svg>
  )
}
export function Overview() {
  const { t, lang, french } = useText()
  const [index, select] = useState(0)
  return (
    <div className="preview">
      <div className="desktop">
        <aside aria-hidden="true">
          <div className="app-logo">
            <Brand />
          </div>
          <div className="app-search">
            <Search />
            {t.search}
            <span className="ml-auto">⌘ K</span>
          </div>
          {icons.map((Icon, i) => (
            <div key={i}>
              {(i === 0 || i === 5) && (
                <div className="group-name">{i ? t.management : t.workspace}</div>
              )}
              <div className={'destination ' + (!i ? 'active' : '')}>
                <Icon />
                {t.side[i]}
              </div>
            </div>
          ))}
        </aside>
        <div className="work">
          <div className="app-top">
            <PanelLeft />
            <strong>{t.side[0]}</strong>
            <span className="ml-auto flex items-center gap-2">
              <i className="dot" />
              {t.demo}
            </span>
            <Sun />
            <Bell />
            <b>AM</b>
          </div>
          <div className="board">
            <div className="board-line">
              <strong>
                {t.rooms}
                <ChevronDown />
              </strong>
              <span>{t.fresh}</span>
            </div>
            <div className="tiles">
              {metrics.map(({ icon: Icon, color, value, unit }, i) => (
                <button
                  key={unit}
                  aria-pressed={i === index}
                  onClick={() => select(i)}
                  className="tile"
                >
                  <span>
                    <Icon style={{ color }} />
                    {t.metrics[i]}
                  </span>
                  <b>
                    {value.toLocaleString(lang)}
                    <small>{unit}</small>
                  </b>
                  <Spark index={i} />
                </button>
              ))}
            </div>
            <div className="lower">
              <div aria-live="polite">
                <strong>
                  {french ? t.trend + ' · ' + t.metrics[index] : t.metrics[index] + ' ' + t.trend}
                </strong>
                <div className="plot">
                  <Spark key={index} index={index} large />
                </div>
                <div className="times">
                  {['08', '10', '12', '14'].map((h) => (
                    <span key={h}>{h}:00</span>
                  ))}
                </div>
              </div>
              <div>
                <strong>{t.status}</strong>
                {['Lab 204', 'Studio', 'Auditorium', 'Library'].map((room, i) => (
                  <div className="room" key={room}>
                    {room}
                    <span style={{ color: i === 2 ? 'var(--color-warning)' : '#61deba' }}>
                      {i === 2 ? t.warning : t.healthy}
                    </span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}
