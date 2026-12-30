import { gsap } from 'gsap'
export function compare(section: HTMLElement) {
  section.classList.add('sweeping')
  gsap
    .timeline({
      defaults: { ease: 'none' },
      scrollTrigger: { trigger: section, start: 'top top', end: 'bottom bottom', scrub: true },
    })
    .addLabel('seminar')
    .fromTo(
      '.quiet-side',
      { clipPath: 'inset(0 31% 0 0)' },
      { clipPath: 'inset(0 69% 0 0)', duration: 1 },
      0,
    )
    .fromTo('.room-photos i', { xPercent: 0, x: '19vw' }, { x: '-19vw', duration: 1 }, 0)
    .fromTo('.quiet-side img', { scale: 1.1 }, { scale: 1, duration: 1 }, 0)
    .addLabel('lab', 0.5)
    .to('.room-photos>img', { scale: 1.1, duration: 1 }, 0)
  return () => section.classList.remove('sweeping')
}
