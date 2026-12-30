export function trackPeople(roster: HTMLElement) {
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
