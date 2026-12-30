import { gsap } from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'

const chapters = [
  'sense',
  'encode',
  'transport',
  'validate',
  'distribute',
  'commit',
  'rank',
  'display',
]

// Each chapter owns one timeline unit. The middle of every unit is a
// readable resting frame, also used for direct selection.
function createFilm(shots: HTMLElement[]) {
  // A paused timeline can be refreshed before later tweens initialise.
  // Keep the finished layers out of the incoming shot during its crossfade.
  gsap.set(
    '.payload, .tunnel ellipse, .slab, .hub, .disk, .history-fill, .commit-point, .qualified, .factor, .terminal .tiles, .recommend',
    { opacity: 0 },
  )
  gsap.set('.history-line', { strokeDasharray: 1, strokeDashoffset: 1 })
  gsap.set('.place i', { scaleX: 0 })
  gsap.set('.terminal .plot', { clipPath: 'inset(0 100% 0 0)' })
  const film = gsap.timeline({ paused: true, defaults: { ease: 'power1.inOut' } })
  shots.forEach((shot, index) => {
    const lens = shot.querySelector('.lens')
    const packets = shot.querySelectorAll('.packet')
    film.addLabel(chapters[index], index)
    if (index === 0) film.set(shot, { opacity: 1 }, 0)
    else film.fromTo(shot, { opacity: 0 }, { opacity: 1, duration: 0.22 }, index - 0.11)
    if (index < shots.length - 1) film.to(shot, { opacity: 0, duration: 0.22 }, index + 0.89)
    film.fromTo(
      lens,
      { scale: index === 0 ? 1 : 0.94, xPercent: index === 0 ? 0 : 4 },
      { scale: index === 0 ? 1.09 : 1, xPercent: 0, duration: 0.57, ease: 'power2.out' },
      index,
    )
    if (packets.length)
      film.fromTo(
        packets,
        { strokeDashoffset: 0.055 },
        { strokeDashoffset: -0.975, stagger: { amount: 0.15 }, duration: 0.72, ease: 'none' },
        index + 0.04,
      )
  })
  film
    .fromTo(
      '.sensing i',
      { scale: 0.25, opacity: 1 },
      { scale: 1.55, opacity: 0, duration: 0.8 },
      'sense',
    )
    .fromTo(
      '.payload',
      { yPercent: 16, rotationY: -28, opacity: 0 },
      { yPercent: 0, rotationY: 0, opacity: 1, duration: 0.35 },
      'encode+=.13',
    )
    .fromTo(
      '.payload code',
      { clipPath: 'inset(0 0 100% 0)' },
      { clipPath: 'inset(0 0 0% 0)', duration: 0.27 },
      'encode+=.29',
    )
    .fromTo(
      '.tunnel ellipse',
      { opacity: 0, scaleY: 0.36, transformOrigin: 'center center' },
      {
        opacity: (i) => 0.15 + Math.sin(i * 0.18) * 0.58,
        scaleY: 1,
        duration: 0.21,
        stagger: 0.018,
      },
      'transport',
    )
    .fromTo('.gate-lock', { scale: 0.65 }, { scale: 1, duration: 0.32 }, 'transport+=.08')
    .fromTo(
      '.slab',
      { y: -45, opacity: 0 },
      { y: 0, opacity: 1, duration: 0.28, stagger: 0.115 },
      'validate',
    )
    .fromTo(
      '.hub',
      { scale: 0.55, opacity: 0 },
      { scale: 1, opacity: 1, duration: 0.27, stagger: 0.12 },
      'distribute',
    )
    .fromTo(
      '.disk',
      { y: -54, opacity: 0 },
      { y: 0, opacity: 1, duration: 0.18, stagger: 0.07 },
      'commit',
    )
    .fromTo(
      '.history-line',
      { strokeDasharray: 1, strokeDashoffset: 1 },
      { strokeDashoffset: 0, duration: 0.38 },
      'commit+=.14',
    )
    .fromTo('.history-fill', { opacity: 0 }, { opacity: 0.24, duration: 0.23 }, 'commit+=.29')
    .fromTo(
      '.commit-point',
      { scale: 0.48, opacity: 0 },
      { scale: 1, opacity: 1, duration: 0.16 },
      'commit+=.44',
    )
    .fromTo('.qualified', { x: -20, opacity: 0 }, { x: 0, opacity: 1, duration: 0.18 }, 'rank')
    .fromTo(
      '.factor',
      { y: 14, opacity: 0 },
      { y: 0, opacity: 1, duration: 0.16, stagger: 0.043 },
      'rank+=.12',
    )
    .fromTo('.place i', { scaleX: 0 }, { scaleX: 1, duration: 0.21, stagger: 0.045 }, 'rank+=.28')
    .fromTo(
      '.terminal',
      { rotationY: -22, rotationX: 10, yPercent: 10 },
      { rotationY: -4, rotationX: 1, yPercent: 0, duration: 0.61 },
      'display',
    )
    .fromTo(
      '.terminal .tiles',
      { opacity: 0, y: 18 },
      { opacity: 1, y: 0, duration: 0.24 },
      'display+=.09',
    )
    .fromTo(
      '.terminal .plot',
      { clipPath: 'inset(0 100% 0 0)' },
      { clipPath: 'inset(0 0% 0 0)', duration: 0.27 },
      'display+=.23',
    )
    .fromTo(
      '.recommend',
      { y: 14, opacity: 0 },
      { y: 0, opacity: 1, duration: 0.17 },
      'display+=.43',
    )
  return film
}

