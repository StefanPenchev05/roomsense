import { Link } from 'react-router'
import { ArrowRight, ArrowUpRight } from 'lucide-react'
import type { CSSProperties } from 'react'
import { team } from '../data/team'
import { repository } from '../data/repository'
import { useText } from '../i18n/locale'
import { pages } from '../i18n/pages'
import { asset } from '../components/Brand'
import '../styles/team.css'

function chapterNumber(index: number) {
  return String(index + 1).padStart(2, '0')
}

function TeamDial() {
  const { lang } = useText()
  return (
    <div className="team-dial">
      <svg viewBox="0 0 300 300" fill="none" aria-hidden="true">
        <circle
          cx="150"
          cy="150"
          r="141"
          stroke="currentColor"
          strokeDasharray="1 9"
          pathLength="900"
          strokeWidth="5"
        />
        <circle cx="150" cy="150" r="118" stroke="currentColor" />
        <g transform="rotate(-90 150 150)" stroke="var(--color-primary)">
          <circle
            className="dial-progress"
            cx="150"
            cy="150"
            r="118"
            pathLength="1"
            strokeDasharray="1"
            strokeWidth="2"
          />
          <circle className="dial-point" cx="268" cy="150" r="4" fill="white" />
        </g>
      </svg>
      <nav aria-label={pages[lang].chapters}>
        {team.map((person, i) => (
          <button
            type="button"
            key={person.name}
            aria-label={chapterNumber(i) + ' · ' + person.name}
            aria-controls={'member-' + i}
            title={person.name}
            onClick={() =>
              document
                .getElementById('member-' + i)
                ?.scrollIntoView({ block: 'center', behavior: 'smooth' })
            }
          >
            {chapterNumber(i)}
          </button>
        ))}
      </nav>
    </div>
  )
}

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
        <div className="roster" style={{ '--members': team.length } as CSSProperties}>
          <TeamDial />
          {team.map((person, i) => {
            const profile = person.profile[lang]
            return (
              <article className="person" key={person.name}>
                <div className="team-portrait">
                  {person.portrait ? (
                    <img src={asset(person.portrait)} alt={person.name} loading="lazy" />
                  ) : (
                    <div className="monogram" aria-hidden="true" title={s.portrait}>
                      {person.name
                        .split(' ')
                        .map((n) => n[0])
                        .join('')}
                    </div>
                  )}
                </div>
                <div className="person-copy" id={'member-' + i}>
                  <div className="chapter">
                    <span>{chapterNumber(i)}</span>
                    {profile.chapter}
                  </div>
                  <Name>{person.name}</Name>
                  <p className="person-role">{profile.role}</p>
                  <p className="person-story">{profile.story}</p>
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
        </div>
        <div className="team-more">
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
    </section>
  )
}
