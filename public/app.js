const view = document.querySelector('#view');
const loading = document.querySelector('#loading');
const adminLink = document.querySelector('#admin-link');
const statNames = { pts: 'Points', reb: 'Rebounds', ast: 'Assists', stl: 'Steals', blk: 'Blocks', tov: 'Turnovers' };
const format = new Intl.NumberFormat('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 2 });
const escape = value => String(value ?? '').replace(/[&<>"']/g, char => ({
  '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
})[char]);

const meta = name => document.querySelector('meta[name="' + name + '"]')?.content;
const pagesBuild = meta('trc-host') === 'github-pages';
const apiOrigin = meta('trc-api') || '';
const googleClientId = meta('trc-google-client-id') || '';
const signIn = document.querySelector('#sign-in');
const signOut = document.querySelector('#sign-out');
let credential, refreshTimer, googleButton;
let league, week, draft, notice;
let filter = { text: '', team: '*' };

async function request(path, data) {
  const headers = {};
  if (credential) headers.Authorization = 'Bearer ' + credential;
  if (data !== undefined) headers['Content-Type'] = 'application/json';
  const response = await fetch(apiOrigin + '/api/' + path, {
    method: data === undefined ? 'GET' : 'POST',
    headers, body: data === undefined ? undefined : JSON.stringify(data),
    credentials: pagesBuild ? 'omit' : 'same-origin',
  });
  const result = await response.json();
  if (!response.ok) {
    const error = Error(result.error || 'The request failed.');
    error.status = response.status;
    throw error;
  }
  return result;
}

function currentPage() {
  const hash = location.hash.slice(1);
  const pages = ['league', 'matchups', 'players', 'standings'];
  if (league?.commissioner) pages.push('commissioner');
  return pages.includes(hash) ? hash : 'league';
}

function team(id) {
  return league.teams.find(item => item.id === id);
}

function icon(item) {
  return `<span class="team-icon" style="--team:${escape(item.color)}" aria-hidden="true">${escape(item.initials)}</span>`;
}

function record(item) {
  return `${item.wins}–${item.losses}–${item.ties}`;
}

function options(selected, used = false) {
  const lastWeek = Math.min(30, Math.max(3, ...league.games.map(game => game.week)) + (used ? 0 : 1));
  return Array.from({ length: lastWeek }, (_, i) => i + 1).map(value =>
    `<option value="${value}" ${selected === value ? 'selected' : ''}>Week ${value}</option>`).join('');
}

function teamOptions(selected) {
  return league.teams.map(item => `<option value="${item.id}" ${selected === item.id ? 'selected' : ''}>${escape(item.name)}</option>`).join('');
}

function weekSelector() {
  return `<label class="week-control"><span>Scoring period</span><select id="week-filter">${options(week)}</select></label>`;
}

function matchups() {
  const posted = league.games.some(game => game.week === week);
  const final = league.closed.includes(week);
  const scores = league.scores[week] || {};
  return league.pairs[(week - 1) % league.pairs.length].map(([left, right]) => {
    const a = league.teams[left];
    const b = league.teams[right];
    const l = scores[a.id] || 0;
    const r = scores[b.id] || 0;
    const side = (item, direction) => `<div class="side ${direction}">${icon(item)}<div><span class="team-name">${escape(item.name)}</span><span class="record">${record(league.standings.find(standing => standing.id === item.id))}</span></div></div>`;
    return `<article class="match"><div class="match-top"><span>Week ${week} matchup</span><span class="status ${final ? 'final' : ''}">${final ? 'Final' : posted ? 'Scores posted' : 'Awaiting box scores'}</span></div>
      <div class="match-body">${side(a, '')}<div class="score" aria-label="${posted ? l + ' to ' + r : 'No scores yet'}"><b class="${final && l < r ? 'lose' : ''}">${posted ? format.format(l) : '–'}</b><span>vs</span><b class="${final && r < l ? 'lose' : ''}">${posted ? format.format(r) : '–'}</b></div>${side(b, 'right')}</div></article>`;
  }).join('');
}

