import { asset } from './Brand'
export function Photo({ name, alt = '' }: { name: string; alt?: string }) {
  const sensor = name === 'sensor'
  const width = sensor ? 1360 : 1280
  const small = sensor ? 720 : 680
  return (
    <img
      loading="lazy"
      decoding="async"
      src={asset(name + '.webp')}
      srcSet={
        asset(name + '-sm.webp') + ' ' + small + 'w, ' + asset(name + '.webp') + ' ' + width + 'w'
      }
      sizes={sensor ? '(max-width: 1360px) 94vw, 1280px' : '(max-width: 760px) 94vw, 48vw'}
      width={width}
      height={sensor ? 766 : name === 'hardware' ? 801 : 720}
      className="h-full w-full object-cover"
      alt={alt}
    />
  )
}
