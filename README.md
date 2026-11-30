# TRC Fantasy

TRC Fantasy is a head-to-head fantasy basketball league with fictional players, CSV imports, and commissioner-managed scoring.

## GitHub Pages

The static site is built into `dist-pages/`. For the TRC NBA 2K27 repository, enable **Deploy from a branch** in **Settings → Pages**, then select `trc-fantasy-pages` and `/(root)`. The expected site URL is `https://lebronojamo.github.io/trc-nba2k27/`.

## Google sign-in

Create a Google OAuth client with application type **Web application**. Set its authorized JavaScript origin to `https://lebronojamo.github.io` without the repository path. The site uses the Google Identity Services button, so no redirect URI or client secret is required. If the Google project is in testing, grant access to any Google users Google requires you to list as testers.

The backend verifies the Google ID token and only accepts verified Gmail or Google Workspace accounts. The configured commissioner can add manager emails in **Commissioner → Manager access**. Managers with access can view the league. Commissioner tools require the configured commissioner account.

## Cloudflare API

1. Sign in to your Cloudflare account using Wrangler.
2. Create a D1 database with `npx wrangler d1 create trc-fantasy`.
3. Copy `wrangler.example.jsonc` to `wrangler.local.jsonc` and fill in the database ID.
4. Apply the schema with `npx wrangler d1 migrations apply trc-fantasy --remote --config wrangler.local.jsonc`.
5. Deploy with `npx wrangler deploy --config wrangler.local.jsonc`.
6. Set `TRC_COMMISSIONER_EMAIL` and `TRC_GOOGLE_CLIENT_ID` through the Worker settings or `npx wrangler secret put KEY --config wrangler.local.jsonc`.

The API expects the GitHub Pages origin configured in Wrangler and rejects cross-origin calls from other domains.

Build the frontend with the Worker URL and Google client ID, then publish the contents of `dist-pages/` to the root of the dedicated Pages branch.

```sh
TRC_PUBLIC_API=https://your-worker.workers.dev \
TRC_GOOGLE_CLIENT_ID=your-client-id.apps.googleusercontent.com \
node scripts/build-pages.mjs
```

Without either value, the frontend shows that sign-in is awaiting setup.
