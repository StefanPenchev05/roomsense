import type { Language } from '../i18n/locale'

type Member = {
  name: string
  portrait?: string
  github?: string
  linkedin?: string
  profile: Record<Language, { role: string; bio: string }>
}
// Public attribution from the repository. Add optional links only with approval.
export const team: Member[] = [
  {
    name: 'Stefan Penchev',
    profile: {
      en: {
        role: 'Software developer',
        bio: 'Stefan developed the Flutter desktop prototype, including teaching profiles and room comparisons. His work connects the readings a teacher sees to the checks and scores behind a recommendation.',
      },
      fr: {
        role: 'Développeur logiciel',
        bio: 'Stefan a développé le prototype Flutter, notamment les profils de cours et la comparaison des salles. Son travail relie les mesures présentées aux enseignants aux vérifications et aux scores qui expliquent chaque recommandation.',
      },
    },
  },
]
