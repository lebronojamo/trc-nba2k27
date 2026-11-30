import { mkdir, readFile, writeFile, copyFile } from 'node:fs/promises';

const assets = {};
for (const [path, file, type] of [
  ['/', 'index.html', 'text/html'],
  ['/style.css', 'style.css', 'text/css'],
  ['/app.js', 'app.js', 'text/javascript'],
]) {
  assets[path] = { type, body: await readFile(new URL('../public/' + file, import.meta.url), 'utf8') };
}
const worker = await readFile(new URL('../worker/index.js', import.meta.url), 'utf8');
await mkdir('dist/server', { recursive: true });
await mkdir('dist/.openai', { recursive: true });
await writeFile('dist/server/index.js', 'const assets = ' + JSON.stringify(assets) + ';\n' + worker);
try {
  await copyFile('.openai/hosting.json', 'dist/.openai/hosting.json');
} catch (error) {
  if (error.code !== 'ENOENT') throw error;
}
