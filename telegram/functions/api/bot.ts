// Cloudflare Pages Function: POST /api/bot — Telegram webhook for @favsappbot.
// Env (Pages → Settings → Variables and secrets):
//   BOT_TOKEN       secret, from BotFather
//   WEBHOOK_SECRET  secret, any random string; also passed as secret_token to setWebhook
//   APP_URL         optional, mini app URL (default: this site's origin)
// Register once:
//   https://api.telegram.org/bot<BOT_TOKEN>/setWebhook?url=<APP_URL>/api/bot&secret_token=<WEBHOOK_SECRET>&allowed_updates=["message"]
interface Env { BOT_TOKEN: string; WEBHOOK_SECRET: string; APP_URL?: string }

const WELCOME =
  'Favs — specialty coffee, wine bars, restaurants and places to stay in 24 European cities, picked by locals.\n\n' +
  'Open the map to see what is near you, filter by what you like, and save places for your trip.'

export const onRequestPost = async ({ request, env }: { request: Request; env: Env }) => {
  if (request.headers.get('X-Telegram-Bot-Api-Secret-Token') !== env.WEBHOOK_SECRET) {
    return new Response('forbidden', { status: 403 })
  }
  const update = (await request.json().catch(() => null)) as any
  const msg = update?.message
  if (!msg?.chat?.id) return new Response('ok')

  const appUrl = env.APP_URL || new URL(request.url).origin
  const text: string = msg.text ?? ''
  // "/start p_<id>" from a shared link opens that place.
  const param = text.startsWith('/start ') ? text.slice(7).trim() : ''
  const url = param ? `${appUrl}/?startapp=${encodeURIComponent(param)}` : appUrl

  await fetch(`https://api.telegram.org/bot${env.BOT_TOKEN}/sendMessage`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      chat_id: msg.chat.id,
      text: text.startsWith('/start') || text.startsWith('/help') ? WELCOME : 'Open Favs to find places nearby 👇',
      reply_markup: { inline_keyboard: [[{ text: 'Open Favs', web_app: { url } }]] },
    }),
  })
  return new Response('ok')
}
