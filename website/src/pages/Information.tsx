import { Link } from 'react-router'
import { PageHead } from '../components/PageHead'
import { useText } from '../i18n/locale'
import { pages } from '../i18n/pages'
export function Information({ privacy = false }: { privacy?: boolean }) {
  const { lang } = useText()
  const s = pages[lang]
  return (
    <section className="min-h-[70svh] pb-24">
      <PageHead title={privacy ? s.privacy : s.lost} intro={privacy ? s.review : s.message} />
      <div className="wrap-site">
        {privacy && <p className="lead">{s.data}</p>}
        <Link className="text-link" to="/">
          {s.back}
        </Link>
      </div>
    </section>
  )
}
