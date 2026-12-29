export const rooms = [
  { name: 'Lab 204', fit: [100, 80, 74, 63], block: null },
  { name: 'Studio', fit: [68, 74, 100, 95], block: null },
  { name: 'Forum', fit: [84, 100, 82, 76], block: null },
  { name: 'Lab 102', fit: [98, 100, 95, 97], block: 'capacity' },
  { name: 'Studio B', fit: null, block: 'critical' },
  { name: 'Forum B', fit: null, block: 'stale' },
] as const
export const defaults = [8, 2, 3, 2]
export function rank(values: number[]) {
  if (values.length !== 4 || values.some((v) => !Number.isInteger(v) || v < 1 || v > 10))
    throw Error('Importance must be between 1 and 10')
  const total = values.reduce((a, b) => a + b)
  const weights = values.map((v) => v / total)
  const ranked = rooms
    .filter((room) => room.block === null)
    .map((room) => ({ ...room, score: room.fit.reduce((sum, v, i) => sum + v * weights[i], 0) }))
    .sort((a, b) => b.score - a.score)
  return { ranked, weights }
}
// Synthetic half-hour CO₂ readings. Two scheduled sessions with a break at noon.
export function history(hours: number) {
  return Array.from({ length: hours * 2 + 1 }, (_, i) => {
    const h = 16 - hours + i / 2
    const bell = (mid: number) => Math.exp(-((h - mid) ** 2) / 2.4)
    const time = String(Math.floor(h + 24) % 24).padStart(2, '0') + (i % 2 ? ':30' : ':00')
    return {
      time,
      lab: Math.round(445 + 400 * bell(10) + 608 * bell(14) + 22 * Math.sin(6 * h)),
      studio: Math.round(430 + 292 * bell(9) + 370 * bell(14.5) + 18 * Math.cos(4 * h)),
    }
  })
}
