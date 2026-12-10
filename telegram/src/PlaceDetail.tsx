import { Coordinate, Place, badgeTitle, categoryIcon, categoryTitle, distanceKm, formatDistance, instagramURL, kindTitle, mapsURL, routeURL, cap } from './catalog'
import { openLink, sharePlace, haptic } from './tg'

interface Props {
  place: Place
  me: Coordinate | null
  saved: boolean
  onToggleSave: () => void
  onClose: () => void
}

export default function PlaceDetail({ place: p, me, saved, onToggleSave, onClose }: Props) {
  const insta = instagramURL(p)
  const today = new Date().toLocaleDateString('en-US', { weekday: 'long' })
  return (
    <div className="detail">
      <div className="photos">
        {p.photos?.length ? (
          p.photos.map((src, i) => <img key={src} src={src} alt={`${p.name} photo ${i + 1}`} loading={i ? 'lazy' : 'eager'} />)
        ) : (
          <div className="noimg big">{categoryIcon(p.category)}</div>
        )}
        <button className="close-btn" onClick={onClose} aria-label="Back">‹</button>
      </div>
      <div className="detail-body">
        <h1>{p.name}</h1>
        <div className="sub">
          {[kindTitle(p) ?? categoryTitle(p.category), p.cuisines?.map(cap).join(', '), p.priceLevel ? '€'.repeat(p.priceLevel) : undefined,
            me ? formatDistance(distanceKm(me, p.coordinates)) : undefined].filter(Boolean).join(' · ')}
        </div>
        {p.badges?.length ? (
          <div className="badges">{p.badges.map((b) => <span key={badgeTitle(b)} className="badge">★ {badgeTitle(b)}</span>)}</div>
        ) : null}

        <div className="actions">
          <button className="btn" onClick={() => { haptic('light'); openLink(routeURL(p)) }}>Route</button>
          <button className={`btn ghost ${saved ? 'on' : ''}`} onClick={onToggleSave}>{saved ? '♥ Saved' : '♡ Save'}</button>
          <button className="btn ghost" onClick={() => sharePlace(p.id, p.name)}>Share</button>
        </div>

        {p.description && <p className="desc">{p.description}</p>}

        {p.labels?.length > 0 && (
          <div className="chips wrap">{p.labels.map((l) => <span key={l} className="chip static">{l}</span>)}</div>
        )}

        <div className="info">
          {p.address && (
            <button className="info-row" onClick={() => openLink(mapsURL(p))}>
              <span>📍</span><span>{p.address}</span>
            </button>
          )}
          {insta && (
            <button className="info-row" onClick={() => openLink(insta)}>
              <span>📷</span><span>Instagram</span>
            </button>
          )}
          {p.website && (
            <button className="info-row" onClick={() => openLink(p.website!)}>
              <span>🌐</span><span>{p.website.replace(/^https?:\/\/(www\.)?/, '').replace(/\/$/, '')}</span>
            </button>
          )}
        </div>

        {p.openingHours?.length ? (
          <div className="hours">
            <h3>Opening hours</h3>
            {p.openingHours.map((l) => {
              const [day, ...rest] = l.split(': ')
              return (
                <div key={l} className={`hours-row ${day === today ? 'today' : ''}`}>
                  <span>{day}</span><span>{rest.join(': ')}</span>
                </div>
              )
            })}
          </div>
        ) : null}
      </div>
    </div>
  )
}
