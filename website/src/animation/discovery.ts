// Layout offsets ignore the 3D entrance transform, including during a resize.
function offset(element: HTMLElement, axis: 'offsetLeft' | 'offsetTop') {
  let total = 0
  for (
    let node: HTMLElement | null = element;
    node && !node.classList.contains('hero-take');
    node = node.offsetParent as HTMLElement | null
  )
    total += node[axis]
  return total
}
export function discover(tl: gsap.core.Timeline, hero: HTMLElement) {
  const tiles = hero.querySelectorAll<HTMLElement>('.tile')
  const markers = hero.querySelectorAll<HTMLElement>('.anchor-point')
  tl.addLabel('measure', 0.16)
    .from('.reading-title', { opacity: 0, y: 26, duration: 0.12 }, 'measure')
    .fromTo(markers, { y: 34 }, { opacity: 1, y: 0, stagger: 0.046, duration: 0.105 }, 'measure')
    .from('.beam', { scaleY: 0, transformOrigin: 'top', duration: 0.08, stagger: 0.046 }, 0.22)
    .addLabel('organise', 0.47)
    .to('.beam', { scaleY: 0, duration: 0.08 }, 'organise')
    .to('.reading-title', { opacity: 0, y: -30, duration: 0.12 }, 'organise')
    .to('.field', { scaleY: 0.1, yPercent: -20, opacity: 0, duration: 0.22 }, 'organise')
    .to('.opening', { opacity: 0.09, duration: 0.23 }, 'organise')
  markers.forEach((point, i) => {
    const tile = tiles[i]
    tl.to(
      point,
      {
        x: () =>
          offset(tile, 'offsetLeft') -
          point.offsetLeft +
          (tile.offsetWidth - point.offsetWidth) / 2,
        y: () =>
          offset(tile, 'offsetTop') -
          point.offsetTop +
          (tile.offsetHeight - point.offsetHeight) / 2,
        scale: () => Math.min(0.88, tile.offsetWidth / point.offsetWidth),
        duration: 0.21,
        ease: 'power2.inOut',
      },
      'organise',
    )
  })
  tl.to(markers, { opacity: 0, duration: 0.065, stagger: 0.009 }, 0.68)
}
