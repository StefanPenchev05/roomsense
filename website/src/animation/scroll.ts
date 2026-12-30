import { gsap } from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'
import Lenis from 'lenis'
import 'lenis/dist/lenis.css'
import { directHero } from './hero'
import { trackPeople } from './team'

gsap.registerPlugin(ScrollTrigger)
export function start() {
  const media = gsap.matchMedia()
  media.add(
    '(prefers-reduced-motion: no-preference) and (min-width: 900px) and (min-height:660px)',
    () => {
      const lenis = new Lenis({ smoothWheel: false, autoRaf: false })
      const tick = (seconds: number) => lenis.raf(seconds * 1000)
      gsap.ticker.add(tick)
      const hero = document.querySelector<HTMLElement>('.hero')
      const opening = hero && directHero(hero)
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
      const roster = document.querySelector<HTMLElement>('.roster')
      const resetPeople = roster && trackPeople(roster)
      function go(target: HTMLElement, immediate = false) {
        const top =
          target.id === 'readings' && opening
            ? opening.readings()
            : target.getBoundingClientRect().top + scrollY - 80
        lenis.scrollTo(top, { duration: 0.86, immediate })
      }
      const jump = (event: Event) => {
        if (event.target instanceof HTMLElement) {
          event.preventDefault()
          go(event.target)
        }
      }
      document.addEventListener('roomsense:jump', jump)
      let active = true
      const refresh = () => {
        if (!active) return
        lenis.resize()
        ScrollTrigger.refresh()
      }
      const main = document.querySelector('main')!
      let height = main.offsetHeight
      const resize = new ResizeObserver(() => {
        if (height === main.offsetHeight) return
        height = main.offsetHeight
        refresh()
      })
      resize.observe(main)
      document.fonts.ready.then(refresh)
      refresh()
      const target = document.getElementById(location.hash.slice(1))
      if (target && document.activeElement === target) go(target, true)
      return () => {
        active = false
        resize.disconnect()
        resetPeople?.()
        opening?.destroy()
        icons.forEach((el) => el.classList.remove('lit'))
        document.removeEventListener('roomsense:jump', jump)
        gsap.ticker.remove(tick)
        lenis.destroy()
      }
    },
  )
  return () => media.revert()
}
