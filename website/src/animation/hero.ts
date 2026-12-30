import { gsap } from 'gsap'
import { discover } from './discovery'
import { revealProduct } from './product'

export function directHero(hero: HTMLElement) {
  hero.classList.add('directed')
  const scene = hero.querySelector<HTMLElement>('.scene')!
  const pan = (event: PointerEvent) => {
    if (event.pointerType === 'mouse' && scrollY < innerHeight)
      scene.style.setProperty(
        '--shift',
        (event.clientX / innerWidth - 0.5) * 0.021 * innerWidth + 'px',
      )
  }
  hero.addEventListener('pointermove', pan)
  const timeline = gsap.timeline({
    defaults: { ease: 'power1.out' },
    scrollTrigger: {
      trigger: hero,
      start: 'top top',
      end: 'bottom bottom',
      scrub: true,
      invalidateOnRefresh: true,
    },
  })
  timeline
    .addLabel('arrive', 0)
    .to('.scene', { scale: 1.16, transformOrigin: '70% 53%', ease: 'none', duration: 0.56 }, 0)
    .to('.field', { xPercent: -9, scale: 1.3, duration: 0.46 }, 0)
    .to('.scroll-cue i', { scaleX: 1, duration: 0.13 }, 0)
    .to('.headline,.scroll-cue', { opacity: 0, y: -74, stagger: 0.01, duration: 0.13 }, 0.045)
    .set('.opening', { pointerEvents: 'none' }, 0.17)
  discover(timeline, hero)
  revealProduct(timeline)
  const position = (progress: number) =>
    hero.offsetTop + progress * (hero.offsetHeight - innerHeight)
  // Keyboard users should see the dashboard as soon as its controls gain focus.
  const focus = (event: FocusEvent) => {
    if (!(event.target instanceof Element)) return
    if (event.target.closest('.opening') && scrollY > position(0.16)) window.scrollTo(0, 0)
    if (event.target.closest('.app-stage') && scrollY < position(0.88))
      window.scrollTo(0, position(0.9))
  }
  hero.addEventListener('focusin', focus)
  return {
    readings: () => position(0.43),
    destroy() {
      hero.removeEventListener('pointermove', pan)
      hero.removeEventListener('focusin', focus)
      scene.style.removeProperty('--shift')
      hero.classList.remove('directed')
    },
  }
}
