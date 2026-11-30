const stats = ['pts', 'reb', 'ast', 'stl', 'blk', 'tov'];
const defaultWeights = { pts: 1, reb: 1.2, ast: 1.5, stl: 3, blk: 3, tov: -1 };
const teamPairs = [
  [[0, 1], [2, 3]],
  [[0, 2], [1, 3]],
  [[0, 3], [1, 2]],
];
const teams = [
  { id: 'orbit', name: 'Metro Orbit', initials: 'MO', color: '#425ca9' },
  { id: 'wolves', name: 'Northside Wolves', initials: 'NW', color: '#923959' },
  { id: 'comets', name: 'Coastline Comets', initials: 'CC', color: '#b96a30' },
  { id: 'pilots', name: 'Skyline Pilots', initials: 'SP', color: '#3a7c75' },
];

function seed() {
  const names = [
    'Jalen Cross', 'Milo Reyes', 'Theo Banks', 'Nico Hayes',
    'Cameron Pierce', 'Dante Mercer', 'Avery Cole', 'Isaiah Knox',
    'Rory Ellis', 'Malik Sloane', 'Trey Monroe', 'Kendrick Vale',
    'Devin Rhodes', 'Amari Bishop', 'Micah Frost', 'Zion Rivers',
    'Julian Vega', 'Darius Quinn', 'Kai Bennett', 'Jayce Stone',
  ];
  const players = names.map((name, index) => ({
    id: 'TRC-' + String(index + 1).padStart(3, '0'),
    name,
    position: ['PG', 'SG', 'SF', 'C'][index % 4],
    teamId: teams[Math.floor(index / 4)]?.id ?? '',
  }));
  const sample = players.slice(0, 16).map((player, i) => ({
    id: player.id, teamId: player.teamId,
    pts: 12 + ((i * 13) % 19), reb: 3 + i % 8, ast: 2 + i % 6,
    stl: i % 3, blk: i % 2, tov: i % 4,
  }));
  return {
    players, teams, games: [{ id: 'EXHIBITION', week: 1, rows: sample }],
    closed: [1], weights: { ...defaultWeights }, logo: '',
  };
}

function parseCsv(source) {
  const rows = [];
  let row = [], value = '', quoted = false, ended = false;
  const input = source.replace(/^\uFEFF/, '');
  function field() {
    row.push(value.trim());
    value = '';
    ended = false;
  }
  function line() {
    field();
    if (row.some(Boolean)) rows.push(row);
    row = [];
  }
  for (let i = 0; i < input.length; i++) {
    const char = input[i];
    if (quoted) {
      if (char === '"' && input[i + 1] === '"') {
        value += '"';
        i++;
      } else if (char === '"') {
        quoted = false;
        ended = true;
      } else {
        value += char;
      }
    } else if (char === ',') {
      field();
    } else if (char === '\n' || char === '\r') {
      if (char === '\r' && input[i + 1] === '\n') i++;
      line();
    } else if (ended) {
      if (char !== ' ' && char !== '\t') throw Error('Unexpected text after a quoted CSV value.');
    } else if (char === '"') {
      if (value.trim()) throw Error('Unexpected quote in CSV.');
      value = '';
      quoted = true;
    } else {
      value += char;
    }
  }
  if (quoted) throw Error('A quoted CSV value is missing its closing quote.');
  if (row.length || value || ended) line();
  const headers = rows.shift()?.map(value => value.toLowerCase().replace(/[ -]+/g, '_'));
  if (!headers || !rows.length) throw Error('Include a header and at least one data row.');
  if (new Set(headers).size !== headers.length) throw Error('CSV column names must be unique.');
  if (rows.length > 2000) throw Error('Upload up to 2,000 rows at a time.');
  return { headers, rows: rows.map((cells, index) => {
    if (cells.length !== headers.length) throw Error('Data row ' + (index + 1) + ' has the wrong number of columns.');
    return Object.fromEntries(headers.map((header, i) => [header, cells[i]]));
  }) };
}

const statAliases = {
  pts: ['pts', 'points'], reb: ['reb', 'trb', 'rebounds', 'total_rebounds'],
  ast: ['ast', 'assists'], stl: ['stl', 'steals'], blk: ['blk', 'blocks'],
  tov: ['tov', 'to', 'turnovers'],
};

