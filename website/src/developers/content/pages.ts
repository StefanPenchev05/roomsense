import { api, ids, operations, reference, type Copy, type Operation } from '../contracts/api.ts'
export const route = (slug: string) => '/developers/' + (slug ? slug + '/' : '')
export const labels = {
  proposed: ['Proposed', 'Proposition'],
  development: ['In development', 'En développement'],
  preview: ['Preview', 'Aperçu'],
  stable: ['Stable', 'Stable'],
  deprecated: ['Deprecated', 'Obsolète'],
} as const
export const statusLabel = labels[api.status]
export type Widget =
  | Operation
  | 'auth'
  | 'scopes'
  | 'directory'
  | 'fields'
  | 'schema'
  | 'limits'
  | 'errors'
  | 'publication'
  | 'aggregation'
  | 'pagination'
  | 'rate'
  | 'python'
  | 'javascript'
  | 'rust'
  | 'cpp'
  | 'metricsTable'
  | 'pandas'
  | 'dashboard'
  | 'cache'
  | 'format'
  | 'status'
export interface Section {
  id: string
  title: Copy
  body: Copy
  widget?: Widget
}
export interface Page {
  slug: string
  title: Copy
  intro: Copy
  sections: Section[]
  operation?: Operation
}
const s = (id: string, en: string, fr: string, a: string, b: string, widget?: Widget): Section => ({
  id,
  title: [en, fr],
  body: [a, b],
  widget,
})
const p = (
  slug: string,
  en: string,
  fr: string,
  a: string,
  b: string,
  ...sections: Section[]
): Page => ({ slug, title: [en, fr], intro: [a, b], sections })
const overview = p(
  '',
  'Overview',
  'Vue d’ensemble',
  'Explore the proposed RoomSense Public Environmental Data API with synthetic measurements.',
  'Explorez la proposition d’API publique de RoomSense avec des mesures simulées.',
)
const quickstart = p(
  'quickstart',
  'Quickstart',
  'Démarrage rapide',
  'Follow one room from discovery to a time series. Try each request locally in the playground. The production API and key issuance are unavailable.',
  'Passez de la découverte d’une salle à une série temporelle. Testez chaque requête dans le simulateur local. L’API de production et la création de clés sont indisponibles.',
  s(
    'key',
    '1. Prepare a developer key',
    '1. Préparer une clé',
    'Once issuance opens, request a key with read access to rooms and measurements plus aggregation access. Keep it in a server secret store and inject ROOMSENSE_API_KEY at runtime.',
    'Quand la création sera ouverte, demandez une clé pour lire les salles et les mesures et accéder aux agrégats. Conservez-la dans un coffre de secrets côté serveur et injectez ROOMSENSE_API_KEY à l’exécution.',
  ),
  s(
    'authenticate',
    '2. Authenticate over HTTPS',
    '2. Authentifier la requête HTTPS',
    'Send the key in this header on every request. The examples use a reserved .example host. Replace it only after an official hostname is published.',
    'Envoyez la clé dans cet en-tête à chaque requête. Le domaine .example est réservé aux exemples. Attendez la publication du nom officiel pour le remplacer.',
    'auth',
  ),
  s(
    'find',
    '3. List public rooms',
    '3. Lister les salles publiques',
    'Start with the room list. Follow meta.next_cursor if the first page omits the room you need.',
    'Commencez par la liste. Suivez meta.next_cursor si la salle recherchée manque sur la première page.',
    'rooms',
  ),
  s(
    'select',
    '4. Choose a room',
    '4. Choisir une salle',
    'Use data[].id as the public identifier. Display names can change. Check metrics and minimum_resolution_seconds. For this walkthrough, choose Studio B for its four signals.',
    'Conservez data[].id, le nom pouvant changer. Vérifiez metrics et minimum_resolution_seconds. Studio B publie les quatre mesures.',
    'room',
  ),
  s(
    'current',
    '5. Read the latest values',
    '5. Lire les dernières valeurs',
    'Check period_end or observed_at for freshness. generated_at tells you when the response was built.',
    'Vérifiez period_end ou observed_at pour juger de la fraîcheur. generated_at indique la création de la réponse.',
    'latest',
  ),
  s(
    'history',
    '6. Retrieve history',
    '6. Lire l’historique',
    'Choose temperature and a UTC window. Keep the start inclusive and end exclusive when combining adjacent requests.',
    'Sélectionnez la température et une plage UTC. Enchaînez les fenêtres avec un début inclus et une fin exclue.',
    'history',
  ),
  s(
    'aggregate',
    '7. Group into 15-minute periods',
    '7. Regrouper par quart d’heure',
    'Request 900-second intervals and check sample_count before comparing means.',
    'Demandez des intervalles de 900 secondes et contrôlez sample_count avant de comparer les moyennes.',
    'aggregate',
  ),
  s(
    'integrate',
    '8. Connect your application',
    '8. Intégrer votre application',
    'Parse JSON on your server. Preserve units, timestamps and quality. Pass only approved results to a dashboard and handle missing periods as gaps. See the integration examples for working client patterns.',
    'Analysez le JSON côté serveur. Conservez unités, dates et qualité. Transmettez uniquement les résultats approuvés et laissez les périodes absentes vides. Les exemples présentent les clients possibles.',
  ),
)
const authentication = p(
  'authentication',
  'Authentication',
  'Authentification',
  'A developer key identifies an external application. Public documentation is open to everyone. Every data request would require a valid key.',
  'Une clé identifie une application externe. La documentation est ouverte à tous. Chaque demande de données nécessiterait une clé valide.',
  s(
    'bearer',
    'Bearer header',
    'En-tête Bearer',
    'Send the key over HTTPS. Anyone holding the secret can use its permissions. Never put it in a URL, where history, logs and referrers could retain it. Redact the header from diagnostics.',
    'Envoyez la clé via HTTPS. Quiconque possède le secret peut exercer ses droits. Évitez les URL qui peuvent figurer dans l’historique, les journaux et les référents. Masquez l’en-tête dans les diagnostics.',
    'auth',
  ),
  s(
    'format',
    'Proposed key format',
    'Format de clé proposé',
    'The identifier would help locate the key record. The random secret proves possession. This pattern is a proposal and cannot authenticate a request.',
    'L’identifiant permettrait de retrouver la clé. La partie aléatoire prouve la possession du secret. Ce modèle proposé ne permet aucune connexion.',
    'format',
  ),
  s(
    'boundaries',
    'Keep identities separate',
    'Séparer les identités',
    'A developer key would grant only its selected scopes. Desktop sessions represent users. Device credentials identify sensors. Neither can replace a developer key. A valid key cannot override publication policy.',
    'Une clé ne donnerait que les droits choisis. Les sessions de bureau représentent des utilisateurs et les identifiants des capteurs représentent des appareils. Aucun ne remplace la clé. Celle-ci ne contourne jamais les règles de publication.',
    'scopes',
  ),
  s(
    'storage',
    'Store and rotate secrets',
    'Stockage et rotation',
    'Use a server process and a secret manager. Browser bundles, client storage and source maps can be inspected. Replace keys before expiry and revoke retired keys. A rejected or expired key needs replacement before a retry.',
    'Utilisez un processus serveur et un coffre de secrets. Le code distribué au navigateur, le stockage local et les cartes de sources sont consultables. Remplacez les clés avant expiration et révoquez les anciennes avant tout nouvel usage.',
  ),
)
const keys = p(
  'api-keys',
  'API keys',
  'Clés API',
  'Key issuance is planned. No developer credentials are available here. Use the simulator without entering a secret.',
  'La création de clés est prévue. Aucun identifiant développeur n’est disponible ici. Utilisez la simulation sans saisir de secret.',
  s(
    'create',
    'Create and name a key',
    'Créer et nommer une clé',
    'The proposed flow starts with a descriptive name for one integration and environment, such as a research export in staging. Choose the narrowest scopes and set an expiry. Copy the full secret once at creation directly into secure storage.',
    'Donnez un nom explicite à chaque intégration et environnement, par exemple un export de recherche en préproduction. Limitez les droits et fixez une échéance. Copiez le secret complet, visible une seule fois à la création, directement dans le coffre.',
    'scopes',
  ),
  s(
    'review',
    'Review metadata',
    'Vérifier les métadonnées',
    'Record the public key identifier, owner, name, scopes, creation date, expiry and revocation status. Subsequent views should reveal only metadata. Replace a lost secret.',
    'Consignez l’identifiant public de la clé, le responsable, le nom, les droits, la création, l’échéance et la révocation. Seules les métadonnées devraient rester visibles. Remplacez un secret perdu.',
  ),
  s(
    'rotation',
    'Rotate before expiry',
    'Renouveler avant expiration',
    'Create a replacement, update your server, verify a permitted request, then revoke the old key and remove stored copies. Revoke unused keys when an integration ends.',
    'Créez une nouvelle clé, mettez le serveur à jour et vérifiez une requête autorisée. Révoquez ensuite l’ancienne et supprimez les copies. Révoquez les clés inutilisées à la fin du projet.',
  ),
  s(
    'compromise',
    'If a key leaks',
    'En cas de fuite',
    'Revoke it immediately, alert the owner, check usage, remove the source of exposure and provision a new secret. Deleting the visible copy alone leaves the key usable.',
    'Révoquez la clé immédiatement. Prévenez le responsable, vérifiez l’activité, éliminez la cause de la fuite et créez un nouveau secret. La suppression de la copie visible laisse la clé utilisable.',
  ),
)
const referencePage = p(
  'api-reference',
  'API reference',
  'Référence API',
  'Six proposed read-only operations for environmental data. Use HTTPS, the version in the URL and an API key in the Authorization header. GET requests have no body.',
  'Six opérations proposées en lecture seule pour les données environnementales. Utilisez HTTPS, la version dans l’URL et une clé dans Authorization. Les requêtes GET sont sans corps.',
  s(
    'operations',
    'Resources',
    'Ressources',
    'The reserved example host is used throughout. Responses use JSON. Errors use application/problem+json.',
    'Les exemples utilisent un domaine réservé. Les réponses sont en JSON et les erreurs au format application/problem+json.',
    'directory',
  ),
  s(
    'boundaries',
    'What is in scope',
    'Périmètre',
    'Room discovery supports measurement access. Accounts, preferences, recommendations, reservations, devices, administration and telemetry writes are outside this API.',
    'La recherche de salles facilite l’accès aux mesures. Comptes, préférences, recommandations, réservations, appareils, administration et envoi de télémétrie sont exclus.',
  ),
  s(
    'implementation',
    'Implementation status',
    'État du développement',
    'The repository contains a Rust and Axum service with health checks and a PostgreSQL measurement catalogue. The desktop and ingestion contracts differ from this proposed public interface. Public routes, SQLx queries for these operations and authorised Cloudflare Tunnel connectivity remain proposals within the modular monolith.',
    'Le dépôt contient un service Rust et Axum avec contrôles d’état et un catalogue PostgreSQL. Les contrats du bureau et de collecte diffèrent de cette interface. Les routes publiques, leurs requêtes SQLx et un accès autorisé via Cloudflare Tunnel restent proposés au sein du monolithe modulaire.',
  ),
)
const limits = api.limits
function endpoint(operation: Operation): Page {
  const { title, intro, params } = operations[operation]
  const paginated = params.some((x) => x === 'cursor')
  const sections = [
    s(
      'parameters',
      'Parameters',
      'Paramètres',
      'Use the bearer header. Send path and query values only. Omit optional parameters to use their defaults.',
      'Utilisez l’en-tête Bearer. Envoyez uniquement les paramètres de chemin et de requête. Omettez les paramètres facultatifs pour utiliser leurs valeurs par défaut.',
      'fields',
    ),
  ]
  if (operation === 'metrics')
    sections.push(
      s(
        'units',
        'Signals and units',
        'Signaux et unités',
        'The telemetry keys below are verified in the database catalogue. Public identifiers and canonical units are proposed. Values are JSON numbers.',
        'Les clés de télémétrie figurent dans le catalogue de la base. Les identifiants et unités publics sont proposés. Les valeurs sont des nombres JSON.',
        'metricsTable',
      ),
    )
  if (operation === 'aggregate')
    sections.push(
      s(
        'buckets',
        'From samples to buckets',
        'Des lectures aux tranches',
        `Only full UTC buckets count. Each carries min, max, sample_count and a value (mean, or maximum for noise). Coverage is the valid fraction of expected readings when cadence is known. Missing and invalid readings never count as zero. Request up to ${limits.aggregateDays} days and ${limits.buckets} buckets.`,
        `Seules les tranches UTC complètes comptent. Chacune fournit min, max, sample_count et une valeur (moyenne, ou maximum pour le bruit). La couverture indique la fraction valide attendue si la cadence est connue. Aucune valeur manquante ou invalide ne vaut zéro. Maximum de ${limits.aggregateDays} jours et ${limits.buckets} tranches.`,
        'aggregation',
      ),
    )
  if (['latest', 'history', 'aggregate', 'metrics'].includes(operation))
    sections.push(
      s(
        'quality',
        'Time and quality',
        'Temps et qualité',
        'A raw value has observed_at in UTC. A summary spans [period_start, period_end). Check quality on every signal. Partial periods have fewer valid samples. Empty ones are omitted. Treat old timestamps as stale according to your use case, allowing for resolution and delay.',
        'Une valeur brute porte observed_at en UTC. Une synthèse couvre [period_start, period_end). Vérifiez quality pour chaque signal. Les périodes partielles ont moins de lectures valides. Les périodes vides sont omises. Évaluez la fraîcheur selon votre usage, le délai et la résolution.',
      ),
    )
  if (operation === 'history')
    sections.push(
      s(
        'range',
        'History window',
        'Fenêtre historique',
        `Request at most ${limits.historyHours} hours in this draft. Results depend on retention and room policy. Zero minimum resolution permits raw samples. Otherwise expect summaries at the allowed resolution.`,
        `La proposition limite la demande à ${limits.historyHours} heures. Les résultats dépendent de la conservation et de la politique. Une résolution minimale de zéro permet les données brutes. Sinon vous recevrez des synthèses à la résolution autorisée.`,
      ),
    )
  sections.push(
    s(
      'publication',
      'Publication and limits',
      'Publication et limites',
      'Rooms start public. Administrators may make them private. Private and archived rooms stay hidden. Only approved names, public IDs, allowed signals and published periods are accessible. The catalogue alone grants no room access.',
      'Les salles sont publiques par défaut. Un administrateur peut les rendre privées. Les salles privées ou archivées restent invisibles. Seuls les noms approuvés, identifiants publics, signaux autorisés et périodes publiées sont accessibles. Le catalogue ne donne aucun droit sur une salle.',
    ),
  )
  sections.push(
    s(
      'paging',
      'Pagination and quota',
      'Pagination et quota',
      (paginated
        ? 'Pass meta.next_cursor as cursor until it is null. Keep all other parameters fixed. '
        : 'This response is not paginated. ') +
        `Proposed shared budget of ${limits.perMinute} requests per minute per key, with a burst of ${limits.burst}.`,
      (paginated
        ? 'Passez meta.next_cursor dans cursor jusqu’à la valeur null. Gardez les autres paramètres identiques. '
        : 'Cette réponse est sans pagination. ') +
        `Quota commun proposé de ${limits.perMinute} requêtes par minute par clé, avec une rafale de ${limits.burst}.`,
    ),
  )
  sections.push(
    s(
      'response',
      'Response schema',
      'Schéma de réponse',
      'Expand fields to inspect the proposed JSON structure.',
      'Dépliez les champs pour examiner la structure JSON proposée.',
      'schema',
    ),
    s(
      'statuses',
      'HTTP responses',
      'Réponses HTTP',
      'Select a status in the example to inspect its response.',
      'Choisissez un statut dans l’exemple pour examiner la réponse.',
      'status',
    ),
  )
  return { slug: reference(operation), operation, title, intro, sections }
}
const publication = p(
  'publication',
  'Publication policies',
  'Règles de publication',
  'An API key permits requests. Each room determines what can be published and when.',
  'Une clé autorise les requêtes. Chaque salle détermine quelles données publier et quand.',
  s(
    'timing',
    'When does a reading become visible?',
    'Quand une mesure devient-elle visible ?',
    'Resolution sets the shortest public period. The delay starts at the end of that period, or at observation for raw data. Try moving a reading across a boundary.',
    'La résolution fixe la plus courte période publique. Le délai commence à la fermeture de la période ou à la lecture brute. Déplacez une mesure au-delà d’une limite.',
    'publication',
  ),
  s(
    'visibility',
    'Visibility comes first',
    'La visibilité prime',
    'Rooms are public by default. Administrators can make them private. Archived and private rooms remain inaccessible with any key. Individual metric restrictions are proposed. Each room controls its resolution and delay. Five minutes and fifteen minutes respectively are proposed defaults.',
    'Les salles sont publiques par défaut. Un administrateur peut les rendre privées. Aucune clé ne donne accès aux salles privées ou archivées. Des restrictions par mesure sont proposées. Chaque salle définit sa résolution et son délai. Les valeurs initiales proposées sont de cinq et quinze minutes.',
  ),
  s(
    'approval',
    'Before publication',
    'Avant publication',
    'Institutions must approve their policy before exposing data. A change can block future requests, but cannot recall copies already downloaded.',
    'L’établissement doit approuver ses règles avant toute publication. Une modification peut bloquer les requêtes futures sans pouvoir rappeler les copies déjà téléchargées.',
  ),
)
const pagination = p(
  'pagination',
  'Cursor pagination',
  'Pagination par curseur',
  'List rooms by ascending public ID and history by ascending UTC time. Follow the returned cursor to keep your place.',
  'Les salles suivent l’ordre des identifiants publics et les mesures l’ordre chronologique UTC. Le curseur retourné conserve la position.',
  s(
    'cursor',
    'Follow the next page',
    'Passer à la page suivante',
    `The proposed default is ${limits.page} rows, up to ${limits.maxPage}. Treat next_cursor as opaque. Copy it unchanged into cursor for the same filters and limit. Stop at null.`,
    `La taille proposée est de ${limits.page} lignes, jusqu’à ${limits.maxPage}. Le curseur est opaque. Copiez next_cursor dans cursor sans modifier filtres ni limite. Arrêtez à null.`,
    'pagination',
  ),
  s(
    'changes',
    'If access changes',
    'Si les droits changent',
    'Every page must recheck visibility. A key or policy change may remove results. On an expired or invalid cursor, restart the original window and deduplicate by public room, metric and observation or period time.',
    'Chaque page doit revérifier la visibilité. Les résultats peuvent changer. Si le curseur expire ou devient invalide, recommencez et dédupliquez par salle publique, mesure et date de lecture ou de période.',
  ),
  s(
    'python',
    'Python',
    'Python',
    'Read all pages with requests. This small example stops on HTTP errors.',
    'Parcourez les pages avec requests. Cet exemple s’arrête en cas d’erreur HTTP.',
    'python',
  ),
  s(
    'javascript',
    'JavaScript',
    'JavaScript',
    'Run as a Node.js ES module with built-in fetch. Keep your key on the server.',
    'Utilisez un module ES Node.js avec fetch intégré. Gardez la clé sur le serveur.',
    'javascript',
  ),
)
const rate = p(
  'rate-limits',
  'Rate limits and caching',
  'Quotas et cache',
  'These starting values are provisional. Raspberry Pi performance testing is still needed.',
  'Ces valeurs de départ sont provisoires. Des tests sur Raspberry Pi restent nécessaires.',
  s(
    'limits',
    'Proposed limits',
    'Limites proposées',
    'Plan around the shared budget of each key.',
    'Prévoyez le partage du quota de chaque clé.',
    'limits',
  ),
  s(
    'bucket',
    'Try a burst',
    'Simuler une rafale',
    'Each request consumes one token. In this example the bucket gains one token per second up to capacity. Exhaust it to see HTTP 429.',
    'Une requête consomme un jeton. Ici la réserve gagne un jeton par seconde jusqu’à sa capacité. Épuisez-la pour obtenir HTTP 429.',
    'rate',
  ),
  s(
    'retry',
    'Retry with care',
    'Gérer les nouvelles tentatives',
    'Wait at least Retry-After. Double the wait after each failure, add a small random delay and cap attempts. Align polling with publication. Read ranges or pages together where supported.',
    'Respectez au minimum Retry-After. Doublez l’attente après chaque échec, ajoutez un léger délai aléatoire et limitez les essais. Alignez les appels sur la publication et regroupez les lectures par plages ou pages si possible.',
  ),
  s(
    'caching',
    'Conditional requests',
    'Requêtes conditionnelles',
    'HTTP caching and a bounded in-memory cache are selected. Keep private client copies separate by key and query. Send the previous ETag as If-None-Match. Only reuse the body after an authorised 304. Replace it on 200 and clear inaccessible data. Authentication and policy checks still apply to cache hits. Never use an anonymous shared CDN cache.',
    'Le cache HTTP et un cache mémoire borné sont retenus. Isolez les copies privées par clé et requête. Passez l’ETag précédent dans If-None-Match. Réutilisez le corps après un 304 autorisé. Remplacez-le sur 200 et effacez les données inaccessibles. Le cache reste soumis aux droits. Évitez tout cache CDN anonyme.',
    'cache',
  ),
)
const errors = p(
  'errors',
  'HTTP errors',
  'Erreurs HTTP',
  'Read the HTTP status first. Use the proposed code extension for application logic and detail for people.',
  'Lisez le statut HTTP en premier. Utilisez l’extension code proposée pour le traitement et detail pour les explications.',
  s(
    'problems',
    'Problem Details',
    'Détail des erreurs',
    'The draft uses RFC 9457 and application/problem+json. Examples use about:blank. The status phrase is the generic title for that type. The more specific example titles remain provisional.',
    'La proposition utilise la RFC 9457 et application/problem+json. Pour about:blank, le titre générique reprend le statut HTTP. Les titres plus précis des exemples restent provisoires.',
    'errors',
  ),
)
const examples = p(
  'examples',
  'Integration examples',
  'Exemples d’intégration',
  'Adapt these server-side examples when the API opens. They target a reserved host and read ROOMSENSE_API_KEY from the environment.',
  'Adaptez ces exemples côté serveur à l’ouverture de l’API. Ils ciblent un domaine réservé et lisent ROOMSENSE_API_KEY dans l’environnement.',
  s(
    'analysis',
    'CO₂ analysis and CSV export',
    'Analyse du CO₂ et export CSV',
    'Use Python with requests and pandas for Studio B. Summarise valid period values in ppm and export all returned rows locally with their quality labels.',
    'Utilisez requests et pandas pour Studio B. Résumez les valeurs valides des périodes en ppm et exportez toutes les lignes avec leur qualité.',
    'pandas',
  ),
  s(
    'dashboard',
    'JavaScript dashboard',
    'Tableau de bord JavaScript',
    'Build a terminal dashboard in a Node.js ES module. For a web dashboard, let your server return only authorised fields. Never bundle a long-lived key into a browser app.',
    'Créez un tableau de bord en terminal avec un module ES Node.js. Pour le Web, renvoyez uniquement les champs autorisés depuis le serveur. Gardez les clés durables hors du navigateur.',
    'dashboard',
  ),
  s(
    'rust',
    'Rust client',
    'Client Rust',
    'Enable blocking and json in reqwest, derive in serde and add serde_json. This synchronous client deserialises the response envelope.',
    'Activez blocking et json pour reqwest et derive pour serde, puis ajoutez serde_json. Ce client synchrone désérialise la réponse.',
    'rust',
  ),
  s(
    'cpp',
    'C++ client',
    'Client C++',
    'Link libcurl with -lcurl. This example writes the HTTPS response to standard output. Keep certificate verification enabled.',
    'Liez libcurl avec -lcurl. Cet exemple écrit la réponse HTTPS sur la sortie standard. Conservez la vérification des certificats.',
    'cpp',
  ),
  s(
    'research',
    'Prepare a research dataset',
    'Préparer un jeu de recherche',
    'Confirm usage rights first. Record the query, units, room policy and UTC window. Deduplicate periods, mark gaps and track coverage. Split training and evaluation windows chronologically to avoid leaking future observations.',
    'Vérifiez les droits. Consignez requête, unités, politique et plage UTC. Dédupliquez les périodes, marquez les lacunes et mesurez la couverture. Séparez apprentissage et évaluation dans le temps pour éviter d’utiliser des observations futures.',
  ),
)
const playground = p(
  'playground',
  'API playground',
  'Simulateur API',
  'Run a request against synthetic rooms in your browser. No credentials or network connection required.',
  'Testez une requête sur des salles fictives dans votre navigateur, sans clé ni connexion au service.',
)
const policy = p(
  'data-policy',
  'Data usage and privacy',
  'Données et confidentialité',
  'Environmental patterns may indirectly reveal activity in a room. Review the intended use before publication or redistribution.',
  'Des variations ambiantes peuvent révéler indirectement l’activité d’une salle. Examinez l’usage prévu avant toute diffusion.',
  s(
    'controls',
    'Publication controls',
    'Contrôles de publication',
    'All rooms start public. Administrators can hide individual rooms, adjust resolution and delay and, under the proposal, restrict specific metrics. API keys remain mandatory. No occupancy, schedules, device identifiers or private room details are included.',
    'Les salles sont publiques par défaut. Les administrateurs peuvent masquer une salle, régler la résolution et le délai et, selon la proposition, limiter certaines mesures. La clé reste obligatoire. Les données excluent occupation, horaires, identifiants d’appareils et détails privés.',
  ),
  s(
    'retention',
    'Retention and reuse',
    'Conservation et réutilisation',
    'Retention periods are pending. Historical results may be incomplete. Minimise local storage, set deletion dates, avoid identifying people and seek approval before sharing. Downloads cannot be remotely recalled.',
    'La durée de conservation reste à définir. L’historique peut être incomplet. Limitez les copies, prévoyez leur suppression, évitez toute identification et demandez une autorisation avant partage. Un téléchargement ne peut être repris à distance.',
  ),
  s(
    'terms',
    'Approval pending',
    'Approbation en attente',
    'Institutions must approve publication. Licensing and legal terms are pending. This guide grants no licence or permission to redistribute data.',
    'Les établissements doivent approuver la publication. La licence et les conditions juridiques restent à définir. Ce guide n’accorde aucune licence ni autorisation de redistribution.',
  ),
)
const changes = p(
  'changelog',
  'Changelog',
  'Journal des modifications',
  'There are no public API releases yet.',
  'Aucune version publique de l’API n’est encore disponible.',
  s(
    'draft',
    'Current documentation draft',
    'Proposition actuelle',
    'The initial draft describes six GET operations, four read scopes, publication rules and simulated responses. It introduces no live endpoint. Future verified changes will be recorded here.',
    'La première proposition décrit six opérations GET, quatre droits de lecture, les règles de publication et les réponses simulées. Aucun service public n’est lancé. Les changements vérifiés seront consignés ici.',
  ),
)
export const groups: { title: Copy; pages: Page[] }[] = [
  {
    title: ['Getting started', 'Premiers pas'],
    pages: [overview, quickstart, authentication, keys],
  },
  { title: ['API reference', 'Référence API'], pages: [referencePage, ...ids.map(endpoint)] },
  { title: ['Guides', 'Guides'], pages: [publication, pagination, rate, examples] },
  { title: ['Resources', 'Ressources'], pages: [errors, policy, changes] },
]
export const pages = [...groups.flatMap((g) => g.pages), playground]
export const bySlug = (slug: string) => pages.find((page) => page.slug === slug)
