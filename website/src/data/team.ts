import type { Language } from '../i18n/locale'

type Member = {
  name: string
  portrait?: string
  github?: string
  linkedin?: string
  profile: Record<Language, { role: string; bio?: string }>
}

// Names and roles supplied by the team. Add portraits, biographies and links with approval.
export const team: Member[] = [
  {
    name: 'Yanislav Velikob',
    profile: {
      en: { role: 'Arduino developer' },
      fr: { role: 'Développeur Arduino' },
    },
  },
  {
    name: 'Polina Tapal',
    portrait: 'team/polina-tapal.webp',
    profile: {
      en: { role: 'Arduino developer' },
      fr: { role: 'Développeuse Arduino' },
    },
  },
  {
    name: 'Tudor Pristav',
    portrait: 'team/tudor-pristav.webp',
    profile: {
      en: { role: 'Software developer' },
      fr: { role: 'Développeur logiciel' },
    },
  },
  {
    name: 'Anastasiia Shkamerda',
    portrait: 'team/anastasiia-shkamerda.webp',
    profile: {
      en: { role: 'UX/UI designer & frontend developer' },
      fr: { role: 'Designer UX/UI et développeuse front-end' },
    },
  },
  {
    name: 'Nikita Tronciu',
    portrait: 'team/nikita-tronciu.webp',
    profile: {
      en: { role: 'Marketing & frontend development' },
      fr: { role: 'Marketing et développement front-end' },
    },
  },
  {
    name: 'Nicolle Blanco',
    portrait: 'team/nicolle-blanco.webp',
    profile: {
      en: { role: 'Marketing & UX/UI design' },
      fr: { role: 'Marketing et design UX/UI' },
    },
  },
  {
    name: 'Stefan Penchev',
    portrait: 'team/stefan-penchev.webp',
    profile: {
      en: { role: 'Software engineer · Backend & DevOps' },
      fr: { role: 'Ingénieur logiciel · Back-end et DevOps' },
    },
  },
]
