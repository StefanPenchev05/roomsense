import { asset } from './Brand'

export function Theatre({ opening = false }: { opening?: boolean }) {
  return (
    <picture className="theatre" aria-hidden="true">
      <source media="(max-width:650px)" srcSet={asset('theatre-portrait.webp')} />
      <img
        width="1672"
        height="941"
        alt=""
        src={asset('theatre.webp')}
        srcSet={asset('theatre-sm.webp') + ' 1050w, ' + asset('theatre.webp') + ' 1672w'}
        sizes="100vw"
        fetchPriority={opening ? 'high' : 'auto'}
        loading={opening ? 'eager' : 'lazy'}
      />
    </picture>
  )
}
