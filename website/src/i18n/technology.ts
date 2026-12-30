export const technology = {
  en: {
    title: 'Technology inside RoomSense.',
    intro:
      'An Arduino collects measurements in the classroom. A Raspberry Pi is the planned home for the services that turn them into a room recommendation.',
    hardware: 'Where the readings start.',
    alt: 'Illustration of an Arduino development board beside a Raspberry Pi.',
    note: 'Illustrative render. The sensor assembly and Arduino model are still being defined.',
    boards: [
      [
        'Arduino',
        'C++ firmware will sample the sensors and package each reading with a timestamp and device identity.',
      ],
      [
        'Raspberry Pi 4',
        'The ARM64 host is intended to run the Rust service, Mosquitto and PostgreSQL together.',
      ],
    ],
    flow: 'Follow a measurement.',
    caption:
      'Proposed HTTPS telemetry path. The current engineering plan describes MQTT or USB serial from the board. The desktop runs on simulation while integration is in development.',
    steps: [
      [
        'Sensors',
        'A room supplies four signals. Sensors measure temperature, relative humidity, CO₂ and sound level.',
      ],
      [
        'Arduino',
        'The node packages measurements into a message, so the server can associate each sample with a source and time.',
      ],
      [
        'HTTPS gateway',
        'In this proposal the board sends an encrypted request to a Rust HTTP gateway. The board does not publish to the internal broker.',
      ],
      [
        'Rust backend',
        'The Rust gateway uses Axum and Tokio. It authenticates the device and validates the message. An accepted HTTP request still awaits persistence.',
      ],
      [
        'Internal MQTT',
        'Mosquitto routes messages from the gateway to the ingestion worker for quality and identity checks. An MQTT acknowledgement confirms broker receipt only.',
      ],
      [
        'PostgreSQL',
        'The worker writes the reading and its timestamp to the room history. A transaction commit confirms storage. A unique device and message ID pair prevents duplicate samples.',
      ],
      [
        'Decision engine',
        'The planned Rust engine checks availability, facilities and data quality before applying AHP weights to eligible rooms.',
      ],
      [
        'Flutter desktop',
        'Teachers compare scores and inspect the reasons for each recommendation. The planned integration uses a service API.',
      ],
    ],
    access:
      'Cloudflare Tunnel supports private developer access to the host. This website runs independently and never requests live telemetry.',
    next: 'Explore the architecture',
    why: 'How the score works.',
    math: 'The teacher compares the four comfort criteria in pairs. AHP converts those choices into relative weights. When comparisons conflict, the prototype asks for a review. For each eligible room, it multiplies the fit for each criterion by its weight, then adds the contributions. A critical reading or an unconfirmed time slot rules a room out before this step.',
  },
  fr: {
    title: 'La technologie RoomSense.',
    intro:
      'Un Arduino relève les mesures dans la salle. Le Raspberry Pi doit héberger les services qui en déduiront une recommandation.',
    hardware: 'À la source des mesures.',
    alt: 'Illustration d’une carte Arduino à côté d’un Raspberry Pi.',
    note: 'Illustration indicative. Le montage des capteurs et le modèle Arduino restent à définir.',
    boards: [
      [
        'Arduino',
        'Le micrologiciel C++ associera les mesures à une heure et à un identifiant d’appareil.',
      ],
      [
        'Raspberry Pi 4',
        'Cet hôte ARM64 est prévu pour faire fonctionner le service Rust, Mosquitto et PostgreSQL.',
      ],
    ],
    flow: 'Le parcours d’une mesure.',
    caption:
      'Parcours HTTPS proposé. Le plan technique actuel prévoit MQTT ou une liaison série USB depuis la carte. Le prototype simule les mesures en attendant cette intégration.',
    steps: [
      [
        'Capteurs',
        'Les capteurs relèvent la température, l’humidité relative, le CO₂ et le niveau sonore.',
      ],
      [
        'Arduino',
        'Le nœud regroupe les mesures dans un message pour identifier la source et l’heure de chaque relevé.',
      ],
      [
        'Passerelle HTTPS',
        'Dans ce parcours, la carte enverrait une requête chiffrée à la passerelle HTTP en Rust, sans accès direct au courtier interne.',
      ],
      [
        'Serveur Rust',
        'Avec Axum et Tokio, la passerelle authentifie l’appareil et vérifie le message. Une requête HTTP acceptée reste à enregistrer.',
      ],
      [
        'MQTT interne',
        'Mosquitto transmet le message de la passerelle au service d’ingestion qui vérifie la qualité et l’identité. L’accusé MQTT confirme uniquement la réception par le courtier.',
      ],
      [
        'PostgreSQL',
        'La validation de la transaction confirme le stockage de la mesure horodatée. La paire unique des identifiants d’appareil et de message empêche les doublons.',
      ],
      [
        'Moteur de décision',
        'Le moteur Rust prévu vérifiera la disponibilité, les installations et la qualité des mesures avant d’appliquer les poids AHP.',
      ],
      [
        'Bureau Flutter',
        'Les enseignants comparent les scores et consultent leurs explications. L’intégration prévue utilise une API.',
      ],
    ],
    access:
      'Cloudflare Tunnel permet un accès privé des développeurs à l’hôte. Ce site est indépendant et ne consulte aucune mesure en direct.',
    next: 'Explorer l’architecture',
    why: 'Comprendre le score.',
    math: 'L’enseignant compare les quatre critères de confort par paires. La méthode AHP transforme ces choix en poids relatifs. Le prototype signale les incohérences. Pour chaque salle admissible, il multiplie la note de chaque critère par son poids et additionne les contributions. Une mesure critique ou un créneau non confirmé exclut la salle avant cette étape.',
  },
}
