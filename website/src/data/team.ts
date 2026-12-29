import type { Language } from '../i18n/locale'

type Member = {
  name: string
  portrait?: string
  github?: string
  linkedin?: string
  profile: Record<Language, { role: string; chapter: string; story: string; bio?: string }>
}

// The order follows a teacher's question from the room to the desktop.
// Names and roles supplied by the team. Add portraits, biographies and links with approval.
export const team: Member[] = [
  {
    name: 'Polina Tapal',
    portrait: 'team/polina-tapal.webp',
    profile: {
      en: {
        role: 'Arduino developer',
        chapter: 'Inside the classroom',
        story:
          'A teacher needs a quiet room for a discussion group of twelve. Polina works on the Arduino system that will measure the sound level in each classroom.',
      },
      fr: {
        role: 'Développeuse Arduino',
        chapter: 'Dans la salle',
        story:
          'Un enseignant cherche une salle calme pour un débat à douze. Polina travaille sur le système Arduino qui mesurera le niveau sonore dans chaque salle.',
      },
    },
  },
  {
    name: 'Yanislav Velikov',
    portrait: 'team/yanislav-velikov.webp',
    profile: {
      en: {
        role: 'Arduino developer',
        chapter: 'The next reading',
        story:
          'The room was quiet at nine. Is it still quiet at ten? Yanislav works alongside Polina on Arduino. Their challenge is to send each reading with the time and the ID of the device that took it.',
      },
      fr: {
        role: 'Développeur Arduino',
        chapter: 'La mesure suivante',
        story:
          'La salle était calme à neuf heures. L’est-elle encore à dix heures ? Yanislav travaille avec Polina sur Arduino. Leur défi est de transmettre chaque mesure avec l’heure et l’identifiant du capteur.',
      },
    },
  },
  {
    name: 'Stefan Penchev',
    portrait: 'team/stefan-penchev.webp',
    profile: {
      en: {
        role: 'Software engineer · Backend & DevOps',
        chapter: 'Behind the scenes',
        story:
          'Which classroom sent that reading? Stefan works on the backend and the infrastructure that will connect incoming measurements to the rooms teachers see on screen.',
      },
      fr: {
        role: 'Ingénieur logiciel · Back-end et DevOps',
        chapter: 'En coulisses',
        story:
          'De quelle salle provient la mesure ? Stefan travaille sur le back-end et l’infrastructure qui permettront de relier chaque mesure à la salle que voit l’enseignant à l’écran.',
      },
    },
  },
  {
    name: 'Tudor Pristav',
    portrait: 'team/tudor-pristav.webp',
    profile: {
      en: {
        role: 'Software developer',
        chapter: 'Narrowing the choice',
        story:
          'The quietest room only seats eight. The software Tudor helps develop checks capacity first, so that room drops out of the running before RoomSense compares noise levels.',
      },
      fr: {
        role: 'Développeur logiciel',
        chapter: 'Le choix se précise',
        story:
          'La salle la plus calme n’a que huit places. Le logiciel que Tudor contribue à développer vérifie d’abord la capacité. Il écarte donc cette salle avant de comparer les niveaux sonores.',
      },
    },
  },
  {
    name: 'Anastasiia Shkamerda',
    portrait: 'team/anastasiia-shkamerda.webp',
    profile: {
      en: {
        role: 'UX/UI designer & frontend developer',
        chapter: 'On the screen',
        story:
          'Two rooms still fit. Anastasiia brings design and frontend development together so the teacher can compare their sound levels and see when each reading was taken.',
      },
      fr: {
        role: 'Designer UX/UI et développeuse front-end',
        chapter: 'À l’écran',
        story:
          'Deux salles conviennent encore. Anastasiia associe design et développement front-end pour que l’enseignant puisse comparer les niveaux sonores et voir l’heure de chaque mesure.',
      },
    },
  },
  {
    name: 'Nikita Tronciu',
    portrait: 'team/nikita-tronciu.webp',
    profile: {
      en: {
        role: 'Marketing & frontend development',
        chapter: 'A change of priorities',
        story:
          'What if the next lesson is a computer lab? Nikita works across the frontend and marketing, showing how a different teaching profile can change which room comes first.',
      },
      fr: {
        role: 'Marketing et développement front-end',
        chapter: 'Les priorités changent',
        story:
          'Et si le prochain cours était un TP d’informatique ? Nikita associe développement front-end et marketing pour montrer comment un changement de profil peut modifier le classement des salles.',
      },
    },
  },
  {
    name: 'Nicolle Blanco',
    portrait: 'team/nicolle-blanco.webp',
    profile: {
      en: {
        role: 'Marketing & UX/UI design',
        chapter: 'Back to the teacher',
        story:
          'For today’s discussion, the teacher picks the quieter room with space for everyone. That is the choice Nicolle helps explain through design and marketing, from the first reading to the final recommendation.',
      },
      fr: {
        role: 'Marketing et design UX/UI',
        chapter: 'Retour au cours',
        story:
          'Pour le débat du jour, l’enseignant choisit la salle la plus calme qui peut accueillir tout le groupe. Par le design et le marketing, Nicolle aide à expliquer ce choix, de la première mesure à la recommandation.',
      },
    },
  },
]
