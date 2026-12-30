import { gsap } from 'gsap'
export function decide(sequence: HTMLElement) {
  sequence.classList.add('sequenced')
  const chapters = sequence.querySelectorAll('.explain')
  gsap
    .timeline({
      scrollTrigger: {
        trigger: chapters[0],
        start: 'top 53%',
        endTrigger: chapters[2],
        end: 'center 61%',
        scrub: true,
      },
      defaults: { ease: 'power1.inOut' },
    })
    .addLabel('sense')
    .fromTo(
      '.feed path:nth-child(2)',
      { strokeDashoffset: 0 },
      { strokeDashoffset: -0.945, stagger: 0.042, duration: 0.32 },
      0,
    )
    .from('.sensor', { scale: 0.8, opacity: 0.45, duration: 0.17 }, 0.22)
    .addLabel('understand', 0.61)
    .to('.frame-0', { scale: 1.06, opacity: 0, duration: 0.18 }, 'understand')
    .to('.frame-1', { opacity: 1, clipPath: 'inset(0% 0% 0% 0%)', duration: 0.18 }, 'understand')
    .fromTo(
      '.evaluation polyline',
      { strokeDasharray: 1, strokeDashoffset: 1 },
      { strokeDashoffset: 0, duration: 0.23 },
      0.7,
    )
    .from('.evaluation circle', { opacity: 0, duration: 0.05, stagger: 0.017 }, 0.7)
    .from('.checks', { opacity: 0, y: 18, duration: 0.14 }, 0.84)
    .addLabel('decide', 1.18)
    .to('.frame-1', { scale: 0.92, opacity: 0, duration: 0.22 }, 'decide')
    .to('.frame-2', { opacity: 1, clipPath: 'inset(0% 0% 0% 0%)', duration: 0.22 }, 'decide')
    .from('.parts>span', { scaleX: 0, stagger: 0.027, duration: 0.12 }, 1.29)
    .from('.result strong', { opacity: 0, y: 16, duration: 0.15 }, 1.5)
  return () => sequence.classList.remove('sequenced')
}
