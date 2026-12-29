import { PageHead } from '../components/PageHead'
import { useText } from '../i18n/locale'
import { technology } from '../i18n/technology'
import { Technology } from '../sections/Technology'
export function Engineering() {
  const { lang } = useText()
  return (
    <>
      <PageHead {...technology[lang]} />
      <Technology detail />
    </>
  )
}
