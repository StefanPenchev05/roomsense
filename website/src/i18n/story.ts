export const story = {
  en: {
    problem: 'Not every room is the right room.',
    body: 'Two rooms are free at 10 am. One is quiet enough for a discussion. The other has a computer at every seat. Which would you choose for your class?',
    rooms: ['Seminar room', 'Computer lab'],
    how: 'From a reading to a room.',
    stages: [
      [
        'Sense',
        'An Arduino node is designed to sample temperature, humidity, CO₂ and noise. The desktop prototype uses simulated readings.',
        'Seminar room',
        '22.4 °C · 48% · 642 ppm · 38 dBA',
      ],
      [
        'Understand',
        'RoomSense checks the age of each reading and rules out rooms with missing data, critical readings or unmet requirements.',
        '12 seats required',
        '16 seats · All readings current',
      ],
      [
        'Decide',
        'The remaining rooms are ranked against a teaching profile. For a small discussion group, a quieter room can make the difference.',
        'Seminar room',
        'Best match for a quiet seminar',
      ],
    ],
  },
  fr: {
    problem: 'Chaque salle est différente.',
    body: 'Deux salles sont libres à 10 h. L’une est calme, l’autre dispose d’un ordinateur par place. Laquelle choisiriez-vous pour votre cours ?',
    rooms: ['Salle de séminaire', 'Salle informatique'],
    how: 'De la mesure au choix de la salle.',
    stages: [
      [
        'Mesurer',
        'Le projet prévoit un nœud Arduino pour mesurer la température, l’humidité, le CO₂ et le bruit. Le prototype simule ces mesures.',
        'Salle de séminaire',
        '22,4 °C · 48 % · 642 ppm · 38 dBA',
      ],
      [
        'Comprendre',
        'RoomSense vérifie les horaires de mesure et exclut les salles dont les données sont absentes ou critiques ou qui ne remplissent pas les conditions.',
        '12 places requises',
        '16 places · Mesures à jour',
      ],
      [
        'Décider',
        'Les salles retenues sont classées selon un profil de cours. Pour un débat en petit groupe, le calme peut faire la différence.',
        'Salle de séminaire',
        'Meilleur choix pour un séminaire au calme',
      ],
    ],
  },
}
