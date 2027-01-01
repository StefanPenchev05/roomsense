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
import { Introduction, firstQuery } from './components/Introduction'
import { route } from './content/pages'
import { Request, ResponseExample } from './components/Code'
import { Trend } from './components/Trend'
export function Landing() {
  const { french: f } = useText(),
    i = Number(f)
  const [metric, choose] = useState<Metric>('temperature')
  const rows = series(simulate('history', { ...defaults('history'), metric }))
  return (
    <div className="d-landing">
      <Introduction />
      <section className="d-start">
        <div>
          <h2>{f ? 'De la mesure à la tendance' : 'From a reading to a trend'}</h2>
          <p>
            {f
              ? 'Suivez une salle sur une heure. Choisissez une mesure et déplacez le curseur pour consulter les valeurs et leur qualité.'
              : 'Follow Studio B over an hour. Select a metric and move the slider to inspect each reading and its quality.'}
          </p>
          <Link className="d-link" to={route(reference('history'))}>
            {f ? 'Historique des mesures' : 'Measurement history'}
            <ArrowRight size={16} />
          </Link>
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
          <Request id="latest" query={firstQuery} />
          <ResponseExample id="latest" query={firstQuery} />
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
