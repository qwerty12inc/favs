import { City, Coordinate, Place, categoryIcon, distanceKm, formatDistance, kindTitle, todayHours } from './catalog'

interface Props {
  places: Place[]
  me: Coordinate | null
  onOpen: (id: string) => void
  isSaved: (id: string) => boolean
  empty: string
  showCity?: boolean
  cities?: City[]
}

const PAGE = 80

import { useState, useEffect } from 'react'

export default function PlaceList({ places, me, onOpen, isSaved, empty, showCity, cities }: Props) {
  const [limit, setLimit] = useState(PAGE)
  useEffect(() => setLimit(PAGE), [places])
  if (places.length === 0) return <div className="empty">{empty}</div>
  const cityName = (id: string) => cities?.find((c) => c.id === id)?.name ?? id
  return (
    <div className="list">
      {places.slice(0, limit).map((p) => (
        <button key={p.id} className="row" onClick={() => onOpen(p.id)}>
          {p.photos?.[0] ? (
            <img src={p.photos[0]} alt="" loading="lazy" />
          ) : (
            <div className="noimg">{categoryIcon(p.category)}</div>
          )}
          <div className="row-text">
            <div className="name">
              {p.name} {isSaved(p.id) && <span className="heart">♥</span>}
            </div>
            <div className="sub">
              {[showCity ? cityName(p.city) : undefined, kindTitle(p), todayHours(p)].filter(Boolean).join(' · ')}
            </div>
            {p.badges?.length ? <div className="sub badge-line">★ {p.badges.map((b) => b.source).join(', ')}</div> : null}
          </div>
          {me && <div className="dist">{formatDistance(distanceKm(me, p.coordinates))}</div>}
        </button>
      ))}
      {places.length > limit && (
        <button className="btn ghost more" onClick={() => setLimit(limit + PAGE)}>
          Show more ({places.length - limit})
        </button>
      )}
    </div>
  )
}
