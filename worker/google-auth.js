const jwksUrl = 'https://www.googleapis.com/oauth2/v3/certs';
const issuers = ['accounts.google.com', 'https://accounts.google.com'];

let keys;
let validUntil = 0;
let refreshing;

function bytes(base64url) {
  if (!/^[A-Za-z0-9_-]+$/.test(base64url)) throw Error('Invalid token encoding');
  const base64 = base64url.replace(/-/g, '+').replace(/_/g, '/');
  return Uint8Array.from(atob(base64), char => char.charCodeAt(0));
}

function decode(part) {
  return JSON.parse(new TextDecoder().decode(bytes(part)));
}

async function signingKeys() {
  if (keys && Date.now() < validUntil) return keys;
  if (!refreshing) {
    refreshing = (async () => {
      const response = await fetch(jwksUrl, { redirect: 'error' });
      if (!response.ok) throw Error('Could not load Google signing keys');
      const body = await response.json();
      if (!Array.isArray(body.keys) || !body.keys.length) throw Error('Invalid Google signing keys response');
      const ttl = Number(response.headers.get('Cache-Control')?.match(/max-age=(\d+)/i)?.[1] ?? 300);
      keys = body.keys;
      validUntil = Date.now() + Math.min(ttl, 3600) * 1000;
      return keys;
    })().finally(() => { refreshing = undefined; });
  }
  return refreshing;
}

export async function googleIdentity(authorization, audience, commissionerEmail) {
  if (!authorization?.startsWith('Bearer ') || authorization.length > 8192) return null;
  const token = authorization.slice(7);
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  try {
    const [headerPart, payloadPart, signaturePart] = parts;
    const header = decode(headerPart);
    const claim = decode(payloadPart);
    const now = Math.floor(Date.now() / 1000);
    if (header.alg !== 'RS256' || typeof header.kid !== 'string' ||
        !issuers.includes(claim.iss) || claim.aud !== audience ||
        (claim.azp !== undefined && claim.azp !== audience) ||
        !Number.isSafeInteger(claim.exp) || claim.exp <= now ||
        !Number.isSafeInteger(claim.iat) || claim.iat > now + 60 ||
        typeof claim.sub !== 'string' || !claim.sub ||
        claim.email_verified !== true || typeof claim.email !== 'string') return null;
    const email = claim.email.toLowerCase();
    // Google can vouch for continued control of Gmail and Google Workspace addresses.
    if (!email.endsWith('@gmail.com') && !(typeof claim.hd === 'string' && claim.hd)) return null;
    const jwk = (await signingKeys()).find(key => key.kid === header.kid && key.kty === 'RSA' && key.use === 'sig');
    if (!jwk) return null;
    const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
    const valid = await crypto.subtle.verify(
      'RSASSA-PKCS1-v1_5', key, bytes(signaturePart), new TextEncoder().encode(headerPart + '.' + payloadPart),
    );
    return valid ? { email, commissioner: email === commissionerEmail } : null;
  } catch {
    return null;
  }
}
