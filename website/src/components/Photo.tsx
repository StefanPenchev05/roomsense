import { asset } from './Brand'
export function Photo({ name, alt = '' }: { name: string; alt?: string }) {
  return (
    <img
      loading="lazy"
      decoding="async"
      src={asset(name + '.webp')}
      srcSet={asset(name + '-sm.webp') + ' 680w, ' + asset(name + '.webp') + ' 1280w'}
      sizes="(max-width: 760px) 94vw, 48vw"
      width={1280}
      height={name === 'hardware' ? 801 : 720}
      className="h-full w-full object-cover"
      alt={alt}
    />
  )
}