export function telemetry(route: HTMLElement) {
  const stage = route.querySelector<HTMLElement>('.flow-stage')!
  const shots = Array.from(route.querySelectorAll<HTMLElement>('.shot'))
  const film = createFilm(shots)
  const count = shots.length
  let previous = -1
  let inspecting = false
  let play: gsap.core.Tween | undefined

  // Enter the room before the pinned journey begins.
  gsap.set('.sensor-view, .journey .sample strong', { opacity: 0 })
  gsap
    .timeline({
      scrollTrigger: { trigger: route, start: 'top 52%', end: 'top 76px', scrub: true },
    })
    .fromTo(
      '.sensor-view',
      { opacity: 0, scale: 1.34 },
      { opacity: 1, scale: 1.02, ease: 'power1.inOut', duration: 1 },
    )
    .fromTo(
      '.journey .sample strong',
      { opacity: 0, y: 12 },
      { opacity: 1, y: 0, duration: 0.56 },
      0.32,
    )
  function fit() {
    route.classList.toggle('following', stage.scrollHeight <= innerHeight - 88)
  }
  function update(trigger: ScrollTrigger) {
    const progress = route.classList.contains('following') ? trigger.progress : 0
    const time = progress * count
    const index = Math.min(count - 1, Math.floor(time))
    if (!inspecting) film.time(time)
    if (index !== previous) {
      previous = index
      route.dispatchEvent(new CustomEvent('roomsense:sample', { detail: index }))
    }
  }
  fit()
  const track = ScrollTrigger.create({
    trigger: route,
    start: 'top 76px',
    end: 'bottom bottom',
    onUpdate: update,
    onRefresh: update,
    onRefreshInit: fit,
  })
  function inspect(e: Event) {
    const selected = (e as CustomEvent<number | null>).detail
    play?.kill()
    inspecting = selected !== null
    // Jump over intermediate chapters. Resume uses the current scroll position,
    // including any wheel movement while the visitor inspected a stage.
    if (selected === null) update(track)
    else
      play = film.tweenFromTo(selected + 0.14, selected + 0.72, {
        duration: 0.66,
        ease: 'power1.out',
      })
  }
  route.addEventListener('roomsense:inspect', inspect)
  const selected = route.querySelector('.flow button[aria-pressed=true]')
  if (route.querySelector('.resume') && selected) {
    inspecting = true
    film.time(Array.from(route.querySelectorAll('.flow button')).indexOf(selected) + 0.72)
  }
  return () => {
    play?.kill()
    route.classList.remove('following')
    route.removeEventListener('roomsense:inspect', inspect)
  }
}
