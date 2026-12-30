import { gsap } from 'gsap'
export function closeStory() {
  const closing = document.querySelector('.closing')
  if (!closing) return
  gsap
    .timeline({
      scrollTrigger: { trigger: closing, start: 'top bottom', end: 'center 56%', scrub: true },
    })
    .addLabel('return')
    .from('.closing .theatre', { scale: 1.24, yPercent: 9, duration: 1, ease: 'none' }, 0)
    .from('.outro h2', { y: 45, opacity: 0, duration: 0.46 }, 0.32)
    .from('.outro .actions', { y: 20, opacity: 0, duration: 0.25 }, 0.66)
}
