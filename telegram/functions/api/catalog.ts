// Cloudflare Pages Function: GET /api/catalog
// Proxies the published Favs catalog from Firebase Storage (the bucket sends no CORS headers)
// and caches it at the edge for 10 minutes.
const CATALOG =
  'https://firebasestorage.googleapis.com/v0/b/favs-85f44.appspot.com/o/catalog%2Fcatalog.json?alt=media'

export const onRequestGet = async () => {
  const upstream = await fetch(CATALOG, { cf: { cacheTtl: 600, cacheEverything: true } } as RequestInit)
  if (!upstream.ok) {
    return new Response(JSON.stringify({ error: 'catalog unavailable' }), {
      status: 502,
      headers: { 'content-type': 'application/json' },
    })
  }
  return new Response(upstream.body, {
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'public, max-age=300, stale-while-revalidate=3600',
    },
  })
}
