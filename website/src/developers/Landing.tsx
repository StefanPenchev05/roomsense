import { useState } from 'react'
import { Link } from 'react-router'
import {
  ArrowRight,
  ArrowUpRight,
  AudioLines,
  Droplet,
  Thermometer,
  Wind,
  FlaskConical,
  PanelsTopLeft,
  GraduationCap,
} from 'lucide-react'
import { useText } from '../i18n/locale'
import { metricNames, metrics, reference, type Metric } from './contracts/api'
import { defaults, series, simulate } from './simulation/model'
import { route, statusLabel } from './content/pages'
import { Request, ResponseExample } from './components/Code'
import { Trend } from './components/Trend'
export function Landing() {
  const { french: f } = useText(),
    i = Number(f)
  const [metric, choose] = useState<Metric>('temperature')
  const rows = series(simulate('history', { ...defaults('history'), metric }))
  return (
    <div className="d-landing">
      <section className="d-hero">
        <div>
          <div className="d-eyebrow">
            {f ? 'API publique' : 'Public API'} / v1 · {statusLabel[i]}
          </div>
          <h1>
            {f ? 'Créez avec les' : 'Build with'}{' '}
            <span>{f ? 'données ambiantes.' : 'environmental data.'}</span>
          </h1>
          <p>
            {f
              ? 'Explorez les conditions d’une salle, des dernières mesures aux tendances historiques. Testez vos requêtes avec des données fictives.'
              : 'Explore indoor conditions, from the latest reading to a full day of measurements. Test your queries with synthetic room data.'}
          </p>
          <div className="d-buttons">
            <Link className="d-primary" to={route('quickstart')}>
              {f ? 'Lire le guide' : 'Read the docs'} <ArrowRight size={16} />
            </Link>
            <Link to={route('api-reference')}>{f ? 'Explorer l’API' : 'Explore the API'}</Link>
          </div>
        </div>
        <div className="d-scope">
          <div className="d-instrument">
            <b>Studio B</b>
            <span>2027-01-01 · UTC</span>
          </div>
          <div className="d-metrics">
            {metricNames.map((m, k) => {
              const Icon = [Thermometer, Droplet, Wind, AudioLines][k]
              return (
                <button
                  key={m}
                  aria-label={metrics[m].name[i] + ' · ' + (m === 'co2' ? 'CO₂' : metrics[m].unit)}
                  aria-pressed={metric === m}
                  onClick={() => choose(m)}
                >
                  <Icon size={17} style={{ color: 'var(--color-' + m + ')' }} />
                  {m === 'co2' ? 'CO₂' : metrics[m].unit}
                </button>
              )
            })}
          </div>
          <Trend key={metric} rows={rows} />
        </div>
      </section>
      <section className="d-start">
        <div>
          <h2>{f ? 'Votre première requête' : 'Your first request'}</h2>
          <p>
            {f
              ? 'Chaque requête nécessitera une clé côté serveur. Les six opérations et les clés sont encore à l’étude. Le simulateur fonctionne sans identifiant.'
              : 'Every request will require a server-side API key. The six operations and key issuance are still proposals. Try them locally without credentials.'}
          </p>
          <Link className="d-link" to={route('playground')}>
            {f ? 'Ouvrir le simulateur' : 'Open the playground'} <ArrowUpRight size={16} />
          </Link>
        </div>
        <div className="d-samples">
          <Request id="latest" />
          <ResponseExample id="latest" />
        </div>
      </section>
      <section>
        <h2>{f ? 'Pistes d’intégration' : 'What you could build'}</h2>
        <div className="d-cases">
          {[FlaskConical, PanelsTopLeft, GraduationCap].map((Icon, k) => (
            <Link key={k} to={route([reference('history'), 'examples', reference('aggregate')][k])}>
              <Icon />
              <h3>
                {
                  (f
                    ? ['Recherche', 'Tableau de bord', 'Projet pédagogique']
                    : ['Research dataset', 'Room dashboard', 'Class project'])[k]
                }
              </h3>
              <p>
                {
                  (f
                    ? [
                        'Comparez les niveaux de CO₂ par période.',
                        'Affichez les dernières mesures publiées.',
                        'Étudiez comment la résolution modifie une courbe.',
                      ]
                    : [
                        'Compare CO₂ levels across time windows.',
                        'Show the latest published readings for a room.',
                        'Explore how resolution changes a trend.',
                      ])[k]
                }
              </p>
              <ArrowRight size={18} />
            </Link>
          ))}
        </div>
      </section>
    </div>
  )
}