function standings(full = false) {
  return `<div class="panel"><div class="table-scroll"><table aria-label="League standings">
    <thead><tr><th scope="col">#</th><th scope="col">Team</th><th scope="col" class="num">W–L–T</th>${full ? '<th scope="col" class="num">Points for</th>' : ''}</tr></thead>
    <tbody>${league.standings.map((item, i) => `<tr><td class="rank">${i + 1}</td><td><a href="#players/${item.id}" class="team-cell">${icon(item)}${escape(item.name)}</a></td><td class="num">${record(item)}</td>${full ? `<td class="num">${format.format(item.points)}</td>` : ''}</tr>`).join('')}</tbody>
    </table></div>${full ? '' : '<div class="panel-foot"><a class="text-link" href="#standings">Full standings</a></div>'}</div>`;
}

function overview() {
  return `<section class="hero">
    <div class="hero-copy"><p class="eyebrow">Fantasy Basketball</p><h1>TRC Fantasy</h1><p>${league.teams.length} teams · Head-to-head points</p></div>
    ${league.logo ? `<img class="hero-logo" src="${escape(league.logo)}" alt="TRC basketball logo">` : '<div class="court" aria-hidden="true"></div>'}
    </section><div class="grid">
    <section aria-labelledby="match-heading"><div class="section-head"><h2 id="match-heading">Matchup Center</h2>${weekSelector()}</div>${matchups()}</section>
    <section aria-labelledby="standings-heading"><div class="section-head"><h2 id="standings-heading">League Standings</h2></div>${standings()}</section>
    </div>`;
}

function playerRows() {
  const query = filter.text.trim().toLowerCase();
  const players = league.players.filter(player => {
    const matchesTeam = filter.team === '*' || player.teamId === filter.team;
    return matchesTeam && (player.name.toLowerCase().includes(query) || player.id.toLowerCase().includes(query));
  }).sort((a, b) => b.points - a.points || a.name.localeCompare(b.name));
  if (!players.length) return '<tr><td colspan="5">No players match these filters.</td></tr>';
  return players.map(player => `<tr><td><strong>${escape(player.name)}</strong></td><td>${escape(player.id)}</td><td>${escape(player.position)}</td><td>${escape(team(player.teamId)?.name || 'Free agent')}</td><td class="num">${format.format(player.points)}</td></tr>`).join('');
}

function players() {
  return `<div class="section-head"><div><h1 class="page-title">Players</h1><p class="muted">${league.players.length} fictional players</p></div>
    <div class="filters"><label>Search players<input type="search" id="player-search" placeholder="Name or player ID" value="${escape(filter.text)}"></label>
    <label>Fantasy roster<select id="team-filter"><option value="*">All players</option><option value="" ${filter.team === '' ? 'selected' : ''}>Free agents</option>${teamOptions(filter.team)}</select></label></div></div>
    <div class="panel table-scroll"><table aria-label="Players"><thead><tr><th scope="col">Player</th><th scope="col">Player ID</th><th scope="col">Position</th><th scope="col">Fantasy team</th><th scope="col" class="num">Fantasy pts</th></tr></thead><tbody id="player-rows">${playerRows()}</tbody></table></div>`;
}

const templates = {
  players: 'player_id,name,position,team_id\nTRC-021,Jordan Hale,PG,orbit\nTRC-022,Taylor Ross,SF,\n',
  box: 'player_id,pts,reb,ast,stl,blk,tov\nTRC-001,20,8,5,2,0,3\nTRC-005,18,7,3,1,1,2\n',
};

function preview() {
  if (!draft) return '';
  const playerImport = draft.data.kind === 'players';
  const { rows, replacing } = draft.result;
  return `<div class="preview"><h3>${rows.length} ${playerImport ? 'players' : 'stat lines'} ready to publish</h3>
    ${replacing ? '<p class="small">Publishing will replace the existing game and recalculate the scores.</p>' : ''}
    ${rows.length > 12 ? '<p class="small">Showing the first 12 rows.</p>' : ''}
    <div class="panel table-scroll"><table aria-label="Import preview"><thead><tr><th scope="col">Player</th><th scope="col">${playerImport ? 'Fantasy team' : 'Fantasy pts'}</th>${playerImport ? '<th scope="col">Action</th>' : ''}</tr></thead>
    <tbody>${rows.slice(0, 12).map(row => `<tr><td>${escape(row.name)}</td><td>${playerImport ? escape(team(row.teamId)?.name || 'Free agent') : format.format(row.points)}</td>${playerImport ? `<td>${row.update ? 'Update' : 'Add'}</td>` : ''}</tr>`).join('')}</tbody></table></div>
    <div class="actions preview"><button type="button" class="primary" id="publish">Publish ${playerImport ? 'players' : 'box score'}</button><button type="button" id="cancel">Cancel</button></div></div>`;
}

