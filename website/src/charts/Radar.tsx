import {
  PolarAngleAxis,
  PolarGrid,
  PolarRadiusAxis,
  Radar,
  RadarChart,
  ResponsiveContainer,
} from 'recharts'
import { rank, defaults } from '../data/demo'
import { useText } from '../i18n/locale'
const rooms = rank(defaults).ranked
export function Comparison() {
  const { t } = useText()
  const points = t.metrics.map((label, i) => ({ label, values: rooms.map((room) => room.fit[i]) }))
  return (
    <div className="compare">
      <div aria-hidden="true" className="h-64">
        <ResponsiveContainer width="100%" height="100%" minWidth={0}>
          <RadarChart data={points} outerRadius="59%" accessibilityLayer={false}>
            <PolarGrid stroke="#495670" />
            <PolarAngleAxis dataKey="label" />
            <PolarRadiusAxis domain={[0, 100]} axisLine={false} tick={false} />
            {rooms.map((room, i) => (
              <Radar
                key={room.name}
                dataKey={'values[' + i + ']'}
                stroke={['#699fff', '#55d5c7', '#c8a4ff'][i]}
                strokeWidth={2}
                fill="transparent"
                strokeDasharray={['', '6 3', '2 3'][i]}
                isAnimationActive={false}
              />
            ))}
          </RadarChart>
        </ResponsiveContainer>
      </div>
      <table>
        <thead>
          <tr>
            <th>/100</th>
            {rooms.map((room) => (
              <th key={room.name}>{room.name}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {points.map((point) => (
            <tr key={point.label}>
              <td>{point.label}</td>
              {point.values.map((n, i) => (
                <td key={i}>{n}</td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}
