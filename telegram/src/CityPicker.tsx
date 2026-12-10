import { useMemo } from 'react'
import { City, Coordinate, Place, distanceKm } from './catalog'

interface Props {
  cities: City[]
  places: Place[]
  current?: string
  me: Coordinate | null
  locating: boolean
  onNearMe: () => void
  onPick: (id: string) => void
  onClose: () => void
}

export default function CityPicker({ cities, places, current, me, onNearMe, onPick, onClose }: Props) {
  const counts = useMemo(() => {
    const m = new Map<string, number>()
    for (const p of places) m.set(p.city, (m.get(p.city) ?? 0) + 1)
    return m
  }, [places])
  const sorted = useMemo(
    () =>
      [...cities]
        .filter((c) => (counts.get(c.id) ?? 0) > 0)
        .sort((a, b) => (me ? distanceKm(me, a.center) - distanceKm(me, b.center) : a.name.localeCompare(b.name))),
    [cities, counts, me],
  )
  return (
    <div className="sheet-backdrop" onClick={onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <div className="sheet-head">
          <h2>Cities</h2>
          <button className="x" onClick={onClose} aria-label="Close">✕</button>
        </div>
        <button className="row city-row near" onClick={onNearMe}>
          <span>📍 Near me</span>
        </button>
        {sorted.map((c) => (
          <button key={c.id} className={`row city-row ${c.id === current ? 'on' : ''}`} onClick={() => onPick(c.id)}>
            <span>{c.name}</span>
            <span className="dim">{counts.get(c.id)}</span>
          </button>
        ))}
      </div>
    </div>
  )
}
