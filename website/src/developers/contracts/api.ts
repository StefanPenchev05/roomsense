export type Copy = readonly [string, string]
export const api = {
  status: 'proposed' as 'proposed' | 'development' | 'preview' | 'stable' | 'deprecated',
  host: 'https://api.roomsense.example',
  prefix: '/api/v1/public',
  method: 'GET',
  limits: {
    perMinute: 60,
    burst: 10,
    page: 100,
    maxPage: 1000,
    historyHours: 24,
    aggregateDays: 30,
    buckets: 10000,
    timeout: 5,
  },
  resolution: 300,
  delay: 900,
} as const
export const metrics = {
  temperature: {
    name: ['Air temperature', 'Température de l’air'],
    unit: 'degC',
    source: 'temperature_c · °C',
    detail: [
      'Air temperature in degrees Celsius. Use the arithmetic mean of valid samples within each period.',
      'Température ambiante en degrés Celsius. Calculez la moyenne arithmétique des valeurs valides de chaque période.',
    ],
  },
  humidity: {
    name: ['Relative humidity', 'Humidité relative'],
    unit: '%RH',
    source: 'humidity_pct · %',
    detail: [
      'Water vapour relative to saturation at the measured temperature, from 0 to 100 percent. Average valid percentages and keep the temperature context.',
      'Teneur en vapeur d’eau par rapport à la saturation à la température mesurée, de 0 à 100 %. Faites la moyenne des pourcentages valides en gardant la température en contexte.',
    ],
  },
  co2: {
    name: ['Carbon dioxide', 'Dioxyde de carbone'],
    unit: 'ppm',
    source: 'co2_ppm · ppm',
    detail: [
      'CO₂ concentration in parts per million. Report the sample mean alongside the maximum to retain short peaks.',
      'Concentration en CO₂ en parties par million. Indiquez la moyenne des échantillons et le maximum pour conserver les pics brefs.',
    ],
  },
  noise: {
    name: ['A-weighted sound level', 'Niveau sonore pondéré A'],
    unit: 'dBA',
    source: 'sound_dba · dBA',
    detail: [
      'A-weighted decibels are logarithmic. The demo reports the maximum level. An arithmetic average of decibels cannot give an equivalent continuous level. Energy averaging would require verified sensor and sampling support.',
      'Les décibels pondérés A suivent une échelle logarithmique. La simulation indique le maximum. La moyenne arithmétique des décibels ne donne pas un niveau continu équivalent. Une moyenne énergétique demande un capteur et un échantillonnage adaptés et vérifiés.',
    ],
  },
} as const
export type Metric = keyof typeof metrics
export const metricNames = Object.keys(metrics) as Metric[]
export const intervals = [60, 300, 900, 1800, 3600, 86400]
export const parameters = {
  id: {
    schema: { type: 'string', format: 'uuid' },
    description: [
      'Public room UUID from the room list. Never use a database key.',
      'UUID public de la liste des salles. N’utilisez jamais de clé interne.',
    ],
  },
  metric: {
    schema: { type: 'string', enum: metricNames },
    description: ['One published metric for this room.', 'Une mesure publiée pour cette salle.'],
  },
  from: {
    schema: { type: 'string', format: 'date-time' },
    description: [
      'Inclusive start in UTC, to the second (Z).',
      'Début inclus en UTC, à la seconde (Z).',
    ],
  },
  to: {
    schema: { type: 'string', format: 'date-time' },
    description: [
      'Exclusive end in UTC (Z), later than from.',
      'Fin exclue en UTC (Z), après from.',
    ],
  },
  interval: {
    schema: { type: 'integer', enum: intervals },
    description: [
      'Seconds per UTC bucket. Respect the room minimum.',
      'Secondes par tranche UTC. Respectez le minimum de la salle.',
    ],
  },
  limit: {
    schema: { type: 'integer', minimum: 1, maximum: api.limits.maxPage, default: api.limits.page },
    description: [
      'Records per page, as a positive integer.',
      'Nombre entier positif de résultats par page.',
    ],
  },
  cursor: {
    schema: { type: 'string' },
    description: [
      'Opaque next_cursor from the same query. Omit on the first page.',
      'Valeur opaque next_cursor de la même requête. À omettre sur la première page.',
    ],
  },
} as const
export type Param = keyof typeof parameters
export const required = (key: Param) => key !== 'limit' && key !== 'cursor'
export type Query = Partial<Record<Param, string>>
const room = '/rooms/{id}',
  readings = room + '/measurements'
