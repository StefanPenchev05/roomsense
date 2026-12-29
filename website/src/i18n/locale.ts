import { createContext, useContext } from 'react'
import { en, fr } from './copy'
export type Language = 'en' | 'fr'
export const Locale = createContext<Language>('en')
export function useText() {
  const lang = useContext(Locale)
  return { lang, t: lang === 'fr' ? fr : en, french: lang === 'fr' }
}
