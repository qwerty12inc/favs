// POST /api/subscribe — stores a newsletter email in the D1 database bound as DB.
// Table: see migrations/0001_subscribers.sql
const EMAIL = /^[^\s@]{1,64}@[^\s@]{1,255}\.[^\s@]{2,}$/;

function reply(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8' },
  });
}

export async function onRequestPost({ request, env }) {
  let email = '', honeypot = '';
  const type = request.headers.get('content-type') || '';
  if (type.includes('application/json')) {
    const body = await request.json().catch(() => ({}));
    email = body.email || ''; honeypot = body.company || '';
  } else {
    const form = await request.formData();
    email = form.get('email') || ''; honeypot = form.get('company') || '';
  }
  email = String(email).trim().toLowerCase();

  if (honeypot) return reply({ ok: true }); // bot: pretend success
  if (!EMAIL.test(email) || email.length > 320) return reply({ error: 'Please enter a valid email.' }, 400);

  const country = request.cf && request.cf.country ? request.cf.country : null;
  await env.DB.prepare(
    'INSERT INTO subscribers (email, created_at, country, source) VALUES (?1, ?2, ?3, ?4) ON CONFLICT(email) DO NOTHING'
  ).bind(email, new Date().toISOString(), country, 'website').run();

  return reply({ ok: true });
}

export function onRequest() {
  return reply({ error: 'Method not allowed' }, 405);
}
