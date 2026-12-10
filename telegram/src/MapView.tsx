import { useEffect, useRef, useState } from 'react'
import L from 'leaflet'
import 'leaflet.markercluster'
import { City, Coordinate, Place, categoryIcon, kindTitle, todayHours, distanceKm, formatDistance } from './catalog'
import { haptic } from './tg'

interface Props {
  city: City
  places: Place[]
  me: Coordinate | null
  locating: boolean
  onLocate: () => void
  onOpen: (id: string) => void
  isSaved: (id: string) => boolean
}

// OpenStreetMap standard tiles: free with attribution for light use (tile usage policy).
// If traffic grows, switch to a hosted provider (e.g. MapTiler / Stadia) with a key.
const TILES = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'
const ATTRIB = '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'

function pinIcon(p: Place, saved: boolean, selected: boolean) {
  return L.divIcon({
    className: '',
    html: `<div class="pin ${saved ? 'saved' : ''} ${selected ? 'sel' : ''}">${categoryIcon(p.category)}</div>`,
    iconSize: [34, 34],
    iconAnchor: [17, 17],
  })
}

export default function MapView({ city, places, me, locating, onLocate, onOpen, isSaved }: Props) {
  const el = useRef<HTMLDivElement>(null)
  const map = useRef<L.Map>()
  const cluster = useRef<L.MarkerClusterGroup>()
  const meMarker = useRef<L.CircleMarker>()
  const [selected, setSelected] = useState<Place | null>(null)

  useEffect(() => {
    if (!el.current || map.current) return
    const m = L.map(el.current, { zoomControl: false, attributionControl: true }).setView(
      [city.center.latitude, city.center.longitude],
      13,
    )
    L.tileLayer(TILES, { attribution: ATTRIB, maxZoom: 19 }).addTo(m)
    m.attributionControl.setPrefix(false)
    cluster.current = L.markerClusterGroup({
      showCoverageOnHover: false,
      maxClusterRadius: 45,
      spiderfyOnMaxZoom: true,
      iconCreateFunction: (c) =>
        L.divIcon({ className: '', html: `<div class="cluster">${c.getChildCount()}</div>`, iconSize: [38, 38] }),
    }).addTo(m)
    m.on('click', () => setSelected(null))
    map.current = m
    return () => {
      m.remove()
      map.current = undefined
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  // Move to the city when it changes.
  useEffect(() => {
    setSelected(null)
    map.current?.setView([city.center.latitude, city.center.longitude], 13, { animate: false })
  }, [city.id])

  useEffect(() => {
    const c = cluster.current
    if (!c) return
    c.clearLayers()
    c.addLayers(
      places.map((p) =>
        L.marker([p.coordinates.latitude, p.coordinates.longitude], {
          icon: pinIcon(p, isSaved(p.id), selected?.id === p.id),
          title: p.name,
        }).on('click', () => {
          haptic('light')
          setSelected(p)
        }),
      ),
    )
  }, [places, selected, isSaved])

  useEffect(() => {
    const m = map.current
    if (!m || !me) return
    if (!meMarker.current) {
      meMarker.current = L.circleMarker([me.latitude, me.longitude], {
        radius: 8, color: '#fff', weight: 3, fillColor: '#2f80ed', fillOpacity: 1,
      }).addTo(m)
    } else meMarker.current.setLatLng([me.latitude, me.longitude])
  }, [me])

  const centerOnMe = () => {
    haptic('light')
    if (me && distanceKm(me, city.center) < 60) map.current?.setView([me.latitude, me.longitude], 15)
    onLocate()
  }
  // When a fresh location arrives in this city, fly there.
  useEffect(() => {
    if (me && distanceKm(me, city.center) < 60) map.current?.setView([me.latitude, me.longitude], 15)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [me])

  const hours = selected ? todayHours(selected) : undefined

  return (
    <div className="map-wrap">
      <div ref={el} className="map" />
      <button className={`locate ${locating ? 'busy' : ''}`} onClick={centerOnMe} aria-label="My location">
        {locating ? <span className="spinner small" /> : '➤'}
      </button>
      {selected && (
        <button className="preview" onClick={() => onOpen(selected.id)}>
          {selected.photos?.[0] ? <img src={selected.photos[0]} alt="" loading="lazy" /> : <div className="noimg">{categoryIcon(selected.category)}</div>}
          <div className="preview-text">
            <div className="name">{selected.name}</div>
            <div className="sub">
              {[kindTitle(selected), hours, me ? formatDistance(distanceKm(me, selected.coordinates)) : undefined]
                .filter(Boolean)
                .join(' · ')}
            </div>
            {selected.labels?.length > 0 && <div className="sub dim">{selected.labels.slice(0, 3).join(' · ')}</div>}
          </div>
          <span className="go">›</span>
        </button>
      )}
    </div>
  )
}
