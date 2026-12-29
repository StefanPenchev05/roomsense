import { gsap } from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'
import Lenis from 'lenis'
import 'lenis/dist/lenis.css'

gsap.registerPlugin(ScrollTrigger)

function trackPeople(roster: HTMLElement) {
  if (!('IntersectionObserver' in window)) return
  const people = Array.from(roster.querySelectorAll('.person'))
  const chapters = Array.from(roster.querySelectorAll('.person-copy'))
  const buttons = roster.querySelectorAll('.team-dial button')
  let active = -1
  // Read the chapter at the dial, even when a fast jump skips several chapters.
  const sync = () => {
    const midpoint = window.innerHeight * 0.54
    const next = chapters.findIndex((chapter) => chapter.getBoundingClientRect().bottom > midpoint)
    const index = next === -1 ? chapters.length - 1 : next
    if (active === index) return
    people[active]?.classList.remove('current')
    buttons[active]?.removeAttribute('aria-current')
    active = index
    people[active].classList.add('current')
    buttons[active].setAttribute('aria-current', 'step')
    roster.style.setProperty('--step', String((index + 1) / people.length))
  }
  roster.classList.add('tracking')
  sync()
  // Content above the story can grow when a demo opens its data table.
  const visibility = new IntersectionObserver(([entry]) => {
    if (entry.isIntersecting) {
      sync()
      window.addEventListener('scroll', sync, { passive: true })
    } else window.removeEventListener('scroll', sync)
  })
  visibility.observe(roster)
  window.addEventListener('resize', sync)
  return () => {
    visibility.disconnect()
    window.removeEventListener('scroll', sync)
    window.removeEventListener('resize', sync)
    roster.classList.remove('tracking')
    roster.style.removeProperty('--step')
    people[active].classList.remove('current')
    buttons[active].removeAttribute('aria-current')
  }
}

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
      const roster = document.querySelector<HTMLElement>('.roster')
      const resetPeople = roster && trackPeople(roster)
      return () => {
        resetPeople?.()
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
