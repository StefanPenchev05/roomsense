import { AudioLines, CircleCheck, Radio, SlidersHorizontal, Thermometer, Wind } from 'lucide-react'
import { story } from '../i18n/story'
import { useText } from '../i18n/locale'
import { Photo } from '../components/Photo'
import '../styles/story.css'

const steps = [Radio, SlidersHorizontal, CircleCheck]
export function Story() {
  const { lang, t } = useText()
  const s = story[lang]
  return (
    <div className="wrap-site">
      <section className="space-site" id="comparison">
        <div className="split">
          <h2>{s.problem}</h2>
          <p>{s.body}</p>
        </div>
        <div className="mt-12 grid gap-5 md:grid-cols-2">
          {['seminar', 'lab'].map((name, i) => (
            <figure className="room-scene reveal-mask" key={name}>
              <Photo name={name} />
              <figcaption>
                <h3>{s.rooms[i]}</h3>
                <div>
                  <Thermometer />
                  {(i ? 24.8 : 22.4).toLocaleString(lang)} °C
                  <Wind />
                  {i ? 870 : 642} ppm
                  <AudioLines />
                  {i ? 55 : 38} dBA
                </div>
              </figcaption>
            </figure>
          ))}
        </div>
        <p className="mt-4 text-sm text-muted">{t.demo}</p>
      </section>
      <section id="how" tabIndex={-1} className="narrative outline-none">
        <div className="sticky-story">
          <h2>{s.how}</h2>
          <div className="signal" aria-hidden="true">
            {steps.map((Icon, i) => (
              <div key={i}>
                <Icon />
                <span>{s.stages[i][0]}</span>
              </div>
            ))}
          </div>
        </div>
        <ol>
          {s.stages.map(([label, body, value, reading], i) => (
            <li className="step" key={i}>
              <div>
                <h3>{label}</h3>
                <p>{body}</p>
                <div className="example">
                  <strong>{value}</strong>
                  <span>{reading}</span>
                  <small>{t.demo}</small>
                </div>
              </div>
            </li>
          ))}
        </ol>
      </section>
    </div>
  )
}
