import { Metadata } from './components/Metadata'
import { People } from './pages/Team'
import { Download } from './pages/Download'
import { Information } from './pages/Information'
import { Closing, Footer } from './components/Footer'
import { Technology } from './sections/Technology'
import { Roles } from './sections/Roles'
import { Tools, Audience } from './sections/Tools'
import { Product } from './pages/Product'
import { Engineering } from './pages/Engineering'
import { Demos } from './demos/Demos'
import { lazy, Suspense, useState, useEffect } from 'react'
import { Route, Routes, useLocation } from 'react-router'
import { Header } from './components/Header'
import { Locale, type Language } from './i18n/locale'
import { Hero } from './sections/Hero'
import './styles/site.css'
import { Story } from './sections/Story'

const LazyDocs = lazy(() => import('./developers/Portal'))
export function App({
  Docs = LazyDocs,
}: {
  Docs?: typeof LazyDocs | typeof import('./developers/Portal').default
}) {
  const [lang, setLang] = useState<Language>('en')
  const { pathname, hash, key } = useLocation()
  useEffect(() => {
    document.documentElement.lang = lang
    document.dispatchEvent(new Event('roomsense:locale'))
  }, [lang])
  useEffect(() => {
    if (!document.querySelector('.hero, .tech-zone, .roster, .demo-slot')) return
    const media = matchMedia(
      '(prefers-reduced-motion: no-preference) and (min-width: 900px) and (min-height: 660px)',
    )
    let disposed = false
    let cleanup: (() => void) | undefined
    const enable = () => {
      if (!media.matches) return
      media.removeEventListener('change', enable)
      import('./animation/scroll')
        .then((module) => {
          if (!disposed) cleanup = module.start()
        })
        .catch(() => {
          /* All content is visible without motion. */
        })
    }
    media.addEventListener('change', enable)
    enable()
    return () => {
      disposed = true
      media.removeEventListener('change', enable)
      cleanup?.()
    }
  }, [pathname])
  useEffect(() => {
    const target = document.getElementById(hash.slice(1) || 'main')
    if (hash && target) {
      // Give deep links a focus destination without adding a tab stop.
      if (!target.hasAttribute('tabindex')) target.tabIndex = -1
      if (target.dispatchEvent(new Event('roomsense:jump', { bubbles: true, cancelable: true })))
        target.scrollIntoView()
    } else window.scrollTo(0, 0)
    if (hash || window.scrollY === 0) target?.focus({ preventScroll: true })
  }, [pathname, hash, key])
  if (/^\/developers(?:\/|$)/.test(pathname))
    return (
      <Locale.Provider value={lang}>
        <Suspense fallback={<div role="status">RoomSense</div>}>
          <Docs switchLanguage={() => setLang(lang === 'en' ? 'fr' : 'en')} />
        </Suspense>
      </Locale.Provider>
    )
  return (
    <Locale.Provider value={lang}>
      <Metadata />
      <Header switchLanguage={() => setLang(lang === 'en' ? 'fr' : 'en')} />
      <main id="main" tabIndex={-1} className="outline-none">
        <Routes>
          <Route path="/technology" element={<Engineering />} />
          <Route path="/product" element={<Product />} />
          <Route
            path="/"
            element={
              <>
                <Hero />
                <Story />
                <Demos />
                <Tools />
                <Technology />
                <Audience />
                <Roles />
                <People />
                <Closing />
              </>
            }
          />
          <Route path="/team" element={<People full />} />
          <Route path="/download" element={<Download />} />
          <Route path="/privacy" element={<Information privacy />} />
          <Route path="*" element={<Information />} />
        </Routes>
      </main>
      <Footer />
    </Locale.Provider>
  )
}
