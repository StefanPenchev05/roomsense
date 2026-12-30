export function revealProduct(tl: gsap.core.Timeline) {
  tl.addLabel('assemble', 0.56)
    .from('.app-stage h2', { opacity: 0, y: 38, duration: 0.14 }, 'assemble')
    .from(
      '.app-stage .desktop',
      {
        rotationX: 23,
        scale: 0.76,
        yPercent: 19,
        opacity: 0,
        transformOrigin: 'center bottom',
        duration: 0.16,
      },
      'assemble',
    )
    .fromTo(
      '.app-stage .tile',
      { scale: 0.92 },
      { opacity: 1, scale: 1, stagger: 0.009, duration: 0.07 },
      0.67,
    )
    .from('.app-stage .lower', { y: 50, opacity: 0, duration: 0.11 }, 0.72)
    .from('.app-stage .plot', { clipPath: 'inset(0 100% 0 0)', duration: 0.13 }, 0.75)
    .fromTo(
      '.app-stage .room',
      { x: 32 },
      { x: 0, opacity: 1, stagger: 0.02, duration: 0.07 },
      0.765,
    )
    .set('.app-stage .preview', { pointerEvents: 'auto' }, 0.78)
    .addLabel('explore', 0.9)
    .to('.scene', { opacity: 0, duration: 0.1 }, 'explore')
}
