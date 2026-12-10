import { useCallback, useEffect, useState } from 'react'
import { tg, inTelegram } from './tg'

/**
 * Saved places live in Telegram CloudStorage (synced across the user's devices, no login).
 * A value holds up to 4096 chars, so ids are split over keys "fav0", "fav1", ...
 * Outside Telegram we fall back to localStorage.
 */
const CHUNK = 100 // 100 × 37 chars < 4096
const LOCAL = 'favs.saved'

function cloud() {
  return inTelegram && tg?.CloudStorage && tg.isVersionAtLeast('6.9') ? tg.CloudStorage : undefined
}

async function load(): Promise<string[]> {
  const cs = cloud()
  if (!cs) return JSON.parse(localStorage.getItem(LOCAL) ?? '[]')
  return new Promise((resolve) => {
    cs.getKeys((err: unknown, keys: string[] | null) => {
      const favKeys = (keys ?? []).filter((k: string) => /^fav\d+$/.test(k)).sort()
      if (err || favKeys.length === 0) return resolve(JSON.parse(localStorage.getItem(LOCAL) ?? '[]'))
      cs.getItems(favKeys, (err2: unknown, values: Record<string, string> | null) => {
        if (err2 || !values) return resolve([])
        resolve(favKeys.flatMap((k: string) => (values[k] ? values[k].split(',') : [])).filter(Boolean))
      })
    })
  })
}

function save(ids: string[]) {
  localStorage.setItem(LOCAL, JSON.stringify(ids))
  const cs = cloud()
  if (!cs) return
  const chunks: string[] = []
  for (let i = 0; i < ids.length; i += CHUNK) chunks.push(ids.slice(i, i + CHUNK).join(','))
  cs.getKeys((_e: unknown, keys: string[] | null) => {
    const stale = (keys ?? []).filter((k: string) => /^fav\d+$/.test(k) && Number(k.slice(3)) >= chunks.length)
    if (stale.length) cs.removeItems(stale)
    chunks.forEach((v, i) => cs.setItem(`fav${i}`, v))
  })
}

export function useFavorites() {
  const [ids, setIds] = useState<string[]>([])
  useEffect(() => {
    load().then(setIds)
  }, [])
  const toggle = useCallback((id: string) => {
    setIds((cur) => {
      const next = cur.includes(id) ? cur.filter((x) => x !== id) : [id, ...cur]
      save(next)
      return next
    })
  }, [])
  return { ids, has: (id: string) => ids.includes(id), toggle }
}
