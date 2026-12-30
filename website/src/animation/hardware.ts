import { gsap } from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'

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
  if (!route) return
  const stage = route.querySelector<HTMLElement>('.flow-stage')!
  const nodes = route.querySelectorAll('.flow li').length
  let previous = -1
  // Announce chapter boundaries only. React owns the selection and ignores scroll
  // while a visitor is inspecting a specific node.
  function update(trigger: ScrollTrigger) {
    const step = route!.classList.contains('following')
      ? Math.min(nodes - 1, Math.floor(trigger.progress * nodes))
      : 0
    if (step === previous) return
    previous = step
    route!.dispatchEvent(new CustomEvent('roomsense:sample', { detail: step }))
  }
  const fit = () => route.classList.toggle('following', stage.scrollHeight <= innerHeight - 88)
  fit()
  ScrollTrigger.create({
    trigger: route,
    start: 'top 76px',
    end: 'bottom bottom',
    onUpdate: update,
    onRefresh: update,
    onRefreshInit: fit,
  })
  return () => route.classList.remove('following')
}
