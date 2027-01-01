import {
  api,
  contract,
  metrics,
  metricNames,
  parameters,
  required,
  type Metric,
  type Operation,
  type Query,
} from '../contracts/api.ts'
import { problem, type Problem } from '../contracts/status.ts'

export const iso = (seconds: number) => new Date(seconds * 1000).toISOString().replace('.000Z', 'Z')
export const now = Date.parse('2027-01-01T12:20:00Z') / 1000
const cutoff = now - api.delay
const first = cutoff - 86400
export const roomId = 'd35eb9e1-9854-4a80-a431-df4dc8c38df5'
const room = (
  id: string,
  name: string,
  available: Metric[],
  resolution = api.resolution as number,
) => ({
  id,
  name,
  metrics: available,
  minimum_resolution_seconds: resolution,
  publication_delay_seconds: api.delay,
})
export const rooms = [
  room(roomId, 'Seminar A', ['temperature']),
  room('db0c8e12-7fe4-4502-b127-a3e54ed23940', 'Studio B', metricNames),
  room('f1f27861-37ea-4ede-b356-c918ee1286b1', 'Lab C', metricNames, 0),
]
export function defaults(id: Operation): Query {
  const example = {
    id: id === 'latest' ? roomId : rooms[1].id,
    metric: 'temperature',
    from: iso(cutoff - 3900),
    to: iso(id === 'aggregate' ? cutoff - 300 : cutoff),
    interval: '900',
    limit: '',
    cursor: '',
  }
  return Object.fromEntries(contract(id).params.map((k) => [k, example[k]]))
}
export function publication(time: number, resolution: number, delay: number) {
  const start = resolution ? Math.floor(time / resolution) * resolution : time
  const close = start + resolution,
    release = close + delay
  return { start, close, release, published: release <= now }
}
const round = (n: number) => Math.round(n * 10) / 10
// One deterministic sample every ten seconds. Simulate a gap and a partial period.
export function sample(metric: Metric, time: number) {
  const t = time - (cutoff - api.resolution)
  if (time < first || time >= cutoff || (t >= -2400 && t < -2100) || (t >= -1200 && t < -1140))
    return null
  const wave = Math.sin((t - 145) / 520) + 0.4 * Math.sin((t - 145) / 175)
  switch (metric) {
    case 'temperature':
      return round(22.4 + wave)
    case 'humidity':
      return round(46 - wave * 3)
    case 'co2':
      return Math.round(680 + wave * 110 + 65 * Math.sin(t / 270))
    case 'noise':
      return round(43 + Math.cos(t / 60) * 5 + 3 * Math.sin(t / 13))
  }
}
export type Reading = {
  metric: Metric
  value: number
  unit: string
  quality: 'valid' | 'partial'
  observed_at?: string
  aggregation?: 'mean' | 'max'
  period_start?: string
  period_end?: string
  sample_count?: number
  min?: number
  max?: number
  coverage?: number
}
export function bucket(
  metric: Metric,
  start: number,
  step: number,
  stats: boolean,
): Reading | null {
  const unit = metrics[metric].unit
  if (!step) {
    const value = sample(metric, start)
    return value === null
      ? null
      : { metric, value, unit, observed_at: iso(start), quality: 'valid' }
  }
  let min = Infinity,
    max = -Infinity,
    sum = 0,
    count = 0
  for (let t = start; t < start + step; t += 10) {
    const v = sample(metric, t)
    if (v === null) continue
    min = Math.min(min, v)
    max = Math.max(max, v)
    sum += v
    count++
  }
  if (!count) return null
  const coverage = (count * 10) / step
  return {
    metric,
    value: metric === 'noise' ? max : round(sum / count),
    unit,
    aggregation: metric === 'noise' ? 'max' : 'mean',
    period_start: iso(start),
    period_end: iso(start + step),
    sample_count: count,
    quality: coverage === 1 ? 'valid' : 'partial',
    ...(stats ? { min, max, coverage } : {}),
  }
}
export const scenarios = [
  'normal',
  'MISSING_KEY',
  'INVALID_KEY',
  'INSUFFICIENT_SCOPE',
  'ROOM_NOT_FOUND',
  'RESTRICTED_METRIC',
  'RATE_LIMITED',
  'INTERNAL_ERROR',
  'UNAVAILABLE',
] as const satisfies readonly ('normal' | Problem)[]
export type Scenario = (typeof scenarios)[number]
export function options(id: Operation) {
  const { params } = contract(id)
  return scenarios.filter((s) =>
    s === 'ROOM_NOT_FOUND'
      ? params.includes('id')
      : s === 'RESTRICTED_METRIC'
        ? params.includes('metric')
        : true,
  )
}
const utc = (value = '') => {
  const n = Date.parse(value) / 1000
  return Number.isInteger(n) && iso(n) === value ? n : NaN
}
// Only a local fixture fingerprint, never a credential or a server cursor.
function token(id: Operation, q: Query, offset: number) {
  const key = JSON.stringify([id, q.id, q.metric, q.from, q.to, q.limit, offset])
  let v = 0
  for (const c of key) v = (31 * v + c.charCodeAt(0)) >>> 0
  return 'demo_' + v.toString(36)
}
function page<T>(rows: T[], id: Operation, q: Query) {
  const { minimum, maximum, default: size } = parameters.limit.schema
  const limit = q.limit ? Number(q.limit) : size
  if (
    (q.limit && !/^\d+$/.test(q.limit)) ||
    !Number.isInteger(limit) ||
    limit < minimum ||
    limit > maximum
  )
    return problem('INVALID_LIMIT')
  let offset = 0
  if (q.cursor) {
    offset = limit
    while (offset < rows.length && token(id, q, offset) !== q.cursor) offset += limit
    if (offset >= rows.length) return problem('INVALID_CURSOR')
  }
  return {
    status: 200 as const,
    body: {
      data: rows.slice(offset, offset + limit),
      meta: { next_cursor: offset + limit < rows.length ? token(id, q, offset + limit) : null },
    },
  }
}
export function simulate(id: Operation, q: Query = defaults(id), scenario: Scenario = 'normal') {
  if (Object.keys(q).some((key) => !contract(id).params.some((p) => p === key)))
    return problem('INVALID_PARAMETER')
  if (scenario !== 'normal' && options(id).includes(scenario)) return problem(scenario)
  for (const key of contract(id).params) {
    if (required(key) && !q[key])
      return problem(
        key === 'id'
          ? 'INVALID_ROOM'
          : key === 'interval'
            ? 'INVALID_INTERVAL'
            : key === 'metric'
              ? 'INVALID_METRIC'
              : 'INVALID_RANGE',
      )
  }
  if (id === 'rooms') return page(rooms, id, q)
  if (id === 'metrics')
    return {
      status: 200 as const,
      body: { data: metricNames.map((metric) => ({ metric, unit: metrics[metric].unit })) },
    }
  if (!/^[a-f\d]{8}-(?:[a-f\d]{4}-){3}[a-f\d]{12}$/i.test(q.id!)) return problem('INVALID_ROOM')
  const room = rooms.find((r) => r.id === q.id!.toLowerCase())
  if (!room) return problem('ROOM_NOT_FOUND')
  if (id === 'room') return { status: 200 as const, body: { data: room } }
  const minimum = room.minimum_resolution_seconds
  const end = now - room.publication_delay_seconds
  if (id === 'latest') {
    const measurements = room.metrics.map((m) => bucket(m, end - (minimum || 10), minimum, false))
    return {
      status: 200 as const,
      body: {
        data: { room_id: room.id, resolution_seconds: minimum, measurements },
        meta: { publication_delay_seconds: room.publication_delay_seconds, generated_at: iso(now) },
      },
    }
  }
  const metric = q.metric as Metric
  if (!parameters.metric.schema.enum.includes(metric)) return problem('INVALID_METRIC')
  if (!room.metrics.includes(metric)) return problem('RESTRICTED_METRIC')
  const stats = id === 'aggregate'
  const step = stats ? Number(q.interval) : minimum
  if (stats && (!/^\d+$/.test(q.interval!) || !parameters.interval.schema.enum.includes(step)))
    return problem('INVALID_INTERVAL')
  if (step < minimum) return problem('INVALID_RESOLUTION')
  const from = utc(q.from),
    to = utc(q.to),
    span = to - from
  const { aggregateDays, buckets, historyHours } = api.limits
  if (
    !(span > 0) ||
    span > (stats ? aggregateDays * 86400 : historyHours * 3600) ||
    (stats && Math.ceil(span / step) > buckets)
  )
    return problem('INVALID_RANGE')
  const rows: Reading[] = []
  const stride = step || 10
  for (
    let t = Math.ceil(Math.max(first, from) / stride) * stride;
    t + (step || 1) <= Math.min(end, to);
    t += stride
  ) {
    const r = bucket(metric, t, step, stats)
    if (r) rows.push(r)
  }
  return stats ? { status: 200 as const, body: { data: rows } } : page(rows, id, q)
}
export type Result = ReturnType<typeof simulate>
export function series(result: Result): Reading[] {
  const body = result.body
  if (!('data' in body) || !Array.isArray(body.data)) return []
  return body.data.filter((row): row is Reading => 'value' in row)
}
