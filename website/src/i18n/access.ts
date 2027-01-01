import type { Permission } from '../data/access'

const en = {
  link: 'Roles and permissions',
  title: 'Roles and permissions.',
  proposal:
    'This proposal builds on the three roles in the desktop prototype. The access rules are still under review.',
  administrator: {
    name: 'Administrator',
    description:
      'Manages accounts, roles and policies across the institution. An administrator can give a new technician Operator access.',
  },
  operator: {
    name: 'Operator',
    description:
      'Configures rooms and manages devices. If a sensor stops reporting, an operator can acknowledge the alert.',
  },
  viewer: {
    name: 'Viewer',
    description:
      'Checks room conditions and sets personal preferences. A teacher can ask RoomSense to recommend a quiet room for a seminar.',
  },
  shortAdmin: 'Admin',
  caption: 'Proposed permission matrix',
  permission: 'Proposed permissions',
  allowed: 'Allowed',
  denied: 'Not allowed',
  personal:
    'Viewers can acknowledge their own alerts in the prototype. The matrix covers operational alerts only.',
  actions: {
    viewRooms: 'View rooms',
    viewData: 'View environmental data',
    preferences: 'Manage own preferences',
    recommendations: 'Request recommendations',
    alerts: 'Acknowledge operational alerts',
    configureRooms: 'Manage room configuration',
    devices: 'Manage devices',
    accounts: 'Manage user accounts',
    assignRoles: 'Assign roles',
    policies: 'Manage global policies',
  } satisfies Record<Permission, string>,
}

const fr: typeof en = {
  link: 'Rôles et permissions',
  title: 'Rôles et permissions.',
  proposal:
    'Cette proposition reprend les trois rôles du prototype de bureau. Les règles d’accès restent à valider.',
  administrator: {
    name: 'Administrateur',
    description:
      'Gère les comptes, les rôles et les règles de l’établissement. Un administrateur peut attribuer le rôle d’opérateur à un technicien.',
  },
  operator: {
    name: 'Opérateur',
    description:
      'Configure les salles et gère les appareils. Si un capteur cesse de transmettre des données, un opérateur peut acquitter l’alerte.',
  },
  viewer: {
    name: 'Lecteur',
    description:
      'Consulte les conditions des salles et règle ses préférences. Un enseignant peut demander à RoomSense de lui recommander une salle calme pour un séminaire.',
  },
  shortAdmin: 'Admin',
  caption: 'Matrice des permissions proposées',
  permission: 'Permissions proposées',
  allowed: 'Autorisé',
  denied: 'Non autorisé',
  personal:
    'Dans le prototype, les lecteurs peuvent acquitter leurs alertes personnelles. Le tableau concerne uniquement les alertes opérationnelles.',
  actions: {
    viewRooms: 'Consulter les salles',
    viewData: 'Consulter les données environnementales',
    preferences: 'Gérer ses préférences',
    recommendations: 'Demander des recommandations',
    alerts: 'Acquitter les alertes opérationnelles',
    configureRooms: 'Configurer les salles',
    devices: 'Gérer les appareils',
    accounts: 'Gérer les comptes utilisateurs',
    assignRoles: 'Attribuer les rôles',
    policies: 'Gérer les règles globales',
  },
}

export const access = { en, fr }
