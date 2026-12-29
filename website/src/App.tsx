import { useState, useEffect } from 'react'
import { Route, Routes, useLocation } from 'react-router'
import { Header } from './components/Header'
import { Locale, type Language } from './i18n/locale'
import { Hero } from './sections/Hero'
import './styles/site.css'

export function App() {
  const [lang, setLang] = useState<Language>('en')
  const { pathname, hash } = useLocation()
  useEffect(() => {
    document.documentElement.lang = lang
  }, [lang])
  useEffect(() => {
    const target = document.getElementById(hash.slice(1) || 'main')
    if (hash && target) target.scrollIntoView()
    else window.scrollTo(0, 0)
    if (hash || window.scrollY === 0) target?.focus({ preventScroll: true })
  }, [pathname, hash])
  return (
    <Locale.Provider value={lang}>
      <Header switchLanguage={() => setLang(lang === 'en' ? 'fr' : 'en')} />
      <main id="main" tabIndex={-1} className="outline-none">
        <Routes>
          <Route path="*" element={<Hero />} />
        </Routes>
      </main>
    </Locale.Provider>
  )
}