function points(line, weights) {
  return Math.round(stats.reduce((total, stat) => total + line[stat] * weights[stat], 0) * 100) / 100;
}

function prepare(state, body) {
  if (typeof body.csv !== 'string' || body.csv.length > 400000) throw Error('Choose a CSV smaller than 400,000 characters.');
  const { headers, rows } = parseCsv(body.csv);
  const ids = new Set();
  const playersById = new Map(state.players.map(player => [player.id, player]));
  const idColumn = ['player_id', 'id', 'playerid'].find(header => headers.includes(header));
  const nameColumn = ['name', 'player', 'player_name'].find(header => headers.includes(header));
  const names = new Map();
  for (const player of state.players) {
    const key = player.name.toLowerCase();
    names.set(key, names.has(key) ? null : player);
  }
  if (body.kind === 'players') {
    if (!idColumn || !nameColumn) throw Error('Player files need player_id and name columns.');
    return { rows: rows.map((row, index) => {
      const id = row[idColumn].toUpperCase();
      const name = row[nameColumn];
      if (!/^[A-Z0-9_.-]{1,48}$/.test(id) || !name || name.length > 80) {
        throw Error('Data row ' + (index + 1) + ' needs a valid player ID and name.');
      }
      if (ids.has(id)) throw Error('Duplicate player ID ' + id + '.');
      ids.add(id);
      const previous = playersById.get(id);
      const position = (row.position || row.pos || previous?.position || 'UTIL').toUpperCase();
      if (!/^[A-Z0-9/ -]{1,16}$/.test(position)) throw Error('Invalid position for ' + id + '.');
      const teamId = row.team_id === undefined ? previous?.teamId ?? '' : row.team_id.toLowerCase();
      if (teamId && !state.teams.some(team => team.id === teamId)) throw Error('Unknown fantasy team ID ' + teamId + '.');
      return { id, name, position, teamId, update: Boolean(previous) };
    }) };
  }
  if (body.kind !== 'box') throw Error('Choose players or box scores.');
  const gameId = String(body.gameId ?? '').trim().toUpperCase();
  const week = Number(body.week);
  if (!/^[A-Z0-9_.-]{1,64}$/.test(gameId)) throw Error('Enter a game ID using letters, numbers, dots, dashes, or underscores.');
  if (!Number.isInteger(week) || week < 1 || week > 30) throw Error('Choose a week from 1 to 30.');
  if (!idColumn && !nameColumn) throw Error('Box scores need a player_id or player name column.');
  const columns = stats.map(stat => statAliases[stat].find(alias => headers.includes(alias)));
  const missing = stats.filter((_, i) => !columns[i]);
  if (missing.length) throw Error('Missing stat columns: ' + missing.join(', ').toUpperCase() + '. Use 0 when a stat did not occur.');
  if (gameId === 'EXHIBITION') throw Error('Choose a different game ID. EXHIBITION is reserved for the sample scores.');
  const existing = state.games.find(game => game.id === gameId);
  if (existing && existing.week !== week) throw Error('This game ID belongs to week ' + existing.week + '. Select that week to correct it.');
  const previousRows = new Map(existing?.rows.map(row => [row.id, row]));
  return { gameId, week, replacing: Boolean(existing), rows: rows.map(row => {
    const player = idColumn ? playersById.get(row[idColumn].toUpperCase()) : names.get(row[nameColumn].toLowerCase());
    if (!player) throw Error('Unknown or ambiguous player: ' + (row[idColumn || nameColumn] || '(blank)') + '.');
    if (ids.has(player.id)) throw Error('Duplicate box-score row for ' + player.name + '.');
    ids.add(player.id);
    const previous = previousRows.get(player.id);
    const line = { id: player.id, name: player.name, teamId: previous ? previous.teamId : player.teamId };
    stats.forEach((stat, i) => {
      const value = row[columns[i]];
      if (!/^\d{1,4}$/.test(value)) throw Error('Enter a whole nonnegative ' + stat.toUpperCase() + ' value for ' + player.name + '.');
      line[stat] = Number(value);
    });
    return { ...line, points: points(line, state.weights) };
  }) };
}

