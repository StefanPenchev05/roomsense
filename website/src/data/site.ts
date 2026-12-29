export const repository = 'https://github.com/StefanPenchev05/roomsense'
export function publication(url: string) {
  const base = new URL(url)
  if (!base.pathname.endsWith('/')) base.pathname += '/'
  if (base.protocol !== 'https:' || base.search || base.hash || base.username || base.password)
    throw Error('Expected an HTTPS site URL without credentials, query or hash')
  return base
}
export const site = publication(
  process.env.SITE_URL || 'https://stefanpenchev05.github.io/roomsense/',
)
