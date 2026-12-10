import type { WebApp } from 'telegram-web-app'
/** Thin wrapper over window.Telegram.WebApp that also works in a normal browser. */
export const tg: WebApp | undefined =
  typeof window !== 'undefined' && window.Telegram?.WebApp?.initData !== undefined ? window.Telegram.WebApp : undefined

export const inTelegram = !!tg && !!tg.initData

export const BOT_USERNAME = 'favsappbot'
/** Short name of the Main Mini App (BotFather → Bot Settings → Configure Mini App). t.me/favsappbot?startapp=... opens it. */
export const APP_STORE_URL = 'https://apps.apple.com/app/id6479067740'
/** Flip to true once the iOS app is live in the App Store. */
export const APP_STORE_LIVE = false

export function openLink(url: string) {
  if (tg && inTelegram) tg.openLink(url)
  else window.open(url, '_blank', 'noopener')
}

export function haptic(kind: 'light' | 'select' | 'success' = 'light') {
  if (!tg?.HapticFeedback || !inTelegram) return
  if (kind === 'select') tg.HapticFeedback.selectionChanged()
  else if (kind === 'success') tg.HapticFeedback.notificationOccurred('success')
  else tg.HapticFeedback.impactOccurred('light')
}

export function startParam(): string | undefined {
  const fromTg = tg?.initDataUnsafe?.start_param
  if (fromTg) return fromTg
  const u = new URL(window.location.href)
  return u.searchParams.get('tgWebAppStartParam') ?? u.searchParams.get('startapp') ?? undefined
}

export function placeLink(id: string) {
  return `https://t.me/${BOT_USERNAME}?startapp=p_${id.replace(/-/g, '')}`
}

/** start_param allows only [A-Za-z0-9_-], up to 64 chars; place ids are UUIDs, we drop dashes. */
export function placeIdFromStart(param: string | undefined, ids: string[]): string | undefined {
  if (!param?.startsWith('p_')) return undefined
  const key = param.slice(2).toLowerCase()
  return ids.find((id) => id.replace(/-/g, '').toLowerCase() === key)
}

export function sharePlace(id: string, name: string) {
  const link = placeLink(id)
  const url = `https://t.me/share/url?url=${encodeURIComponent(link)}&text=${encodeURIComponent(name + ' — on Favs')}`
  if (tg && inTelegram) tg.openTelegramLink(url)
  else if (navigator.share) navigator.share({ title: name, url: link }).catch(() => {})
  else window.open(url, '_blank', 'noopener')
}

/** User location: Telegram LocationManager (Bot API 8.0+) when present, else browser geolocation. */
export function getLocation(): Promise<{ latitude: number; longitude: number }> {
  const lm = (tg as any)?.LocationManager
  if (inTelegram && lm && tg!.isVersionAtLeast?.('8.0')) {
    return new Promise((resolve, reject) => {
      const ask = () =>
        lm.getLocation((loc: any) => {
          if (loc) resolve({ latitude: loc.latitude, longitude: loc.longitude })
          else if (lm.isAccessRequested && !lm.isAccessGranted) {
            reject(new Error('denied'))
          } else reject(new Error('unavailable'))
        })
      if (lm.isInited) ask()
      else lm.init(() => (lm.isLocationAvailable ? ask() : browserLocation().then(resolve, reject)))
    })
  }
  return browserLocation()
}

function browserLocation(): Promise<{ latitude: number; longitude: number }> {
  return new Promise((resolve, reject) => {
    if (!navigator.geolocation) return reject(new Error('unavailable'))
    navigator.geolocation.getCurrentPosition(
      (p) => resolve({ latitude: p.coords.latitude, longitude: p.coords.longitude }),
      (e) => reject(e),
      { enableHighAccuracy: false, timeout: 10000, maximumAge: 300000 },
    )
  })
}

export function openLocationSettings() {
  const lm = (tg as any)?.LocationManager
  if (lm?.openSettings) lm.openSettings()
}
