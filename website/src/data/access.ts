// For the public comparison only. This proposal grants no application access.
export const roles = ['administrator', 'operator', 'viewer'] as const
type Role = (typeof roles)[number]

export const proposedPermissions = [
  {
    roles,
    actions: ['viewRooms', 'viewData', 'preferences', 'recommendations'],
  },
  {
    roles: ['administrator', 'operator'],
    actions: ['alerts', 'configureRooms', 'devices'],
  },
  {
    roles: ['administrator'],
    actions: ['accounts', 'assignRoles', 'policies'],
  },
] as const satisfies readonly { roles: readonly Role[]; actions: readonly string[] }[]

export type Permission = (typeof proposedPermissions)[number]['actions'][number]
