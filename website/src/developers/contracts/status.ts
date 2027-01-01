import { contract, type Param, type Operation, type Copy } from './api.ts'
export const statuses = {
  200: [
    'OK',
    'Read data and check quality and pagination before continuing.',
    'Vérifiez la qualité et la pagination avant de poursuivre.',
  ],
  304: [
    'Not Modified',
    'A matching ETag is still valid. Reuse the authorised cached representation. There is no body.',
    'L’ETag correspond encore. Réutilisez la copie autorisée. La réponse est sans corps.',
  ],
  400: [
    'Bad Request',
    'Correct the UUID, UTC range, interval or page size before retrying. Restart without a rejected cursor.',
    'Corrigez l’UUID, les dates UTC, l’intervalle ou la taille de page. Recommencez sans le curseur rejeté.',
  ],
  401: [
    'Unauthorized',
    'The key is absent, invalid, expired or revoked. Check the header or replace the key before retrying.',
    'La clé manque, est invalide, expirée ou révoquée. Vérifiez l’en-tête ou remplacez la clé avant de réessayer.',
  ],
  403: [
    'Forbidden',
    'Check the required scope and permitted metrics. Retry only after access changes.',
    'Vérifiez la portée et les mesures autorisées. Attendez un changement des droits avant de réessayer.',
  ],
  404: [
    'Not Found',
    'Refresh the room list. Unknown, archived and private rooms are indistinguishable. Stop requesting a missing ID.',
    'Actualisez la liste. Une salle inconnue, archivée ou privée donne la même réponse. Abandonnez cet identifiant.',
  ],
  429: [
    'Too Many Requests',
    'The key exhausted its budget. Wait at least Retry-After seconds and slow down.',
    'Le quota de la clé est épuisé. Attendez au moins le délai Retry-After en secondes et réduisez la cadence.',
  ],
  500: [
    'Internal Server Error',
    'An unexpected service error occurred. Retry a limited number of times with increasing delays.',
    'Erreur imprévue du service. Limitez les essais et espacez-les progressivement.',
  ],
  503: [
    'Service Unavailable',
    'Temporary outage. Honour Retry-After if supplied, then back off and stop after repeated failures.',
    'Interruption temporaire. Respectez Retry-After si fourni, espacez les tentatives et arrêtez après plusieurs échecs.',
  ],
} satisfies Record<number, [string, ...Copy]>
export type Status = keyof typeof statuses
export const codes = Object.keys(statuses).map(Number) as Status[]
export const problems = {
  INVALID_PARAMETER: [
    400,
    'Unknown query parameter',
    'Remove parameters not listed for this operation.',
  ],
  INVALID_RESOLUTION: [
    400,
    'Invalid aggregation interval',
    "The requested interval is finer than the room's permitted publication resolution.",
  ],
  INVALID_INTERVAL: [400, 'Invalid interval', 'Choose a supported interval in seconds.'],
  INVALID_RANGE: [
    400,
    'Invalid time range',
    'Use ordered UTC timestamps within the range and bucket limits.',
  ],
  INVALID_ROOM: [400, 'Invalid room identifier', 'Use a public UUID.'],
  INVALID_METRIC: [400, 'Invalid metric', 'Select a metric from the catalogue.'],
  INVALID_LIMIT: [400, 'Invalid page size', 'Use a positive integer within the page limit.'],
  INVALID_CURSOR: [
    400,
    'Invalid or expired cursor',
    'Restart with the original query and no cursor.',
  ],
  MISSING_KEY: [401, 'Missing credentials', 'Supply a bearer key.'],
  INVALID_KEY: [401, 'Invalid credentials', 'Replace the rejected key.'],
  INSUFFICIENT_SCOPE: [403, 'Insufficient permissions', 'This key lacks the required scope.'],
  RESTRICTED_METRIC: [403, 'Restricted metric', 'Select a published metric.'],
  ROOM_NOT_FOUND: [404, 'Room unavailable', 'Choose a room from the public list.'],
  RATE_LIMITED: [429, 'Rate limit reached', 'Wait before retrying.'],
  INTERNAL_ERROR: [500, 'Service error', 'The request could not be completed.'],
  UNAVAILABLE: [503, 'Service unavailable', 'Try again later.'],
} as const
export type Problem = keyof typeof problems
export const problemNames = Object.keys(problems) as Problem[]
export function problem(code: Problem) {
  const [status, title, detail] = problems[code]
  return {
    status,
    body: { type: 'about:blank', title, status, detail, code },
    headers:
      status === 429
        ? { 'Retry-After': '1' }
        : status === 401
          ? { 'WWW-Authenticate': 'Bearer' }
          : {},
  }
}

const appliesTo: Partial<Record<Problem, Param>> = {
  INVALID_RESOLUTION: 'interval',
  INVALID_INTERVAL: 'interval',
  INVALID_RANGE: 'from',
  INVALID_ROOM: 'id',
  INVALID_METRIC: 'metric',
  INVALID_LIMIT: 'limit',
  INVALID_CURSOR: 'cursor',
  RESTRICTED_METRIC: 'metric',
  ROOM_NOT_FOUND: 'id',
}
export function examplesFor(id: Operation, status: Status) {
  const { params } = contract(id)
  return problemNames.filter(
    (k) => problems[k][0] === status && (!appliesTo[k] || params.includes(appliesTo[k])),
  )
}
export const statusesFor = (id: Operation) =>
  codes.filter((n) => n < 400 || examplesFor(id, n).length)
