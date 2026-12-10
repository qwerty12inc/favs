import { useEffect, useMemo, useState } from 'react'
import {
  Catalog, City, Coordinate, Place, cachedCatalog, fetchCatalog, nearestCity, distanceKm,
  categoryTitle, categoryIcon,
} from './catalog'
import { tg, inTelegram, getLocation, startParam, placeIdFromStart, haptic, APP_STORE_LIVE, APP_STORE_URL, openLink } from './tg'
import { useFavorites } from './favorites'
import MapView from './MapView'
import PlaceList from './PlaceList'
import PlaceDetail from './PlaceDetail'
import CityPicker from './CityPicker'

type Tab = 'map' | 'list' | 'saved'
const LAST_CITY = 'favs.city'
/** Google labels that don't help choose a place. */
const HIDDEN_LABELS = new Set(['Accept Credit Cards', 'Wheelchair access'])

export default function App() {
  const [catalog, setCatalog] = useState<Catalog | null>(() => cachedCatalog())
  const [loadError, setLoadError] = useState(false)
  const [cityId, setCityId] = useState<string | null>(() => localStorage.getItem(LAST_CITY))
  const [tab, setTab] = useState<Tab>('map')
  const [category, setCategory] = useState<string | null>(null)
  const [label, setLabel] = useState<string | null>(null)
  const [query, setQuery] = useState('')
  const [openId, setOpenId] = useState<string | null>(null)
  const [pickingCity, setPickingCity] = useState(false)
  const [me, setMe] = useState<Coordinate | null>(null)
  const [locating, setLocating] = useState(false)
  const [locError, setLocError] = useState<string | null>(null)
  const favs = useFavorites()

  // Catalog: cached copy renders at once, fresh one replaces it.
  useEffect(() => {
    fetchCatalog().then(setCatalog).catch(() => setLoadError(true))
  }, [])

  // Deep link t.me/favsappbot?startapp=p_<id> opens a place.
  useEffect(() => {
    if (!catalog || openId) return
    const id = placeIdFromStart(startParam(), catalog.places.map((p) => p.id))
    if (id) {
      const p = catalog.places.find((x) => x.id === id)!
      setCityId(p.city)
      setOpenId(id)
    }
    // run once per catalog load
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [catalog?.version])

  const city: City | undefined = useMemo(() => {
    if (!catalog) return undefined
    return (
      catalog.cities.find((c) => c.id === cityId) ??
      catalog.cities.find((c) => c.id === 'paris') ??
      catalog.cities[0]
    )
  }, [catalog, cityId])

  useEffect(() => {
    if (city) localStorage.setItem(LAST_CITY, city.id)
    setCategory(null)
    setLabel(null)
  }, [city?.id])

  const locate = (switchCity: boolean) => {
    setLocating(true)
    setLocError(null)
    getLocation()
      .then((loc) => {
        setMe(loc)
        if (switchCity && catalog) {
          const near = nearestCity(catalog.cities, loc)
          if (near) setCityId(near.id)
          else setLocError("We don't have your city yet")
        }
      })
      .catch(() => setLocError('Location is off. Allow it to see places near you.'))
      .finally(() => setLocating(false))
  }

  // First launch with no saved city: try to open the user's city.
  useEffect(() => {
    if (catalog && !localStorage.getItem(LAST_CITY + '.asked')) {
      localStorage.setItem(LAST_CITY + '.asked', '1')
      locate(true)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [!!catalog])

  const cityPlaces = useMemo(
    () => (catalog && city ? catalog.places.filter((p) => p.city === city.id) : []),
    [catalog, city],
  )

  const categories = useMemo(() => {
    const present = new Set(cityPlaces.map((p) => p.category.toLowerCase()))
    return ['food', 'drinks', 'stay', 'culture'].filter((c) => present.has(c)).concat(
      [...present].filter((c) => !['food', 'drinks', 'stay', 'culture'].includes(c)),
    )
  }, [cityPlaces])

  const labels = useMemo(() => {
    const counts = new Map<string, number>()
    for (const p of cityPlaces) {
      if (category && p.category.toLowerCase() !== category) continue
      for (const l of p.labels ?? []) if (!HIDDEN_LABELS.has(l)) counts.set(l, (counts.get(l) ?? 0) + 1)
    }
    return [...counts.entries()].filter(([, n]) => n >= 2).sort((a, b) => b[1] - a[1]).map(([l]) => l).slice(0, 30)
  }, [cityPlaces, category])

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase()
    let list = cityPlaces.filter(
      (p) =>
        (!category || p.category.toLowerCase() === category) &&
        (!label || p.labels?.includes(label)) &&
        (!q ||
          p.name.toLowerCase().includes(q) ||
          p.kind?.toLowerCase().replace(/_/g, ' ').includes(q) ||
          p.cuisines?.some((c) => c.toLowerCase().includes(q)) ||
          p.labels?.some((l) => l.toLowerCase().includes(q))),
    )
    if (me) list = [...list].sort((a, b) => distanceKm(me, a.coordinates) - distanceKm(me, b.coordinates))
    else list = [...list].sort((a, b) => (b.photos?.length ? 1 : 0) - (a.photos?.length ? 1 : 0) || a.name.localeCompare(b.name))
    return list
  }, [cityPlaces, category, label, query, me])

  const saved = useMemo(() => {
    if (!catalog) return []
    const byId = new Map(catalog.places.map((p) => [p.id, p]))
    return favs.ids.map((id) => byId.get(id)).filter(Boolean) as Place[]
  }, [catalog, favs.ids])

  const openPlace = catalog?.places.find((p) => p.id === openId)

  // Telegram back button closes overlays.
  useEffect(() => {
    if (!tg || !inTelegram) return
    const back = tg.BackButton
    const onBack = () => {
      if (openId) setOpenId(null)
      else if (pickingCity) setPickingCity(false)
    }
    if (openId || pickingCity) back.show()
    else back.hide()
    back.onClick(onBack)
    return () => { back.offClick(onBack) }
  }, [openId, pickingCity])

  if (!catalog) {
    return (
      <div className="splash">
        <div className="logo">favs</div>
        {loadError ? (
          <>
            <p>Couldn't load places. Check your connection.</p>
            <button className="btn" onClick={() => location.reload()}>Try again</button>
          </>
        ) : (
          <div className="spinner" />
        )}
      </div>
    )
  }

  return (
    <div className="app">
      <header className="top">
        <div className="top-row">
          <button className="city-btn" onClick={() => { haptic('select'); setPickingCity(true) }}>
            {city?.name ?? 'Choose city'} <span className="chev">▾</span>
          </button>
          <div className="tabs">
            {(['map', 'list', 'saved'] as Tab[]).map((t) => (
              <button key={t} className={tab === t ? 'on' : ''} onClick={() => { haptic('select'); setTab(t) }}>
                {t === 'map' ? 'Map' : t === 'list' ? 'List' : `Saved${favs.ids.length ? ` ${favs.ids.length}` : ''}`}
              </button>
            ))}
          </div>
        </div>
        {tab !== 'saved' && (
          <>
            <input
              className="search"
              type="search"
              placeholder={`Search in ${city?.name ?? 'city'}: coffee, wine bar, brunch…`}
              value={query}
              onChange={(e) => setQuery(e.target.value)}
            />
            <div className="chips">
              {categories.length > 1 &&
                categories.map((c) => (
                  <button
                    key={c}
                    className={`chip ${category === c ? 'on' : ''}`}
                    onClick={() => { haptic('select'); setCategory(category === c ? null : c); setLabel(null) }}
                  >
                    {categoryIcon(c)} {categoryTitle(c)}
                  </button>
                ))}
              {labels.map((l) => (
                <button key={l} className={`chip ${label === l ? 'on' : ''}`} onClick={() => { haptic('select'); setLabel(label === l ? null : l) }}>
                  {l}
                </button>
              ))}
            </div>
          </>
        )}
      </header>

      <main className="body">
        {tab === 'map' && city && (
          <MapView
            city={city}
            places={filtered}
            me={me}
            locating={locating}
            onLocate={() => locate(false)}
            onOpen={setOpenId}
            isSaved={favs.has}
          />
        )}
        {tab === 'list' && (
          <PlaceList places={filtered} me={me} onOpen={setOpenId} isSaved={favs.has}
            empty={query || label || category ? 'Nothing matches. Try another filter.' : 'No places here yet.'} />
        )}
        {tab === 'saved' && (
          <PlaceList places={saved} me={me} onOpen={setOpenId} isSaved={favs.has} showCity cities={catalog.cities}
            empty="Tap ♡ on a place to save it. Saved places sync across your Telegram devices." />
        )}
        {locError && (
          <div className="toast" onClick={() => setLocError(null)}>{locError}</div>
        )}
      </main>

      {APP_STORE_LIVE && tab !== 'map' && (
        <button className="appstore" onClick={() => openLink(APP_STORE_URL)}>
          Get Favs for iPhone
        </button>
      )}

      {pickingCity && (
        <CityPicker
          cities={catalog.cities}
          places={catalog.places}
          current={city?.id}
          me={me}
          locating={locating}
          onNearMe={() => { locate(true); setPickingCity(false) }}
          onPick={(id) => { setCityId(id); setPickingCity(false); setQuery('') }}
          onClose={() => setPickingCity(false)}
        />
      )}

      {openPlace && (
        <PlaceDetail
          place={openPlace}
          me={me}
          saved={favs.has(openPlace.id)}
          onToggleSave={() => { haptic('success'); favs.toggle(openPlace.id) }}
          onClose={() => setOpenId(null)}
        />
      )}
    </div>
  )
}
