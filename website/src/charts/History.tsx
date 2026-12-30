import { useRef, useState } from 'react'
import {
  Area,
  CartesianGrid,
  ComposedChart,
  Line,
  ReferenceLine,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts'
import { useInView, useReducedMotion } from 'motion/react'
import { history } from '../data/demo'
import { product } from '../i18n/product'
import { useText } from '../i18n/locale'

export default function History() {
  const { lang, t } = useText()
  const s = product[lang]
  const [range, set] = useState(0)
  const data = history(range ? 24 : 6)
  const chart = useRef<HTMLDivElement>(null)
  const entered = useInView(chart, { once: true, amount: 0.16 })
  const animate = useReducedMotion() === false
  return (
    <div className="demo-box history">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <h3>
          {s.label} <small className="text-sm font-normal tracking-normal text-muted">ppm</small>
        </h3>
        <div className="segments">
          {s.hours.map((label, i) => (
            <button key={i} aria-pressed={i === range} onClick={() => set(i)}>
              {label}
            </button>
          ))}
        </div>
      </div>
      <div className="legend">
        <span>Lab 204</span>
        <span>Studio</span>
        <span>
          {s.limit} · {(1000).toLocaleString(lang)} ppm
        </span>
      </div>
      <div
        ref={chart}
        className={entered ? 'h-72 chart-drawn' : 'h-72'}
        role="img"
        aria-label={s.body}
      >
        <ResponsiveContainer width="100%" height="100%" minWidth={0}>
          <ComposedChart
            data={data}
            margin={{ top: 16, bottom: 0, right: 16, left: 0 }}
            accessibilityLayer={false}
          >
            <defs>
              <linearGradient id="wash" x2="0" y2="100%">
                <stop stopColor="#508bff" stopOpacity=".4" />
                <stop offset="1" stopColor="#508bff" stopOpacity="0" />
              </linearGradient>
            </defs>
            <CartesianGrid vertical={false} stroke="var(--color-line)" />
            <XAxis
              dataKey="time"
              tickMargin={10}
              height={38}
              tickLine={false}
              axisLine={false}
              minTickGap={30}
            />
            <YAxis
              width={42}
              tickLine={false}
              axisLine={false}
              domain={[400, 1200]}
              ticks={[400, 600, 800, 1000, 1200]}
            />
            <Tooltip
              contentStyle={{
                background: 'var(--color-sidebar)',
                border: '1px solid var(--color-line)',
                borderRadius: 12,
              }}
            />
            <ReferenceLine y={1000} stroke="var(--color-warning)" strokeDasharray="4 6" />
            <Area
              name="Lab 204"
              dataKey="lab"
              type="monotone"
              stroke="#699fff"
              strokeWidth={3}
              fill="url(#wash)"
              unit=" ppm"
              isAnimationActive={animate}
              animationDuration={600}
            />
            <Line
              name="Studio"
              dataKey="studio"
              type="monotone"
              stroke="#55d5c7"
              strokeWidth={2.5}
              strokeDasharray="7 4"
              dot={false}
              unit=" ppm"
              isAnimationActive={animate}
              animationDuration={600}
            />
          </ComposedChart>
        </ResponsiveContainer>
      </div>
      <div className="flex justify-between gap-2 text-sm">
        <details className="grow">
          <summary>{s.table}</summary>
          <table>
            <thead>
              <tr>
                <th>{s.time}</th>
                <th>Lab 204</th>
                <th>Studio</th>
              </tr>
            </thead>
            <tbody>
              {data.map(({ time, lab, studio }, i) => (
                <tr key={i}>
                  <td>{time}</td>
                  <td>{lab}</td>
                  <td>{studio}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </details>
        <span className="mt-3 text-muted">{t.demo}</span>
      </div>
    </div>
  )
}
