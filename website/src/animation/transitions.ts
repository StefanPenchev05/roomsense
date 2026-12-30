import { gsap } from 'gsap'
export function transitions() {
  document.querySelectorAll('.reveal-mask,.room-photos').forEach((el) => {
    gsap.from(el, {
      clipPath: 'inset(8% 12% 8% 12% round 36px)',
      ease: 'power1.out',
      scrollTrigger: { trigger: el, start: 'top 95%', end: 'top 20%', scrub: true },
    })
  })
  document.querySelectorAll('.demo-section').forEach((el) => {
    gsap.from(el.querySelector('.demo-slot'), {
      y: 44,
      scale: 0.97,
      transformOrigin: 'center top',
      scrollTrigger: { trigger: el, start: 'top 92%', end: 'top 34%', scrub: true },
    })
  })
}
