export const product = {
  en: {
    fallback: [
      'Lab 204 peaks above 1,000 ppm near 14:00. Studio stays below the example threshold.',
      'Lab 204 scores highest when temperature takes priority. Studio leads when quiet matters most.',
    ],
    title: 'Find the right classroom.',
    intro:
      'Try the tools in the RoomSense desktop prototype. The examples on this page run in your browser with simulated readings.',
    trends: 'See how a room changes.',
    body: 'Both rooms start the afternoon below the example threshold. Follow the CO₂ readings through the next class to see which room crosses it.',
    label: 'CO₂ history',
    limit: 'Example threshold',
    table: 'View readings',
    time: 'Time',
    hours: ['6 hours', '24 hours'],
    question: 'What matters in your classroom?',
    try: 'Move the sliders to shift the balance. A quiet seminar and a busy lab can call for different rooms.',
    model:
      'Simplified demo. Each score is a weighted average of four example comfort ratings out of 100. The desktop prototype uses the Analytic Hierarchy Process (AHP) to turn six pairwise comparisons into weights and flag inconsistent choices.',
    weight: 'Your priorities',
    rank: 'Room ranking',
    reset: 'Reset',
    best: 'Best match',
    strong: 'Strongest fit',
    weak: 'Weakest fit',
    compare: 'Compare comfort ratings',
    checks: 'Excluded before scoring',
    reasons: {
      capacity: '8 seats for 12 students',
      critical: 'Critical sensor reading',
      stale: 'No recent reading',
    },
    tools: 'Inside the desktop app.',
    features: [
      [
        'Teaching profiles',
        'Start with the standard lecture template or create a profile for each class. Set comfort ranges, attendance, setup time, equipment and accessibility needs.',
      ],
      [
        'Room availability',
        'The prototype checks sample schedules. Connecting institutional calendars and booking rooms are future work.',
      ],
      [
        'Monitoring and alerts',
        'Check when a sensor last reported. Review disconnected devices, adjust room alert thresholds and acknowledge alerts.',
      ],
      [
        'Rooms and devices',
        'Assign sensors to rooms, compare their histories and export readings to CSV. Administrators can manage simulated users and permissions.',
      ],
    ],
    users: 'One campus, different questions.',
    audience: [
      ['Teachers', 'Which room fits 24 students, has a projector and meets my noise preference?'],
      [
        'Schools and universities',
        'Which teaching spaces show the largest changes between classes?',
      ],
      ['Facilities teams', 'Did CO₂ rise this afternoon, or has a sensor stopped reporting?'],
    ],
  },
  fr: {
    fallback: [
      'Vers 14 h, le laboratoire 204 dépasse les 1 000 ppm. Le studio reste sous ce seuil indicatif.',
      'Le laboratoire 204 arrive en tête pour la température. Le studio se distingue par son calme.',
    ],
    title: 'Choisissez votre salle.',
    intro:
      'Découvrez les outils du prototype de bureau. Ces exemples utilisent des mesures simulées dans votre navigateur.',
    trends: 'Suivez l’évolution des salles.',
    body: 'En début d’après-midi, les deux salles sont sous le seuil indicatif. Suivez le CO₂ pendant le cours suivant pour voir laquelle le dépasse.',
    label: 'Historique du CO₂',
    limit: 'Seuil indicatif',
    table: 'Voir les mesures',
    time: 'Heure',
    hours: ['6 heures', '24 heures'],
    question: 'Quelles sont vos priorités ?',
    try: 'Déplacez les curseurs. Les besoins diffèrent entre un séminaire au calme et un cours en laboratoire.',
    model:
      'Démo simplifiée. Chaque score est une moyenne pondérée de quatre notes de confort sur 100. Le prototype utilise la méthode AHP (analyse hiérarchique multicritère) pour pondérer les critères à partir de six comparaisons par paires et signaler les incohérences.',
    weight: 'Vos priorités',
    rank: 'Classement',
    reset: 'Réinitialiser',
    best: 'Meilleur choix',
    strong: 'Point fort',
    weak: 'Point faible',
    compare: 'Comparer les notes de confort',
    checks: 'Exclusions avant le calcul',
    reasons: {
      capacity: '8 places pour 12 élèves',
      critical: 'Mesure critique',
      stale: 'Aucune mesure récente',
    },
    tools: 'Dans l’application de bureau.',
    features: [
      [
        'Profils de cours',
        'Utilisez le modèle de cours magistral ou créez un profil par activité. Précisez le confort, l’effectif, la préparation, le matériel et l’accessibilité.',
      ],
      [
        'Disponibilité',
        'Le prototype vérifie des horaires fictifs. L’intégration des calendriers et la réservation restent à venir.',
      ],
      [
        'Suivi et alertes',
        'Vérifiez la date de la dernière mesure. Repérez les capteurs déconnectés, réglez les seuils et confirmez la réception des alertes.',
      ],
      [
        'Salles et appareils',
        'Associez les capteurs aux salles, comparez les historiques et exportez les mesures au format CSV. Les administrateurs gèrent les comptes simulés.',
      ],
    ],
    users: 'Un campus, plusieurs points de vue.',
    audience: [
      [
        'Enseignants',
        'Quelle salle peut accueillir 24 élèves, dispose d’un projecteur et respecte mon seuil de bruit ?',
      ],
      [
        'Écoles et universités',
        'Dans quelles salles les conditions changent-elles le plus entre les cours ?',
      ],
      [
        'Services techniques',
        'Le taux de CO₂ a-t-il augmenté cet après-midi ou un capteur a-t-il cessé de transmettre ?',
      ],
    ],
  },
}
