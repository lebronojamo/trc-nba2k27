import { copyFile, mkdir, readFile, writeFile } from 'node:fs/promises';

const api = process.env.TRC_PUBLIC_API || '';
const clientId = process.env.TRC_GOOGLE_CLIENT_ID || '';
if (Boolean(api) !== Boolean(clientId)) throw Error('Provide both TRC_PUBLIC_API and TRC_GOOGLE_CLIENT_ID.');
if (api && (new URL(api).protocol !== 'https:' || new URL(api).origin !== api)) throw Error('TRC_PUBLIC_API must be a bare HTTPS origin.');
if (clientId && !/^[a-zA-Z0-9-]+\.apps\.googleusercontent\.com$/.test(clientId)) throw Error('Invalid Google OAuth client ID.');
const html = await readFile('public/index.html', 'utf8');
const google = 'https://accounts.google.com/gsi/';
const csp = [
  "default-src 'self'",
  "script-src 'self' " + google,
  "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com " + google,
  "font-src https://fonts.gstatic.com",
  "img-src 'self' data:",
  "frame-src " + google,
  "connect-src 'self' " + google + (api ? ' ' + api : ''),
  "object-src 'none'",
  "base-uri 'none'",
].join('; ');
const config = `<meta name="trc-host" content="github-pages">
<meta http-equiv="Content-Security-Policy" content="${csp}">
<meta name="trc-api" content="${api}">
<meta name="trc-google-client-id" content="${clientId}">`;
await mkdir('dist-pages', { recursive: true });
await Promise.all([
  writeFile('dist-pages/index.html', html.replace('<title>', config + '\n<title>')),
  copyFile('public/app.js', 'dist-pages/app.js'),
  copyFile('public/style.css', 'dist-pages/style.css'),
  writeFile('dist-pages/.nojekyll', ''),
]);
