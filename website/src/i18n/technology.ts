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
        'A proposed gateway would accept device messages over HTTPS and pass them to the application.',
      ],
      [
        'Rust backend',
        'Axum handles HTTP requests. Tokio lets the Rust service manage concurrent device and desktop traffic.',
      ],
      [
        'Internal MQTT',
        'Mosquitto routes messages to processing workers. They check quality and reject duplicates before storage.',
      ],
      [
        'PostgreSQL',
        'The database keeps readings, room assignments and timestamps together, preserving the history of each classroom.',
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
        'La passerelle envisagée recevrait les messages des appareils par HTTPS et les transmettrait à l’application.',
      ],
      [
        'Serveur Rust',
        'Axum gère les requêtes HTTP. Tokio permettra au service Rust de traiter en parallèle les échanges avec les appareils et les ordinateurs.',
      ],
      [
        'MQTT interne',
        'Mosquitto dirige les messages vers les traitements qui contrôlent les données et éliminent les doublons.',
      ],
      [
        'PostgreSQL',
        'La base conserve les mesures, les affectations et les horodatages pour maintenir un historique par salle.',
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
