import {
  CalendarClock,
  SlidersHorizontal,
  BellRing,
  Cpu,
  GraduationCap,
  School,
  Wrench,
} from 'lucide-react'
import { useText } from '../i18n/locale'
import { product } from '../i18n/product'
import { Photo } from '../components/Photo'
const icons = [SlidersHorizontal, CalendarClock, BellRing, Cpu]
const people = [GraduationCap, School, Wrench]
export function Tools() {
  const { lang } = useText()
  const s = product[lang]
  return (
    <section className="features wrap-site">
      <div className="feature-title reveal-mask">
        <Photo name="hall" />
        <h2>{s.tools}</h2>
      </div>
      <div>
        {s.features.map(([label, body], i) => {
          const Icon = icons[i]
          return (
            <article key={i} className="feature">
              <Icon size={24} />
              <div>
                <h3>{label}</h3>
                <p>{body}</p>
              </div>
            </article>
          )
        })}
      </div>
    </section>
  )
}
export function Audience() {
  const { lang } = useText()
  const s = product[lang]
  return (
    <section className="audience space-site">
      <div className="wrap-site">
        <h2>{s.users}</h2>
        {s.audience.map(([name, question], i) => {
          const Icon = people[i]
          return (
            <div key={i} className="question">
              <h3>
                <Icon size={22} />
                {name}
              </h3>
              <p>{question}</p>
            </div>
          )
        })}
      </div>
    </section>
  )
}