function commissioner() {
  const recent = [...league.games].reverse();
  return `<h1 class="page-title">Commissioner</h1><p class="lead">Import players, publish postgame scores, and manage the league.</p>
  <p id="notice" role="status" class="note ${notice?.error ? 'error' : ''}" ${notice ? '' : 'hidden'}>${escape(notice?.message)}</p>
  <div class="grid"><div class="stack">
    <section class="panel panel-pad"><h3>CSV imports</h3>
    <p class="small">Use a unique player ID in your player file. For box scores, use the same player ID or an exact, unique player name.</p>
    <form id="import-form" class="stack">
      <div class="form-grid"><label>Import type<select name="kind"><option value="players">Players</option><option value="box" ${draft?.data.kind === 'box' ? 'selected' : ''}>Box scores</option></select></label>
      <label>CSV file<input type="file" name="file" accept=".csv,text/csv" required></label></div>
      <div class="form-grid" id="box-fields" ${draft?.data.kind === 'box' ? '' : 'hidden'}><label>Game ID<input name="gameId" placeholder="TRC-2026-001" maxlength="64" value="${escape(draft?.data.gameId || '')}"></label>
      <label>Scoring week<select name="week">${options(draft?.data.week ?? week)}</select></label></div>
      <div class="actions"><button type="submit" class="primary">Preview import</button><button type="button" id="template">Download CSV template</button></div>
    </form><div id="preview">${preview()}</div></section>
    <section class="panel panel-pad"><h3>Published games</h3><div class="table-scroll"><table aria-label="Published games"><thead><tr><th scope="col">Game ID</th><th scope="col">Week</th><th scope="col" class="num">Stat lines</th></tr></thead>
    <tbody>${recent.map(game => `<tr><td>${escape(game.id)}</td><td>${game.week}</td><td class="num">${game.count}</td></tr>`).join('')}</tbody></table></div>${recent.some(game => game.id === 'EXHIBITION') ? '<div class="actions preview"><button type="button" id="remove-demo">Remove sample scores</button></div>' : ''}</section>
    </div><div class="stack">
    <section class="panel panel-pad"><h3>Scoring week</h3><p class="small">Finalize a week after all its games are in. Only finalized weeks count toward win–loss records.</p>
    <form id="week-form" class="actions"><label>Week<select name="week">${options(week, true)}</select></label><button type="submit">Finalize or reopen</button></form></section>
    <section class="panel panel-pad"><h3>Roster assignment</h3><form id="assign-form" class="stack">
      <label>Player<select name="playerId">${[...league.players].sort((a, b) => a.name.localeCompare(b.name)).map(player => `<option value="${escape(player.id)}">${escape(player.name)} (${escape(player.id)})</option>`).join('')}</select></label>
      <label>Fantasy team<select name="teamId"><option value="">Free agent</option>${teamOptions()}</select></label>
      <div><button type="submit">Save assignment</button></div></form></section>
    <section class="panel panel-pad"><h3>Scoring rules</h3><p class="small">Weights apply to every published game, including prior weeks.</p>
      <form id="weights-form" class="stack"><div class="weights">${Object.entries(statNames).map(([stat, name]) => `<label>${name}<input name="${stat}" value="${league.weights[stat]}" type="number" min="-100" max="100" step="any" required></label>`).join('')}</div><div><button type="submit">Save scoring rules</button></div></form></section>
    ${league.managerEmails ? `<section class="panel panel-pad"><h3>Manager access</h3><p class="small">Enter one Gmail or Google Workspace address per line. Then share the league link with those managers.</p>
      <form id="access-form" class="stack"><label>Invited accounts<textarea name="emails" rows="4">${escape(league.managerEmails.join('\n'))}</textarea></label><div><button type="submit">Save access</button></div></form></section>` : ''}
    <section class="panel panel-pad"><h3>League logo</h3><form id="logo-form" class="stack"><label>JPEG, PNG, or WebP<input name="file" type="file" accept="image/jpeg,image/png,image/webp" required></label><div><button type="submit">Save logo</button></div></form></section>
    </div></div>`;
}

