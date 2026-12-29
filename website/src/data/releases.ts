export type Installer = {
  platform: 'macOS' | 'Windows' | 'Linux'
  architecture: 'arm64' | 'x64' | 'universal' | 'x86'
  url: string
  size: string
  requirements: string
  sha256?: string
}
export type Release = { version: string; date: string; notes: string; installers: Installer[] }
export type Catalogue = { available: boolean; releases: Release[] }

// Newest first. Publish only verified public assets.
const catalogue: Catalogue = { available: false, releases: [] }
export function published({ available, releases }: Catalogue) {
  if (!available) return []
  return releases
    .filter((r) => r.installers.length)
    .map((release) => {
      const keys = new Set<string>()
      if (!release.version || !Number.isFinite(Date.parse(release.date)) || !release.notes)
        throw Error('Missing release metadata')
      for (const file of release.installers) {
        const url = new URL(file.url)
        const id = file.platform + file.architecture
        if (
          keys.has(id) ||
          url.protocol !== 'https:' ||
          url.username ||
          url.password ||
          url.search ||
          url.hash ||
          url.pathname === '/' ||
          !file.requirements ||
          !file.size ||
          (file.sha256 !== undefined && !/^[a-f0-9]{64}$/i.test(file.sha256))
        )
          throw Error('Invalid public installer for ' + id)
        keys.add(id)
      }
      return release
    })
}
export const releases = published(catalogue)
export const available = releases.length > 0
