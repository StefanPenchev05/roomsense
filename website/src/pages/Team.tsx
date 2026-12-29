import { Link } from 'react-router'
import { ArrowRight, ArrowUpRight } from 'lucide-react'
import { team } from '../data/team'
import { repository } from '../data/repository'
import { useText } from '../i18n/locale'
import { pages } from '../i18n/pages'
import { asset } from '../components/Brand'

export function People({ full = false }: { full?: boolean }) {
  const { lang } = useText()
  const s = pages[lang]
  const Title = full ? 'h1' : 'h2'
  const Name = full ? 'h2' : 'h3'
  return (
    <section className={full ? 'team-page' : 'border-t border-line pt-24'}>
      <div className="wrap-site pb-16">
        <div className="split team-intro">
          <Title>{s.people}</Title>
          <p>{s.origin}</p>
        </div>
        <div className="roster">
          {team.map((person) => {
            const profile = person.profile[lang]
            return (
              <article className="person" key={person.name}>
                {person.portrait ? (
                  <img src={asset(person.portrait)} alt={person.name} loading="lazy" />
                ) : (
                  <div className="monogram" aria-hidden="true">
                    <span>
                      {person.name
                        .split(' ')
                        .map((n) => n[0])
                        .join('')}
                    </span>
                  </div>
                )}
                <div>
                  <Name>{person.name}</Name>
                  <p className="mt-2 text-primary">{profile.role}</p>
                  {full && profile.bio && <p className="mt-4">{profile.bio}</p>}
                  {full && person.github && (
                    <a
                      className="text-link mr-5"
                      href={person.github}
                      aria-label={person.name + ' · GitHub'}
                    >
                      GitHub
                    </a>
                  )}
                  {full && person.linkedin && (
                    <a
                      className="text-link"
                      href={person.linkedin}
                      aria-label={person.name + ' · LinkedIn'}
                    >
                      LinkedIn
                    </a>
                  )}
                </div>
              </article>
            )
          })}
          <div className="team-more">
            {team.some((person) => !person.portrait) && (
              <p className="text-sm text-muted">{s.portrait}</p>
            )}
            {full ? (
              <a className="text-link" href={repository}>
                {s.project}
                <ArrowUpRight size={16} />
              </a>
            ) : (
              <Link className="text-link" to="/team/">
                {s.about}
                <ArrowRight size={16} />
              </Link>
            )}
          </div>
        </div>
      </div>
    </section>
  )
}
