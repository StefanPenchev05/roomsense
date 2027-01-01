import { metrics, metricNames, type Operation } from './api.ts'
import { problemNames } from './status.ts'

export interface Schema {
  type?: string | string[]
  properties?: Record<string, Schema>
  items?: Schema
  required?: string[]
  enum?: readonly (string | number)[]
  format?: string
  oneOf?: Schema[]
  minimum?: number
  maximum?: number
}
const object = (properties: Record<string, Schema>): Schema => ({
  type: 'object',
  properties,
  required: Object.keys(properties),
})
const array = (items: Schema): Schema => ({ type: 'array', items })
const str = { type: 'string' },
  uuid = { ...str, format: 'uuid' },
  utc = { ...str, format: 'date-time' }
const number = { type: 'number' },
  int = { type: 'integer', minimum: 0 }
const metric = { ...str, enum: metricNames }
const unit = { ...str, enum: metricNames.map((k) => metrics[k].unit) }
const room = object({
  id: uuid,
  name: str,
  metrics: array(metric),
  minimum_resolution_seconds: int,
  publication_delay_seconds: int,
})
const meta = object({ next_cursor: { type: ['string', 'null'] } })
const base = { metric, unit, value: number, quality: { ...str, enum: ['valid', 'partial'] } }
const period = {
  ...base,
  aggregation: { ...str, enum: ['mean', 'max'] },
  period_start: utc,
  period_end: utc,
  sample_count: int,
}
const reading = { oneOf: [object({ ...base, observed_at: utc }), object(period)] }
const aggregate = object({
  ...period,
  min: number,
  max: number,
  coverage: { ...number, minimum: 0, maximum: 1 },
})
export const schemas: Record<Operation, Schema> = {
  rooms: object({ data: array(room), meta }),
  room: object({ data: room }),
  metrics: object({ data: array(object({ metric, unit })) }),
  latest: object({
    data: object({ room_id: uuid, resolution_seconds: int, measurements: array(reading) }),
    meta: object({ publication_delay_seconds: int, generated_at: utc }),
  }),
  history: object({ data: array(reading), meta }),
  aggregate: object({ data: array(aggregate) }),
}
export const errorSchema = object({
  type: str,
  title: str,
  status: int,
  detail: str,
  code: { ...str, enum: problemNames },
})