function render() {
  const page = currentPage();
  document.querySelectorAll('#nav a, #admin-link').forEach(link => {
    if (link.hash === '#' + page) link.setAttribute('aria-current', 'page');
    else link.removeAttribute('aria-current');
  });
  adminLink.hidden = !league.commissioner;
  const mark = document.querySelector('#brand-mark');
  mark.innerHTML = league.logo ? `<img src="${escape(league.logo)}" alt="">` : 'TRC';
  if (page === 'league') view.innerHTML = overview();
  else if (page === 'matchups') view.innerHTML = `<section><div class="section-head"><h1 class="page-title">Matchups</h1>${weekSelector()}</div>${matchups()}</section>`;
  else if (page === 'standings') view.innerHTML = `<h1 class="page-title">Standings</h1><p class="lead">Results from finalized scoring weeks.</p>${standings(true)}`;
  else if (page === 'players') view.innerHTML = players();
  else view.innerHTML = commissioner();
}

function setNotice(message, error = false) {
  notice = { message, error };
  const item = document.querySelector('#notice');
  if (!item) return;
  item.hidden = false;
  item.classList.toggle('error', error);
  item.textContent = message;
}

function rowFilter() {
  const rows = document.querySelector('#player-rows');
  if (rows) rows.innerHTML = playerRows();
}

