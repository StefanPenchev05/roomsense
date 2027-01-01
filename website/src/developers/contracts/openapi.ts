import { api, ids, contract, pathFor, parameters, required, type Operation } from './api.ts'
import { codes, problem, problemNames, problems, statuses } from './status.ts'
import { schemas, errorSchema } from './schemas.ts'
import { simulate } from '../simulation/model.ts'
function operation(id: Operation) {
  const { params, scope, title, intro } = contract(id)
  const responses = Object.fromEntries(
    codes.map((status) => {
      const description = statuses[status][0]
      if (status === 304) return [status, { description }]
      const ok = status === 200
      const content = ok
        ? { 'application/json': { schema: schemas[id], example: simulate(id).body } }
        : {
            'application/problem+json': {
              schema: errorSchema,
              examples: Object.fromEntries(
                problemNames
                  .filter((k) => problems[k][0] === status)
                  .map((k) => [k, { value: problem(k).body }]),
              ),
            },
          }
      const header = ok
        ? 'ETag'
        : status === 429
          ? 'Retry-After'
          : status === 401
            ? 'WWW-Authenticate'
            : undefined
      return [
        status,
        {
          description,
          content,
          ...(header ? { headers: { [header]: { schema: { type: 'string' } } } } : {}),
        },
      ]
    }),
  )
  return {
    operationId: id,
    summary: title[0],
    description: intro[0] + ' Required scope: ' + scope + '.',
    'x-required-scope': scope,
    'x-status': api.status,
    parameters: [
      ...params.map((name) => ({
        name,
        in: name === 'id' ? 'path' : 'query',
        required: required(name),
        description: parameters[name].description[0],
        schema: parameters[name].schema,
      })),
      { name: 'If-None-Match', in: 'header', schema: { type: 'string' } },
    ],
    responses,
  }
}
export function specification() {
  return {
    openapi: '3.1.0',
    info: {
      title: 'RoomSense Public Environmental Data API (draft)',
      version: '1.0.0-draft',
      description:
        'Proposed only. Synthetic examples and a reserved host. No operational API or key issuance.',
    },
    servers: [{ url: api.host }],
    components: {
      securitySchemes: {
        DeveloperKey: { type: 'http', scheme: 'bearer', bearerFormat: 'API key' },
      },
    },
    security: [{ DeveloperKey: [] }],
    'x-proposed-limits': api.limits,
    paths: Object.fromEntries(
      ids.map((id) => [pathFor(id), { [api.method.toLowerCase()]: operation(id) }]),
    ),
  }
}
