import { AudioLines, Thermometer, Wind } from 'lucide-react'
import { story } from '../i18n/story'
import { useText } from '../i18n/locale'
import { Photo } from '../components/Photo'
import { DecisionFrame } from '../components/DecisionFrame'
import '../styles/story.css'

function Comparison() {
  const { lang, t } = useText()
  const s = story[lang]
  return (
    <section id="comparison">
      <div className="pair">
        <div className="room-photos" aria-hidden="true">
          <Photo name="lab" />
          <div className="quiet-side">
            <Photo name="seminar" />
          </div>
          <i />
        </div>
        <div className="pair-copy wrap-site">
          <div className="split">
            <h2>{s.problem}</h2>
            <p>{s.body}</p>
          </div>
          <div className="room-stats">
            {s.rooms.map((room, i) => (
              <div key={room}>
                <h3>{room}</h3>
                <p>
                  <span>
                    <Thermometer />
                    {(i ? 24.8 : 22.4).toLocaleString(lang)} °C
                  </span>
                  <span>
                    <Wind />
                    {i ? 870 : 642} ppm
                  </span>
                  <span>
                    <AudioLines />
                    {i ? 55 : 38} dBA
                  </span>
                </p>
              </div>
            ))}
          </div>
          <p className="pair-credit">{t.demo}</p>
        </div>
      </div>
    </section>
  )
}
export function Story() {
  const { lang } = useText()
  const s = story[lang]
  return (
    <>
      <Comparison />
      <section id="how" tabIndex={-1} className="narrative wrap-site outline-none">
        <h2>{s.how}</h2>
        <ol className="sequence">
          {s.stages.map(([label, body], i) => (
            <li className="step" key={i}>
              <div className="explain">
                <div>
                  <span aria-hidden="true">0{i + 1}</span>
                  <h3>{label}</h3>
                  <p>{body}</p>
                </div>
              </div>
              <DecisionFrame index={i} />
            </li>
          ))}
        </ol>
      </section>
    </>
  )
}
