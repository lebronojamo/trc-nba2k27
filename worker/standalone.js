import app from './index.js';
import { googleIdentity } from './google-auth.js';

export default {
  async fetch(request, env) {
    const path = new URL(request.url).pathname;
    if (!path.startsWith('/api/')) return new Response('Not found', { status: 404 });
    const origin = request.headers.get('Origin');
    const trusted = env.TRC_FRONTEND_ORIGIN;
    if (!trusted || origin !== trusted) return new Response('Origin not allowed', { status: 403 });
    const cors = {
      'Access-Control-Allow-Origin': trusted,
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Authorization, Content-Type',
      'Access-Control-Max-Age': '600',
      'Vary': 'Origin',
      'Cache-Control': 'no-store',
    };
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (!env.TRC_GOOGLE_CLIENT_ID || !env.TRC_COMMISSIONER_EMAIL || !env.DB) {
      return Response.json({ error: 'League access is not configured.' }, { status: 503, headers: cors });
    }
    const identity = await googleIdentity(request.headers.get('Authorization'), env.TRC_GOOGLE_CLIENT_ID, env.TRC_COMMISSIONER_EMAIL.toLowerCase().trim());
    const response = await app.fetch(request, { ...env, TRC_GOOGLE_IDENTITY: identity });
    const headers = new Headers(response.headers);
    for (const [key, value] of Object.entries(cors)) headers.set(key, value);
    return new Response(response.body, { status: response.status, headers });
  },
};
