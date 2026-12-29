import { Link } from 'react-router'
import { ArrowRight } from 'lucide-react'
import { team } from '../data/team'
import { useText } from '../i18n/locale'
import { pages } from '../i18n/pages'
import { asset } from '../components/Brand'
import { PageHead } from '../components/PageHead'
export function People({ full = false }: { full?: boolean }) {
  const { lang } = useText()
  const s = pages[lang]
  return (
    <section>
      {full ? (
        <PageHead title={s.people} intro={s.origin} />
      ) : (
        <div className="split wrap-site border-t border-line pt-24">
          <h2>{s.people}</h2>
          <p>{s.origin}</p>
        </div>
      )}
      <div className={'wrap-site pb-16 ' + (full ? '' : 'mt-16')}>
        {team.map((person) => {
          const profile = person.profile[lang]
          return (
            <article className="person" key={person.name}>
              {person.portrait ? (
                <img src={asset(person.portrait)} alt={person.name} loading="lazy" />
              ) : (
                <div className="monogram">
                  <span aria-hidden="true">
                    {person.name
                      .split(' ')
                      .map((n) => n[0])
                      .join('')}
                  </span>
                  <small>{s.portrait}</small>
                </div>
              )}
              <div>
                {full ? <h2 className="text-4xl">{person.name}</h2> : <h3>{person.name}</h3>}
                <p className="mt-2 text-primary">{profile.role}</p>
                <p className="mt-6 max-w-[50ch]">{profile.bio}</p>
                {person.github && (
                  <a className="text-link mr-5" href={person.github}>
                    GitHub
                  </a>
                )}
                {person.linkedin && (
                  <a className="text-link" href={person.linkedin}>
                    LinkedIn
                  </a>
                )}
                {!full && (
                  <Link className="text-link" to="/team/">
                    {s.about}
                    <ArrowRight size={16} />
                  </Link>
                )}
              </div>
            </article>
          )
        })}
      </div>
    </section>
  )
}
