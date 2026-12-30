import { gsap } from 'gsap'
import { telemetry } from './telemetry'

export function exploreHardware() {
  const board = document.querySelector<HTMLElement>('.boards')
  if (!board) return
  gsap
    .timeline({
      scrollTrigger: { trigger: board, start: 'top 89%', end: 'bottom 27%', scrub: true },
    })
    .addLabel('inspect')
    .from(
      '.board-art',
      {
        scale: 1.26,
        rotationX: 12,
        yPercent: 9,
        clipPath: 'inset(22% 10% 12% 16%)',
        duration: 0.57,
      },
      0,
    )
    .from('.boards figure', { opacity: 0.32, duration: 0.36 }, 0)
    .fromTo(
      '.wire path:last-child',
      { strokeDashoffset: 0.16 },
      { strokeDashoffset: -0.96, duration: 0.54, ease: 'none' },
      0.46,
    )

  const route = document.querySelector<HTMLElement>('.journey')
  return route ? telemetry(route) : undefined
}
