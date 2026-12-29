import { useState } from 'react'
import { Link } from 'react-router'
import { ArrowRight, ArrowUpRight, Download as ImportIcon } from 'lucide-react'
import { releases, type Release } from '../data/releases'
import { repository } from '../data/repository'
import { useText } from '../i18n/locale'
import { pages } from '../i18n/pages'
import { asset } from '../components/Brand'

function Build({ release }: { release: Release }) {
  const [index, select] = useState(0)
  const file = release.installers[index]
  const { lang, t } = useText()
  const s = pages[lang]
  return (
    <div className="grid gap-5 py-8 text-left">
      <h2 className="text-3xl">{release.version}</h2>
      <time dateTime={release.date}>
        {new Date(release.date).toLocaleDateString(lang, { dateStyle: 'long', timeZone: 'UTC' })}
      </time>
      <label>
        {s.build}
        <select
          className="mt-2 block max-w-full rounded-lg bg-panel p-3"
          value={index}
          onChange={(e) => select(Number(e.target.value))}
        >
          {release.installers.map((item, i) => (
            <option value={i} key={i}>
              {item.platform} · {item.architecture}
            </option>
          ))}
        </select>
      </label>
      <p>
        {s.requires} · {file.requirements}
      </p>
      <a href={file.url} className="btn primary w-fit">
        <ImportIcon size={16} />
        {t.nav[5]} · {file.size}
      </a>
      {file.sha256 && <code className="break-all">SHA-256 · {file.sha256}</code>}
      <h3>{s.notes}</h3>
      <p className="whitespace-pre-line">{release.notes}</p>
    </div>
  )
}
export function Download({ catalogue = releases }: { catalogue?: Release[] }) {
  const { lang, t } = useText()
  const s = pages[lang]
  const [current, ...previous] = catalogue
  return (
    <section className="download-page">
      <div className="wrap-site max-w-4xl">
        <img src={asset('mark.svg')} width="100" height="100" alt="" className="mx-auto mb-9" />
        <h1>{s.soon}</h1>
        {current ? (
          <>
            <Build release={current} />
            {previous.length > 0 && (
              <div className="text-left">
                <h2 className="my-8 text-2xl">{s.previous}</h2>
                {previous.map((r) => (
                  <details key={r.version}>
                    <summary className="py-3">{r.version}</summary>
                    <Build release={r} />
                  </details>
                ))}
              </div>
            )}
          </>
        ) : (
          <>
            <p className="lead mx-auto mt-8">{s.wait}</p>
            <div className="actions">
              <Link className="btn primary" to="/#features">
                {t.explore}
                <ArrowRight size={18} />
              </Link>
              <a className="btn" href={repository}>
                {s.project}
                <ArrowUpRight size={16} />
              </a>
            </div>
          </>
        )}
      </div>
    </section>
  )
}
