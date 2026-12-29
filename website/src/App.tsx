import { Technology } from './sections/Technology'
import { Tools, Audience } from './sections/Tools'
import { Product } from './pages/Product'
import { Engineering } from './pages/Engineering'
import { Demos } from './demos/Demos'
import { useState, useEffect } from 'react'
import { Route, Routes, useLocation } from 'react-router'
import { Header } from './components/Header'
import { Locale, type Language } from './i18n/locale'
import { Hero } from './sections/Hero'
import './styles/site.css'
import { Story } from './sections/Story'

export function App() {
  const [lang, setLang] = useState<Language>('en')
  const { pathname, hash, key } = useLocation()
  useEffect(() => {
    document.documentElement.lang = lang
  }, [lang])
  useEffect(() => {
    let disposed = false
    let cleanup: (() => void) | undefined
    if (!matchMedia('(prefers-reduced-motion: reduce)').matches)
      import('./animation/scroll')
        .then((module) => {
          if (!disposed) cleanup = module.start()
        })
        .catch(() => {})
    return () => {
      disposed = true
      cleanup?.()
    }
  }, [pathname, lang])
  useEffect(() => {
    const target = document.getElementById(hash.slice(1) || 'main')
    if (hash && target) {
      if (target.dispatchEvent(new Event('roomsense:jump', { bubbles: true, cancelable: true })))
        target.scrollIntoView()
    } else window.scrollTo(0, 0)
    if (hash || window.scrollY === 0) target?.focus({ preventScroll: true })
  }, [pathname, hash, key])
  return (
    <Locale.Provider value={lang}>
      <Header switchLanguage={() => setLang(lang === 'en' ? 'fr' : 'en')} />
      <main id="main" tabIndex={-1} className="outline-none">
        <Routes>
          <Route path="/technology" element={<Engineering />} />
          <Route path="/product" element={<Product />} />
          <Route
            path="*"
            element={
              <>
                <Hero />
                <Story />
                <Demos />
                <Tools />
                <Technology />
                <Audience />
              </>
            }
          />
        </Routes>
      </main>
    </Locale.Provider>
  )
}
