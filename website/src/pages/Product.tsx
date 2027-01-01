import { PageHead } from '../components/PageHead'
import { useText } from '../i18n/locale'
import { product } from '../i18n/product'
import { Overview } from '../components/Overview'
import { Demos } from '../demos/Demos'
import { Tools, Audience } from '../sections/Tools'
import { Roles } from '../sections/Roles'
export function Product() {
  const { lang } = useText()
  return (
    <>
      <PageHead {...product[lang]} />
      <div className="-mt-20 pb-28">
        <Overview />
      </div>
      <Tools />
      <Roles />
      <Demos />
      <Audience />
    </>
  )
}
