import { closeStory } from './closing'
import { exploreHardware } from './hardware'
import { compare } from './comparison'
import { decide } from './decision'
import { transitions } from './transitions'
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
      // Wheel and touch stay native. Run the anchor easing only while it's in use.
      const tick = (seconds: number) => {
        lenis.raf(seconds * 1000)
        if (lenis.isScrolling !== 'smooth') gsap.ticker.remove(tick)
      }
      const hero = document.querySelector<HTMLElement>('.hero')
      const opening = hero && directHero(hero)

      const pair = document.querySelector<HTMLElement>('#comparison')
      const resetPair = pair && compare(pair)
      const sequence = document.querySelector<HTMLElement>('.sequence')
      const resetDecision = sequence && decide(sequence)
      const resetHardware = exploreHardware()
      transitions()
      closeStory()
      const roster = document.querySelector<HTMLElement>('.roster')
      const resetPeople = roster && trackPeople(roster)
      function go(target: HTMLElement, immediate = false) {
        const top =
          target.id === 'readings' && opening
            ? opening.readings()
            : target.getBoundingClientRect().top + scrollY - 80
        if (!immediate) lenis.raf(gsap.ticker.time * 1000)
        lenis.scrollTo(top, { duration: 0.86, immediate })
        if (!immediate) gsap.ticker.add(tick)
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
      document.addEventListener('roomsense:locale', refresh)
      resize.observe(main)
      document.fonts.ready.then(refresh)
      refresh()
      const target = document.getElementById(location.hash.slice(1))
      if (target && document.activeElement === target) go(target, true)
      return () => {
        active = false
        document.removeEventListener('roomsense:locale', refresh)
        resize.disconnect()
        resetPeople?.()
        opening?.destroy()
        resetHardware?.()
        resetPair?.()
        resetDecision?.()
        document.removeEventListener('roomsense:jump', jump)
        gsap.ticker.remove(tick)
        lenis.destroy()
      }
    },
  )
  return () => media.revert()
}
