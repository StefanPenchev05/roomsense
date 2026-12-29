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
    <section className="wrap-site pb-24">
      <h2>{s.tools}</h2>
      <div className="features mt-12 grid gap-4 md:grid-cols-5">
        {s.features.map(([label, body], i) => {
          const Icon = icons[i]
          return (
            <article
              key={i}
              className={'feature ' + (i === 0 || i === 3 ? 'md:col-span-3' : 'md:col-span-2')}
            >
              {(i === 0 || i === 3) && <Photo name={i ? 'lab' : 'seminar'} />}
              <Icon className="mb-12 text-primary" size={30} />
              <h3>{label}</h3>
              <p className="mt-3 max-w-[48ch]">{body}</p>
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
    <section className="wrap-site space-site border-t border-line">
      <h2 className="max-w-[18ch]">{s.users}</h2>
      <div className="mt-16 grid gap-10 md:grid-cols-3">
        {s.audience.map(([name, question], i) => {
          const Icon = people[i]
          return (
            <div key={i}>
              <Icon size={28} className="mb-6 text-primary" />
              <h3 className="text-2xl">{name}</h3>
              <p className="mt-4">{question}</p>
            </div>
          )
        })}
      </div>
    </section>
  )
}
