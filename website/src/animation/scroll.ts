import { gsap } from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'
import Lenis from 'lenis'
import 'lenis/dist/lenis.css'

gsap.registerPlugin(ScrollTrigger)
export function start() {
  const media = gsap.matchMedia()
  media.add(
    '(prefers-reduced-motion: no-preference) and (min-width: 900px) and (min-height:660px)',
    () => {
      const lenis = new Lenis({ smoothWheel: false, autoRaf: true })
      const jump = (event: Event) => {
        if (event.target instanceof HTMLElement) {
          event.preventDefault()
          lenis.scrollTo(event.target, { duration: 0.85 })
        }
      }
      document.addEventListener('roomsense:jump', jump)
      const scene = document.querySelector<HTMLElement>('.scene')
      function pan(e: PointerEvent) {
        if (scene && e.pointerType === 'mouse' && window.scrollY < innerHeight)
          scene.style.setProperty('--shift', (e.clientX / innerWidth - 0.5) * 12 + 'px')
      }
      if (scene) window.addEventListener('pointermove', pan)
      if (document.querySelector('.hero')) {
        gsap.from('.desktop', {
          rotationX: 5,
          scale: 0.98,
          transformOrigin: 'center top',
          scrollTrigger: { trigger: '.hero', start: 'top top', end: '45% top', scrub: true },
        })
        gsap.to('.scene img', {
          yPercent: 9,
          ease: 'none',
          scrollTrigger: { trigger: '.hero', start: 'top top', end: 'bottom top', scrub: true },
        })
      }
      document.querySelectorAll('.reveal-mask').forEach((el) => {
        gsap.from(el, {
          clipPath: 'inset(12% 0 10% 0 round 20px)',
          scrollTrigger: { trigger: el, start: 'top 95%', end: 'center 62%', scrub: true },
        })
      })
      const icons = document.querySelectorAll('.signal div')
      const steps = document.querySelectorAll('.step')
      if (steps.length) {
        gsap.fromTo(
          '.signal',
          { '--progress': 0 },
          {
            '--progress': 1,
            ease: 'none',
            scrollTrigger: {
              trigger: steps[0],
              start: 'center center',
              endTrigger: steps[2],
              end: 'center center',
              scrub: true,
              onUpdate: (self) =>
                icons.forEach((icon, i) =>
                  icon.classList.toggle('lit', i === Math.round(self.progress * 2)),
                ),
            },
          },
        )
        icons[0].classList.add('lit')
      }
      return () => {
        icons.forEach((el) => el.classList.remove('lit'))
        document.removeEventListener('roomsense:jump', jump)
        window.removeEventListener('pointermove', pan)
        scene?.style.removeProperty('--shift')
        lenis.destroy()
      }
    },
  )
  return () => media.revert()
}