function summarize(state) {
  const weeks = new Map();
  const totals = new Map(state.players.map(player => [player.id, 0]));
  const records = Object.fromEntries(state.teams.map(team => [team.id, { wins: 0, losses: 0, ties: 0, points: 0 }]));
  for (const game of state.games) {
    if (!weeks.has(game.week)) weeks.set(game.week, {});
    const scores = weeks.get(game.week);
    for (const row of game.rows) {
      const score = Math.round(points(row, state.weights) * 100);
      totals.set(row.id, (totals.get(row.id) ?? 0) + score);
      if (records[row.teamId]) scores[row.teamId] = (scores[row.teamId] ?? 0) + score;
    }
  }
  const scores = {};
  for (const [week, values] of weeks) {
    scores[week] = Object.fromEntries(Object.entries(values).map(([id, value]) => [id, value / 100]));
    if (!state.closed.includes(week)) continue;
    for (const [a, b] of teamPairs[(week - 1) % teamPairs.length]) {
      const left = state.teams[a].id, right = state.teams[b].id;
      const l = values[left] ?? 0, r = values[right] ?? 0;
      records[left][l === r ? 'ties' : l > r ? 'wins' : 'losses']++;
      records[right][r === l ? 'ties' : r > l ? 'wins' : 'losses']++;
      records[left].points += l;
      records[right].points += r;
    }
  }
  return {
    teams: state.teams, pairs: teamPairs, weights: state.weights, logo: state.logo,
    players: state.players.map(player => ({ ...player, points: (totals.get(player.id) ?? 0) / 100 })),
    games: state.games.map(game => ({ id: game.id, week: game.week, count: game.rows.length })),
    closed: state.closed, scores,
    standings: state.teams.map(team => ({ ...team, ...records[team.id], points: records[team.id].points / 100 }))
      .sort((a, b) => b.wins - a.wins || b.ties - a.ties || b.points - a.points),
  };
}

async function readState(db) {
  const row = await db.prepare('SELECT revision, body FROM league_state WHERE id = 1').first();
  return row ? { revision: row.revision, state: JSON.parse(row.body) } : { revision: 0, state: seed() };
}

