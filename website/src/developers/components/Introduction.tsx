import { useState } from 'react'
import { Link } from 'react-router'
import {
  ArrowRight,
  ArrowUpRight,
  AudioLines,
  Droplet,
  Thermometer,
  Wind,
  Rocket,
  KeyRound,
  Layers,
  ChartSpline,
  SquareTerminal,
  CodeXml,
  BookOpen,
  Download,
} from 'lucide-react'
import { asset } from '../../components/Brand'
import { useText } from '../../i18n/locale'
import { metricNames, reference } from '../contracts/api'
import { rooms, simulate } from '../simulation/model'
import { route, statusLabel } from '../content/pages'
import { EndpointPath, Code, json } from './Code'

export const firstQuery = { id: rooms[1].id }
const sample = simulate('latest', firstQuery)
const readings =
  sample.status === 200 && 'measurements' in sample.body.data ? sample.body.data.measurements : []

function Signal() {
  return (
    <svg
      className="d-signal"
      viewBox="0 0 1600 600"
      preserveAspectRatio="none"
      fill="none"
      aria-hidden="true"
    >
      <defs>
        <linearGradient id="ribbon">
          <stop stopColor="#285ce9" stopOpacity="0" />
          <stop offset=".34" stopColor="#2e63ff" />
          <stop offset="1" stopColor="#699dff" />
        </linearGradient>
      </defs>
      {Array.from({ length: 36 }, (_, k) => (
        <path
          key={k}
          d={`M0 ${445 + k * 6} C430 ${418 + k * 7} 585 ${538 - k * 3} 775 ${245 + k * 9} S1130 ${151 + k * 8} 1320 ${215 + k * 7} S1520 ${98 + k * 6} 1650 ${50 + k * 4}`}
          stroke="url(#ribbon)"
          strokeWidth={k % 9 === 0 ? 1 : 1.75}
          strokeLinecap="round"
          strokeDasharray={k % 9 === 0 ? 'none' : '0.2 7'}
          opacity={k % 9 === 0 ? 0.45 : 0.6}
        />
      ))}
    </svg>
  )
}
function Console() {
  const { french: f } = useText()
  const [row, select] = useState(0)
  return (
    <div className="d-console">
      <div className="d-address">
        <span className="d-method">GET</span>
        <EndpointPath id="latest" />
      </div>
      <div role="group" aria-label={f ? 'Mesure' : 'Measurement'} className="d-tabs">
        {metricNames.map((metric, k) => {
          const Icon = [Thermometer, Droplet, Wind, AudioLines][k]
          return (
            <button type="button" key={metric} aria-pressed={row === k} onClick={() => select(k)}>
              <Icon size={15} style={{ color: 'var(--color-' + metric + ')' }} />
              {
                (f
                  ? ['Température', 'Humidité', 'CO₂', 'Bruit']
                  : ['Temperature', 'Humidity', 'CO₂', 'Noise'])[k]
              }
            </button>
          )
        })}
      </div>
      <Code label={'data.measurements[' + row + ']'} text={json(readings[row])} wrap>
        <span className="d-ok">{sample.status} OK</span>
      </Code>
      <div className="d-console-footer">
        <span>
          {rooms[1].name} · {f ? 'Simulation locale' : 'Local simulation'}
        </span>
        <Link to={route('playground') + '?op=latest&room=' + rooms[1].id}>
          {f ? 'Simuler' : 'Playground'} <ArrowUpRight size={14} />
        </Link>
      </div>
    </div>
  )
}
function Directory() {
  const { french: f } = useText()
  const links = [
    [
      Rocket,
      'quickstart',
      'Quickstart',
      'Démarrage rapide',
      'Make your first request.',
      'Préparez votre première requête.',
    ],
    [
      KeyRound,
      'authentication',
      'Authentication',
      'Authentification',
      'Use a bearer key and scopes.',
      'Utilisez une clé et ses autorisations.',
    ],
    [
      Layers,
      'api-reference',
      'API reference',
      'Référence API',
      'Explore all six proposed endpoints.',
      'Parcourez les six opérations proposées.',
    ],
    [
      ChartSpline,
      reference('history'),
      'Measurements',
      'Mesures',
      'Read a time series for one room.',
      'Consultez l’historique d’une salle.',
    ],
    [
      SquareTerminal,
      'playground',
      'Playground',
      'Simulateur',
      'Test parameters and errors locally.',
      'Testez les paramètres et les erreurs.',
    ],
    [
      CodeXml,
      'examples',
      'Integration examples',
      'Exemples d’intégration',
      'Build a dashboard or export data.',
      'Créez un tableau de bord ou exportez les données.',
    ],
  ] as const
  return (
    <section className="d-explore">
      <div>
        <h2>{f ? 'Explorer la documentation' : 'Explore the docs'}</h2>
        <a href={asset('developers/openapi.json')} download>
          <Download size={15} /> OpenAPI 3.1
        </a>
      </div>
      <nav aria-label={f ? 'Guides et outils' : 'Guides and tools'}>
        {links.map(([Icon, slug, en, fr, caption, description]) => (
          <Link key={slug} to={route(slug)}>
            <Icon size={21} />
            <div>
              <h3>{f ? fr : en}</h3>
              <p>{f ? description : caption}</p>
            </div>
            <ArrowUpRight size={17} />
          </Link>
        ))}
      </nav>
    </section>
  )
}
export function Introduction() {
  const { french: f } = useText()
  return (
    <>
      <section className="d-hero">
        <Signal />
        <div className="d-pitch">
          <div className="d-eyebrow">
            <span>{f ? 'API publique' : 'Public API'} v1</span>{' '}
            <span>{statusLabel[Number(f)]}</span>
          </div>
          <h1>
            {f ? 'Créez avec les données' : 'Build with environmental'}{' '}
            <span>{f ? 'ambiantes.' : 'intelligence.'}</span>
          </h1>
          <p>
            {f
              ? 'Intégrez la température, l’humidité, le CO₂ et le bruit dans vos applications. Explorez la proposition d’API avec des mesures simulées.'
              : 'Bring temperature, humidity, CO₂ and noise data into your applications. Explore the proposed API with simulated room readings.'}
          </p>
          <div className="d-buttons">
            <Link className="d-primary" to={route('quickstart')}>
              {f ? 'Démarrage rapide' : 'Quickstart'} <ArrowRight size={16} />
            </Link>
            <Link to={route('api-reference')}>
              <BookOpen size={16} />
              {f ? 'Référence API' : 'API reference'}
            </Link>
          </div>
        </div>
        <Console />
      </section>
      <Directory />
    </>
  )
}