interface Contract {
  slug: string
  resource: string
  scope: string
  params: readonly Param[]
  title: Copy
  intro: Copy
}
export const operations = {
  rooms: {
    slug: 'rooms',
    resource: '/rooms',
    scope: 'rooms:read',
    params: ['limit', 'cursor'],
    title: ['List rooms', 'Lister les salles'],
    intro: [
      'Discover visible rooms and check which measurements each room publishes. Results follow ascending public ID order.',
      'Retrouvez les salles visibles et les mesures publiées pour chacune, par identifiant public croissant.',
    ],
  },
  room: {
    slug: 'room',
    resource: room,
    scope: 'rooms:read',
    params: ['id'],
    title: ['Get a room', 'Consulter une salle'],
    intro: [
      'Read one approved display name, its public ID, allowed metrics, minimum resolution and delay. Refresh this information before a new analysis.',
      'Consultez le nom approuvé, l’identifiant public, les mesures autorisées, la résolution minimale et le délai. Actualisez ces données avant chaque analyse.',
    ],
  },
  latest: {
    slug: 'measurements',
    resource: readings + '/latest',
    scope: 'measurements:read',
    params: ['id'],
    title: ['Latest measurements', 'Dernières mesures'],
    intro: [
      'Read the most recent publishable value for each allowed metric. A newer internal reading can still be inside an open bucket or waiting for the publication delay.',
      'Obtenez la dernière valeur publiable de chaque mesure autorisée. Une lecture interne plus récente peut encore appartenir à une tranche ouverte ou attendre la fin du délai.',
    ],
  },
  history: {
    slug: 'history',
    resource: readings,
    scope: 'measurements:read',
    params: ['id', 'metric', 'from', 'to', 'limit', 'cursor'],
    title: ['Measurement history', 'Historique des mesures'],
    intro: [
      'Read one metric in ascending UTC order. Include samples at the start, exclude the end and return only complete periods within the requested range.',
      'Lisez une mesure par ordre UTC croissant. Le début est inclus, la fin exclue. Seules les périodes complètes dans la plage demandée sont retenues.',
    ],
  },
  aggregate: {
    slug: 'aggregation',
    resource: readings + '/aggregate',
    scope: 'measurements:aggregate',
    params: ['id', 'metric', 'from', 'to', 'interval'],
    title: ['Aggregate measurements', 'Agréger les mesures'],
    intro: [
      'Group valid samples into aligned UTC periods. Use wider intervals to compare longer periods with fewer points.',
      'Regroupez les échantillons valides par tranches UTC alignées. Un intervalle plus long réduit le nombre de points à comparer.',
    ],
  },
  metrics: {
    slug: 'metrics',
    resource: '/metrics',
    scope: 'metrics:read',
    params: [],
    title: ['List metrics', 'Lister les mesures'],
    intro: [
      'Look up the proposed identifiers and units for the four environmental signals. A room can publish a subset of this catalogue.',
      'Consultez les identifiants et unités proposés pour les quatre signaux. Une salle peut publier une partie de ce catalogue.',
    ],
  },
} as const satisfies Record<string, Contract>
export type Operation = keyof typeof operations
export const ids = Object.keys(operations) as Operation[]
export const contract = (id: Operation): Contract => operations[id]
export const pathFor = (id: Operation) => api.prefix + operations[id].resource
export const reference = (id: Operation) => 'api-reference/' + operations[id].slug
export function urlFor(id: Operation, query: Query) {
  const params = new URLSearchParams()
  for (const k of contract(id).params) if (k !== 'id' && query[k]) params.set(k, query[k])
  const key = query.id?.match(/^[a-f0-9-]+$/i) ? query.id : '{id}'
  return api.host + pathFor(id).replace('{id}', key) + (params.size ? '?' + params : '')
}