function json(value, status = 200) {
  return Response.json(value, { status, headers: { 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' } });
}

function canManage(request, env) {
  if (env.TRC_PREVIEW === '1') return true;
  const user = request.headers.get('oai-authenticated-user-id');
  // With no explicit commissioner ID, the hosted Site must retain owner-only access.
  return Boolean(user && (!env.TRC_COMMISSIONER_ID || user === env.TRC_COMMISSIONER_ID));
}

async function api(request, env, path) {
  if (!env.DB) return json({ error: 'League storage is unavailable.' }, 503);
  const googleAuth = Object.hasOwn(env, 'TRC_GOOGLE_IDENTITY');
  const identity = env.TRC_GOOGLE_IDENTITY;
  const commissioner = googleAuth ? Boolean(identity?.commissioner) : canManage(request, env);
  if (googleAuth && !identity) return json({ error: 'Sign in with Google to open this league.' }, 401);
  const { state, revision } = await readState(env.DB);
  if (googleAuth && !commissioner && !state.managerEmails?.includes(identity.email)) {
    return json({ error: 'Your Google account has not been invited. Ask the commissioner to add your email.' }, 403);
  }
  const resultView = nextRevision => ({
    ...summarize(state), revision: nextRevision, commissioner,
    ...(googleAuth && commissioner ? { managerEmails: state.managerEmails ?? [] } : {}),
  });
  if (request.method === 'GET' && path === '/api/league') return json(resultView(revision));
  if (request.method !== 'POST' || !['/api/preview', '/api/publish', '/api/settings'].includes(path)) {
    return json({ error: 'Route not found.' }, 404);
  }
  if (!commissioner || request.headers.get('origin') !== (googleAuth ? env.TRC_FRONTEND_ORIGIN : new URL(request.url).origin)) {
    return json({ error: 'Commissioner access is required.' }, 403);
  }
  if (!request.headers.get('content-type')?.startsWith('application/json')) {
    return json({ error: 'Send a JSON request.' }, 415);
  }
  const raw = await request.text();
  if (raw.length > 650000) return json({ error: 'This upload is too large.' }, 413);
  let body;
  try {
    body = JSON.parse(raw);
    if (!body || typeof body !== 'object') throw Error('Invalid upload.');
    if (path === '/api/preview') return json({ ...prepare(state, body), revision });
    if (body.revision !== revision) return json({ error: 'The league changed. Refresh and review the upload again.' }, 409);
    if (path === '/api/publish') {
      const prepared = prepare(state, body);
      if (body.kind === 'players') {
        const players = new Map(state.players.map(player => [player.id, player]));
        for (const { update, ...player } of prepared.rows) players.set(player.id, player);
        state.players = [...players.values()];
      } else {
        const { gameId: id, week, rows } = prepared;
        const game = { id, week, rows: rows.map(({ name, points, ...row }) => row) };
        state.games = [...state.games.filter(item => item.id !== id), game];
      }
    } else if (body.action === 'week') {
      const week = Number(body.week);
      if (!Number.isInteger(week) || week < 1 || week > 30) throw Error('Choose a valid week.');
      if (!state.games.some(game => game.week === week)) throw Error('Publish at least one game before finalizing a week.');
      state.closed = state.closed.includes(week) ? state.closed.filter(value => value !== week) : [...state.closed, week];
    } else if (body.action === 'manager-access' && googleAuth) {
      if (!Array.isArray(body.emails) || body.emails.length > 100 ||
          !body.emails.every(email => typeof email === 'string' && email.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))) {
        throw Error('Enter up to 100 valid Google account email addresses.');
      }
      state.managerEmails = [...new Set(body.emails.map(email => email.toLowerCase()))];
    } else if (body.action === 'remove-demo') {
      state.games = state.games.filter(game => game.id !== 'EXHIBITION');
      if (!state.games.some(game => game.week === 1)) state.closed = state.closed.filter(week => week !== 1);
    } else if (body.action === 'assign') {
      const player = state.players.find(player => player.id === body.playerId);
      if (!player || (body.teamId !== '' && !state.teams.some(team => team.id === body.teamId))) throw Error('Choose a player and team.');
      player.teamId = body.teamId;
    } else if (body.action === 'weights') {
      if (!stats.every(stat => Number.isFinite(body.weights?.[stat]) && Math.abs(body.weights[stat]) <= 100)) throw Error('Enter a weight between -100 and 100 for every stat.');
      state.weights = Object.fromEntries(stats.map(stat => [stat, body.weights[stat]]));
    } else if (body.action === 'logo') {
      if (typeof body.logo !== 'string' || body.logo.length > 600000 ||
        !/^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/]+=*$/.test(body.logo)) {
        throw Error('Choose a JPEG, PNG, or WebP smaller than 440 KB.');
      }
      state.logo = body.logo;
    } else {
      throw Error('Unknown commissioner action.');
    }
  } catch (error) {
    return json({ error: error.message }, 400);
  }
  const result = revision
    ? await env.DB.prepare('UPDATE league_state SET revision = ?, body = ? WHERE id = 1 AND revision = ?')
      .bind(revision + 1, JSON.stringify(state), revision).run()
    : await env.DB.prepare('INSERT OR IGNORE INTO league_state (id, revision, body) VALUES (1, 1, ?)')
      .bind(JSON.stringify(state)).run();
  if (!result.meta.changes) return json({ error: 'The league changed. Refresh and try again.' }, 409);
  return json(resultView(revision + 1));
}

export { parseCsv, prepare, seed, summarize };
export default {
  async fetch(request, env) {
    const path = new URL(request.url).pathname;
    try {
      if (path.startsWith('/api/')) return await api(request, env, path);
      const page = Object.hasOwn(assets, path) ? assets[path] : undefined;
      if (!page || request.method !== 'GET') return new Response('Not found', { status: 404 });
      return new Response(page.body, { headers: {
        'Content-Type': page.type + '; charset=utf-8',
        'Content-Security-Policy': "default-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src https://fonts.gstatic.com; object-src 'none'; base-uri 'none'",
        'X-Content-Type-Options': 'nosniff',
      } });
    } catch (error) {
      console.error(error);
      return json({ error: 'League storage could not complete the request.' }, 500);
    }
  },
};
