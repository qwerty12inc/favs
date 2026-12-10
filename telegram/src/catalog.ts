export interface Coordinate { latitude: number; longitude: number }
export interface Category { name: string; labels: string[] }
export interface City {
  id: string; name: string; country?: string; center: Coordinate; imageURL?: string; categories: Category[]
}
export interface Badge { source: string; value?: string; year?: number | string; via?: string }
export interface Place {
  id: string; name: string; city: string; category: string; labels: string[]
  description?: string; address?: string; coordinates: Coordinate
  website?: string; instagram?: string; googleMapsURL?: string; googlePlaceId?: string
  openingHours?: string[]; photos?: string[]; kind?: string; cuisines?: string[]
  badges?: Badge[]; priceLevel?: number
}
export interface Guide { id: string; title: string; subtitle?: string; city?: string; placeIDs: string[] }
export interface Catalog { version: number; updatedAt?: string; cities: City[]; places: Place[]; guides: Guide[] }

const CACHE_KEY = 'favs.catalog.v1'

/** Cached copy first (instant start), then the fresh one from /api/catalog. */
export function cachedCatalog(): Catalog | null {
  try {
    const raw = localStorage.getItem(CACHE_KEY)
    return raw ? (JSON.parse(raw) as Catalog) : null
  } catch {
    return null
  }
}

export async function fetchCatalog(): Promise<Catalog> {
  const res = await fetch('/api/catalog')
  if (!res.ok) throw new Error(`catalog ${res.status}`)
  const data = (await res.json()) as Catalog
  data.places = (data.places ?? []).filter(
    (p) => p.coordinates && Number.isFinite(p.coordinates.latitude) && Number.isFinite(p.coordinates.longitude),
  )
  try {
    localStorage.setItem(CACHE_KEY, JSON.stringify(data))
  } catch {
    /* quota: fine, just no offline cache */
  }
  return data
}

export const CATEGORY_TITLES: Record<string, string> = {
  food: 'Food & coffee',
  drinks: 'Drinks',
  stay: 'Stay',
  culture: 'Culture',
}
export const CATEGORY_ICONS: Record<string, string> = { food: '☕️', drinks: '🍷', stay: '🛏', culture: '📚' }

export const categoryTitle = (c: string) => CATEGORY_TITLES[c.toLowerCase()] ?? cap(c)
export const categoryIcon = (c: string) => CATEGORY_ICONS[c.toLowerCase()] ?? '📍'

export function cap(s: string) {
  return s ? s.charAt(0).toUpperCase() + s.slice(1) : s
}

/** "coffee_shop" → "Coffee shop"; nothing for "other". */
export function kindTitle(p: Place): string | undefined {
  const k = p.kind?.trim()
  if (!k || k === 'other') return undefined
  return cap(k.replace(/_/g, ' '))
}

export function badgeTitle(b: Badge) {
  return [cap(b.source), b.value, b.year].filter(Boolean).join(' · ')
}

export function instagramURL(p: Place): string | undefined {
  let h = p.instagram?.trim()
  if (!h) return undefined
  if (h.startsWith('http')) return h
  h = h.replace('@', '')
  return `https://instagram.com/${h}`
}

export function mapsURL(p: Place): string {
  if (p.googleMapsURL) return p.googleMapsURL
  const { latitude, longitude } = p.coordinates
  const q = encodeURIComponent(`${p.name} ${p.address ?? ''}`.trim())
  return `https://www.google.com/maps/search/?api=1&query=${q}&query_place_id=${p.googlePlaceId ?? ''}&center=${latitude},${longitude}`
}

export function routeURL(p: Place): string {
  const { latitude, longitude } = p.coordinates
  const pid = p.googlePlaceId ? `&destination_place_id=${p.googlePlaceId}` : ''
  return `https://www.google.com/maps/dir/?api=1&destination=${latitude},${longitude}${pid}`
}

export function distanceKm(a: Coordinate, b: Coordinate) {
  const R = 6371
  const dLat = ((b.latitude - a.latitude) * Math.PI) / 180
  const dLon = ((b.longitude - a.longitude) * Math.PI) / 180
  const la1 = (a.latitude * Math.PI) / 180
  const la2 = (b.latitude * Math.PI) / 180
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(la1) * Math.cos(la2) * Math.sin(dLon / 2) ** 2
  return 2 * R * Math.asin(Math.sqrt(h))
}

export function formatDistance(km: number) {
  if (km < 1) return `${Math.max(50, Math.round((km * 1000) / 50) * 50)} m`
  if (km < 10) return `${km.toFixed(1)} km`
  return `${Math.round(km)} km`
}

/** Nearest city to a point, if within 60 km. */
export function nearestCity(cities: City[], at: Coordinate): City | undefined {
  let best: City | undefined
  let bestD = Infinity
  for (const c of cities) {
    const d = distanceKm(c.center, at)
    if (d < bestD) { bestD = d; best = c }
  }
  return bestD < 60 ? best : undefined
}

/** Today's line from Google-style opening hours ("Monday: 08:00-21:00"). */
export function todayHours(p: Place): string | undefined {
  const day = new Date().toLocaleDateString('en-US', { weekday: 'long' })
  const line = p.openingHours?.find((l) => l.startsWith(day))
  return line?.slice(day.length + 1).trim()
}