function handleRoute() {
  if (!league) return;
  const roster = location.hash.match(/^#players\/([a-z]+)$/)?.[1];
  if (roster && team(roster)) {
    filter = { text: '', team: roster };
    history.replaceState(null, '', '#players');
  }
  render();
}

window.addEventListener('hashchange', handleRoute);
view.addEventListener('input', event => {
  if (event.target.id === 'player-search') {
    filter.text = event.target.value;
    rowFilter();
  }
});

view.addEventListener('change', event => {
  const target = event.target;
  if (target.id === 'week-filter') {
    week = Number(target.value);
    render();
    document.querySelector('#week-filter')?.focus();
  } else if (target.id === 'team-filter') {
    filter.team = target.value;
    rowFilter();
  } else if (target.form?.id === 'import-form') {
    draft = null;
    document.querySelector('#preview').replaceChildren();
    document.querySelector('#box-fields').hidden = target.form.elements.kind.value !== 'box';
  } else if (target.form?.id === 'assign-form' && target.name === 'playerId') {
    target.form.elements.teamId.value = league.players.find(player => player.id === target.value)?.teamId || '';
  }
});

async function operation(button, fn) {
  if (button) button.disabled = true;
  try {
    await fn();
  } catch (error) {
    if (pagesBuild && error.status === 401) showSignIn('Your sign-in expired. Sign in again to continue.');
    else setNotice(error.message, true);
  } finally {
    if (button) button.disabled = false;
  }
}

async function settings(data, message) {
  league = await request('settings', { ...data, revision: league.revision });
  draft = null;
  setNotice(message);
  render();
}

view.addEventListener('submit', event => {
  event.preventDefault();
  const form = event.target;
  const fields = new FormData(form);
  operation(event.submitter, async () => {
    if (form.id === 'import-form') {
      draft = null;
      document.querySelector('#preview').replaceChildren();
      const file = fields.get('file');
      if (!file.size || file.size > 800000) throw Error('Choose a nonempty CSV under 800 KB.');
      const data = { kind: fields.get('kind'), csv: await file.text(), gameId: fields.get('gameId'), week: Number(fields.get('week')) };
      const result = await request('preview', data);
      draft = { data, result };
      setNotice('Review the preview before publishing.');
      const panel = document.querySelector('#preview');
      if (panel) {
        panel.innerHTML = preview();
        panel.querySelector('#publish').focus();
      }
    } else if (form.id === 'week-form') {
      const selected = Number(fields.get('week'));
      await settings({ action: 'week', week: selected }, `Week ${selected} ${league.closed.includes(selected) ? 'reopened' : 'finalized'}.`);
    } else if (form.id === 'assign-form') {
      await settings({ action: 'assign', playerId: fields.get('playerId'), teamId: fields.get('teamId') }, 'Roster assignment saved.');
    } else if (form.id === 'weights-form') {
      const weights = Object.fromEntries(Object.keys(statNames).map(stat => [stat, Number(fields.get(stat))]));
      await settings({ action: 'weights', weights }, 'Scoring rules saved and scores recalculated.');
    } else if (form.id === 'access-form') {
      const emails = String(fields.get('emails')).split(/\r?\n/).map(email => email.trim()).filter(Boolean);
      await settings({ action: 'manager-access', emails }, 'Manager access updated.');
    } else if (form.id === 'logo-form') {
      const file = fields.get('file');
      if (file.size > 440000) throw Error('Choose an image smaller than 440 KB.');
      const logo = await new Promise((resolve, reject) => {
        const reader = new FileReader();
        reader.onload = () => resolve(reader.result);
        reader.onerror = reject;
        reader.readAsDataURL(file);
      });
      await settings({ action: 'logo', logo }, 'League logo saved.');
    }
  });
});

view.addEventListener('click', event => {
  const button = event.target.closest('button');
  if (button?.id === 'template') {
    const kind = document.querySelector('#import-form').elements.kind.value;
    const url = URL.createObjectURL(new Blob([templates[kind]], { type: 'text/csv' }));
    const link = document.createElement('a');
    link.href = url;
    link.download = 'trc-' + (kind === 'box' ? 'box-score' : 'players') + '.csv';
    link.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  } else if (button?.id === 'remove-demo') {
    if (window.confirm('Remove the exhibition box score and its results from this league?')) {
      operation(button, () => settings({ action: 'remove-demo' }, 'Sample scores removed.'));
    }
  } else if (button?.id === 'cancel') {
    draft = null;
    notice = null;
    document.querySelector('#notice').hidden = true;
    document.querySelector('#preview').replaceChildren();
    document.querySelector('#import-form button[type=submit]').focus();
  } else if (button?.id === 'publish' && draft) {
    operation(button, async () => {
      const { data, result } = draft;
      league = await request('publish', { ...data, revision: result.revision });
      if (data.kind === 'box') week = data.week;
      draft = null;
      setNotice(data.kind === 'players' ? 'Player pool updated.' : `Game ${result.gameId} published. Matchup scores updated.`);
      render();
    });
  }
});

async function openLeague() {
  league = await request('league');
  week = Math.max(1, ...league.games.map(game => game.week));
  loading.hidden = true;
  signIn.hidden = true;
  signOut.hidden = !pagesBuild;
  handleRoute();
  clearInterval(refreshTimer);
  refreshTimer = setInterval(async () => {
    if (document.visibilityState !== 'visible' || currentPage() === 'commissioner') return;
    try {
      const next = await request('league');
      if (next.revision === league.revision || currentPage() === 'commissioner') return;
      league = next;
      if (currentPage() === 'players') rowFilter();
      else render();
    } catch (error) {
      if (pagesBuild && (error.status === 401 || error.status === 403)) showSignIn(error.message);
    }
  }, 30000);
}

function showSignIn(message = '') {
  clearInterval(refreshTimer);
  credential = undefined;
  league = undefined;
  view.replaceChildren();
  adminLink.hidden = true;
  signOut.hidden = true;
  loading.hidden = true;
  signIn.hidden = false;
  document.querySelector('#sign-in-message').textContent = message;
}

signOut.addEventListener('click', () => {
  window.google?.accounts.id.disableAutoSelect();
  showSignIn('Signed out.');
});

if (pagesBuild) {
  showSignIn();
  if (!googleClientId || !apiOrigin) {
    showSignIn('League sign-in is awaiting setup.');
  } else {
    const script = document.createElement('script');
    script.src = 'https://accounts.google.com/gsi/client';
    script.async = true;
    script.onerror = () => showSignIn('Google sign-in could not load. Refresh to retry.');
    script.onload = () => {
      googleButton = window.google.accounts.id;
      googleButton.initialize({
        client_id: googleClientId,
        callback: async result => {
          credential = result.credential;
          try {
            await openLeague();
          } catch (error) {
            showSignIn(error.message);
          }
        },
      });
      googleButton.renderButton(document.querySelector('#google-button'), { theme: 'outline', size: 'large', text: 'signin_with' });
    };
    document.head.append(script);
  }
} else {
  try {
    await openLeague();
  } catch (error) {
    loading.textContent = error.message + ' Refresh to retry.';
  }
}
