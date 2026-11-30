import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { DatabaseSync } from 'node:sqlite';
import './build.mjs';

const { default: worker } = await import('../dist/server/index.js');
const db = new DatabaseSync(process.env.TRC_DATABASE || 'league.sqlite');
db.exec(await readFile(new URL('../drizzle/0000_league.sql', import.meta.url), 'utf8'));
const DB = { prepare(sql) {
  const statement = db.prepare(sql);
  let values = [];
  return {
    bind(...params) { values = params; return this; },
    async first() { return statement.get(...values); },
    async run() { return { meta: statement.run(...values) }; },
  };
} };
const args = process.argv.slice(2);
const valueFor = flag => args.includes(flag) ? args[args.indexOf(flag) + 1] : undefined;
const host = valueFor('--host') || '127.0.0.1';
const managed = host === '0.0.0.0' && valueFor('--port') === '4173' && args.includes('--strictPort');
const port = Number(valueFor('--port') || process.env.PORT || 3000);
createServer(async (incoming, outgoing) => {
  try {
    if (!['localhost', '127.0.0.1'].includes(incoming.headers.host?.split(':')[0]) && !managed) {
      outgoing.writeHead(403).end('Open this local commissioner preview at localhost.');
      return;
    }
    const chunks = [];
    let size = 0;
    for await (const chunk of incoming) {
      size += chunk.length;
      if (size > 650000) {
        outgoing.writeHead(413).end('Upload too large');
        return;
      }
      chunks.push(chunk);
    }
    const protocol = managed && incoming.headers['x-forwarded-proto'] === 'https' ? 'https' : 'http';
    const request = new Request(new URL(incoming.url, protocol + '://' + incoming.headers.host), {
      method: incoming.method, headers: incoming.headers,
      body: chunks.length ? Buffer.concat(chunks) : undefined,
    });
    const response = await worker.fetch(request, { DB, TRC_PREVIEW: '1' });
    outgoing.writeHead(response.status, Object.fromEntries(response.headers));
    outgoing.end(Buffer.from(await response.arrayBuffer()));
  } catch (error) {
    console.error(error);
    outgoing.writeHead(500).end('Local preview error');
  }
}).listen(port, managed ? '0.0.0.0' : '127.0.0.1', () => {
  console.log('TRC Fantasy at http://localhost:' + port);
});
