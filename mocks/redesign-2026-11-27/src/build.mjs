// Builds out/*.html: one shared system (CSS, sidebar, icons) and one body per page state.
// The bodies A and B further down are two options the owner dropped; they are kept only because the
// approved option C grew out of the same helpers. Pages added later live in src/pages/*.mjs.
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, '..', 'out');
mkdirSync(out, { recursive: true });
// Inter (OFL), the variable file bundled with the app (Resources/Fonts), ledger ND23.
const fonts = `@font-face{font-family:"Inter";font-weight:100 900;font-style:normal;src:url(data:font/woff2;base64,${readFileSync(join(here, '..', '..', '..', 'Resources', 'Fonts', 'InterVariable.woff2')).toString('base64')}) format("woff2")}`;

// Lucide (ISC licence), 24x24 outline paths.
const P = {
  search: '<circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/>',
  inbox: '<polyline points="22 12 16 12 14 15 10 15 8 12 2 12"/><path d="M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z"/>',
  layers: '<path d="m12.83 2.18a2 2 0 0 0-1.66 0L2.6 6.08a1 1 0 0 0 0 1.83l8.58 3.91a2 2 0 0 0 1.66 0l8.58-3.9a1 1 0 0 0 0-1.83Z"/><path d="m22 17.65-9.17 4.16a2 2 0 0 1-1.66 0L2 17.65"/><path d="m22 12.65-9.17 4.16a2 2 0 0 1-1.66 0L2 12.65"/>',
  bot: '<path d="M12 8V4H8"/><rect width="16" height="12" x="4" y="8" rx="2"/><path d="M2 14h2"/><path d="M20 14h2"/><path d="M15 13v2"/><path d="M9 13v2"/>',
  plug: '<path d="M12 22v-5"/><path d="M9 8V2"/><path d="M15 8V2"/><path d="M18 8v5a4 4 0 0 1-4 4h-4a4 4 0 0 1-4-4V8Z"/>',
  book: '<path d="M12 7v14"/><path d="M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z"/>',
  sparkle: '<path d="M9.937 15.5A2 2 0 0 0 8.5 14.063l-6.135-1.582a.5.5 0 0 1 0-.962L8.5 9.936A2 2 0 0 0 9.937 8.5l1.582-6.135a.5.5 0 0 1 .963 0L14.063 8.5A2 2 0 0 0 15.5 9.937l6.135 1.581a.5.5 0 0 1 0 .964L15.5 14.063a2 2 0 0 0-1.437 1.437l-1.582 6.135a.5.5 0 0 1-.963 0z"/>',
  gauge: '<path d="m12 14 4-4"/><path d="M3.34 19a10 10 0 1 1 17.32 0"/>',
  activity: '<path d="M22 12h-2.48a2 2 0 0 0-1.93 1.46l-2.35 8.36a.25.25 0 0 1-.48 0L9.24 2.18a.25.25 0 0 0-.48 0l-2.35 8.36A2 2 0 0 1 4.49 12H2"/>',
  panel: '<rect width="18" height="18" x="3" y="3" rx="2"/><path d="M9 3v18"/>',
  chevDown: '<path d="m6 9 6 6 6-6"/>',
  chevRight: '<path d="m9 18 6-6-6-6"/>',
  chevrons: '<path d="m7 15 5 5 5-5"/><path d="m7 9 5-5 5 5"/>',
  check: '<path d="M20 6 9 17l-5-5"/>',
  circleCheck: '<circle cx="12" cy="12" r="10"/><path d="m9 12 2 2 4-4"/>',
  clock: '<circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/>',
  filter: '<path d="M3 6h18"/><path d="M7 12h10"/><path d="M10 18h4"/>',
  sliders: '<line x1="21" x2="14" y1="4" y2="4"/><line x1="10" x2="3" y1="4" y2="4"/><line x1="21" x2="12" y1="12" y2="12"/><line x1="8" x2="3" y1="12" y2="12"/><line x1="21" x2="16" y1="20" y2="20"/><line x1="12" x2="3" y1="20" y2="20"/><line x1="14" x2="14" y1="2" y2="6"/><line x1="8" x2="8" y1="10" y2="14"/><line x1="16" x2="16" y1="18" y2="22"/>',
  file: '<path d="M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7Z"/><path d="M14 2v4a2 2 0 0 0 2 2h4"/><path d="M10 9H8"/><path d="M16 13H8"/><path d="M16 17H8"/>',
  folder: '<path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/>',
  copyPlus: '<line x1="15" x2="15" y1="12" y2="18"/><line x1="12" x2="18" y1="15" y2="15"/><rect width="14" height="14" x="8" y="8" rx="2" ry="2"/><path d="M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"/>',
  plus: '<path d="M5 12h14"/><path d="M12 5v14"/>',
  lock: '<rect width="18" height="11" x="3" y="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>',
  bookmark: '<path d="m19 21-7-4-7 4V5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v16z"/>',
  trash: '<path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/><line x1="10" x2="10" y1="11" y2="17"/><line x1="14" x2="14" y1="11" y2="17"/>',
  terminal: '<path d="m7 11 2-2-2-2"/><path d="M11 13h4"/><rect width="18" height="18" x="3" y="3" rx="2" ry="2"/>',
  info: '<circle cx="12" cy="12" r="10"/><path d="M12 16v-4"/><path d="M12 8h.01"/>',
  arrowUpRight: '<path d="M7 7h10v10"/><path d="M7 17 17 7"/>',
  x: '<path d="M18 6 6 18"/><path d="m6 6 12 12"/>',
  moon: '<path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/>',
  columns: '<rect width="18" height="18" x="3" y="3" rx="2"/><path d="M12 3v18"/>',
  flame: '<path d="M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.072-2.143-.224-4.054 2-6 .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.153.433-2.294 1-3a2.5 2.5 0 0 0 2.5 2.5z"/>',
  listChecks: '<path d="m3 17 2 2 4-4"/><path d="m3 7 2 2 4-4"/><path d="M13 6h8"/><path d="M13 12h8"/><path d="M13 18h8"/>',
  circleDashed: '<path d="M10.1 2.18a9.93 9.93 0 0 1 3.8 0"/><path d="M17.6 3.71a9.95 9.95 0 0 1 2.69 2.7"/><path d="M21.82 10.1a9.93 9.93 0 0 1 0 3.8"/><path d="M20.29 17.6a9.95 9.95 0 0 1-2.7 2.69"/><path d="M13.9 21.82a9.94 9.94 0 0 1-3.8 0"/><path d="M6.4 20.29a9.95 9.95 0 0 1-2.69-2.7"/><path d="M2.18 13.9a9.93 9.93 0 0 1 0-3.8"/><path d="M3.71 6.4a9.95 9.95 0 0 1 2.7-2.69"/>',
};
const I = (n, s = 16, cls = '') => {
  if (!P[n]) throw new Error('icon ' + n);
  return `<svg class="ic ${cls}" width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${P[n]}</svg>`;
};

const css = readFileSync(join(here, 'base.css'), 'utf8');

Object.assign(P, {
  grip: '<circle cx="9" cy="12" r="1"/><circle cx="9" cy="5" r="1"/><circle cx="9" cy="19" r="1"/><circle cx="15" cy="12" r="1"/><circle cx="15" cy="5" r="1"/><circle cx="15" cy="19" r="1"/>',
  pin: '<path d="M12 17v5"/><path d="M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z"/>',
  minus: '<path d="M5 12h14"/>',
});

// The 5 pinned agents, in order: [monogram, name, skills folder].
const AG = [
  ['CC', 'Claude Code', '~/.claude/skills'],
  ['CX', 'Codex', '~/.codex/skills'],
  ['GE', 'Antigravity CLI', '~/.gemini/skills'],
  ['CU', 'Cursor CLI', '~/.cursor/skills'],
  ['OC', 'OpenCode', '~/.config/opencode/skills'],
];
const LONG = 'changelog-writer-for-monorepos-with-conventional-commits';
// skill -> [which of the 5 pinned agents have it, sessions in 24 days (null = not known)]
const SK = {
  'pdf-extract': [[1, 1, 0, 0, 0], 0],
  [LONG]: [[1, 0, 0, 0, 0], 0],
  'release-notes': [[1, 1, 1, 1, 1], 0],
  'test-scaffold': [[1, 0, 0, 1, 0], 36],
  'review-pr': [[1, 0, 1, 0, 0], 24],
  'screenshot-diff': [[0, 1, 0, 0, 0], 11],
  'lint-fixer': [[1, 1, 1, 1, 1], 67],
  'commit-helper': [[1, 1, 1, 1, 0], 43],
  'tidy-imports': [[1, 1, 0, 1, 0], 27],
  'db-seed': [[1, 1, 1, 1, 1], 8],
  'api-docs': [[1, 1, 0, 0, 1], 6],
  'sql-explain': [[1, 1, 1, 0, 0], 4],
  'brand-voice': [[1, 1, 0, 0, 0], 0],
  'checkout-flows': [[1, 1, 0, 0, 0], null],
};
// decisions.md D25: an agent "has" a skill when it can READ it, from its own folder or from another
// agent's folder it also loads. SK holds the folders (own); from here on SK[name][0] is the reach.
// Reads (vendor docs, F-W3): Cursor also loads ~/.claude/skills and ~/.codex/skills; OpenCode also loads
// ~/.claude/skills. Plugin skills live outside those folders, so nobody else reads them.
const OWN = Object.fromEntries(Object.entries(SK).map(([k, v]) => [k, [...v[0]]]));
const PLUG = new Set(['brand-voice', 'checkout-flows']);
for (const k of Object.keys(SK)) {
  if (PLUG.has(k)) continue;
  const [cc, cx, ge, cu, oc] = OWN[k];
  SK[k][0] = [cc, cx, ge, cu || cc || cx ? 1 : 0, oc || cc ? 1 : 0];
}
const VIA = (k, i) => (OWN[k][i] || !SK[k][0][i] ? null : i === 3 ? (OWN[k][0] ? '~/.claude/skills' : '~/.codex/skills') : '~/.claude/skills');
const cnt = (n) => SK[n][0].reduce((a, b) => a + b, 0);
// monogram key -> agent name (all 20). A real mark is used when vendor/marks.json has one for the name;
// otherwise a neutral first-letter tile. One treatment for every agent, no brand colours.
// The ten supported agents (multi-CLI spec MC4, ledger ND28). GE keeps its key; the tool is Antigravity CLI, which reads ~/.gemini.
const NAME = { CC: 'Claude Code', CX: 'Codex', GE: 'Antigravity CLI', CU: 'Cursor CLI', OC: 'OpenCode', CO: 'Copilot CLI', QW: 'Qwen Code', GO: 'Goose', CL: 'Cline CLI', DR: 'Droid' };
const marksFile = join(here, '..', 'vendor', 'marks.json');
const MARKS = existsSync(marksFile) ? JSON.parse(readFileSync(marksFile, 'utf8')) : {};
// The mark file is keyed by product; the CLI of a product uses the product's mark. Antigravity CLI, Codex, Goose and Droid have none.
if (MARKS.Cursor) MARKS['Cursor CLI'] = MARKS.Cursor;
if (MARKS.Cline) MARKS['Cline CLI'] = MARKS.Cline;
const chip = (key, has) => {
  const name = NAME[key];
  const m = MARKS[name];
  const state = has === null ? '' : has ? ', installed' : ', not installed';
  const glyph = m ? `<svg viewBox="0 0 24 24" width="13" height="13" fill="currentColor" aria-hidden="true"><path d="${m.path}"/></svg>` : name[0];
  return `<i class="ag${has === false ? '' : ' on'}${m ? '' : ' mono'}" title="${name}${state}">${glyph}</i>`;
};
const who = (key) => `${chip(key, null)}`;
const strip = (n) => `<span class="strip">${SK[n][0].map((h, i) => chip(AG[i][0], !!h)).join('')}</span>`;
const instRow = (skill, i, { path = true, act = true } = {}) => {
  const has = SK[skill][0][i];
  const [m, nm, dir] = AG[i];
  const action = !act ? '' : has ? `<span class="row-act">${I('trash', 14)}</span>` : `<span class="mini-add">${I('plus', 12)}Add</span>`;
  return `<li class="${has ? '' : 'miss'}">${chip(m, !!has)}<div><strong>${nm}</strong>${has && path ? `<code class="wrap">${dir}/${skill}</code>` : ''}</div>${action}</li>`;
};
const inst = (skill, opts) => `<ul class="inst">${AG.map((_, i) => instRow(skill, i, opts)).join('')}</ul>`;

const nav = (key, icon, label, em, active, extra = '') =>
  `<a class="${active === key ? 'on' : ''}">${I(icon, 17)}<span>${label}</span><em>${em}</em>${extra}</a>`;
const sidebar = (active) => `
<aside class="side">
  <div class="lights"><i style="background:#FF5F57"></i><i style="background:#FEBC2E"></i><i style="background:#28C840"></i></div>
  <div class="brand">
    <span class="logo"><svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round"><circle cx="12" cy="12" r="3.2" fill="#fff" stroke="none"/><path d="M4.5 16.5c-2-3.5 1-9 6-11.5"/><path d="M19.5 7.5c2 3.5-1 9-6 11.5"/></svg></span>
    <span class="brand-name">SpaceVibe</span>
    <span class="brand-toggle">${I('panel', 16)}</span>
  </div>
  <div class="side-search">${I('search', 15)}<span>Search…</span><kbd>⌘K</kbd></div>
  <nav>
    ${nav('inbox', 'inbox', 'Inbox', '12', active)}
    <div class="nav-label">Equipment</div>
    ${nav('skills', 'layers', 'Skills', '14', active)}
    ${nav('subagents', 'bot', 'Subagents', '6', active)}
    ${nav('hooks', 'plug', 'Hooks', '9', active)}
    ${nav('rules', 'book', 'Rules', '21', active)}
    <div class="nav-label">Upkeep</div>
    ${nav('clean', 'sparkle', 'Clean', '780 MB', active)}
    ${nav('limits', 'gauge', 'Limits', '77% left', active)}
    ${nav('activity', 'activity', 'Activity', '1 running', active, '<b class="dot g"></b>')}
    <div class="nav-label">Setup</div>
    ${nav('agents', 'terminal', 'Agents', '6 tracked', active)}
  </nav>
  <div class="side-foot">
    <div class="side-status">${I('clock', 16)}<span>Usage · last 24 days</span><b class="dot g"></b></div>
    <div class="ws">
      <span class="ws-text"><span class="strip">${AG.map((a) => chip(a[0], null)).join('')}</span><small>5 pinned · 6 tracked · 7 found</small></span>
      ${I('chevrons', 14)}
    </div>
  </div>
</aside>`;

// Kind marks (decisions.md O7, applied by the owner): the page's sidebar icon beside the page title, the same
// icon before the selected item's name in the right panel, and the kind word leading the panel sub-line.
const KIND = { skills: ['layers', 'Skill'], subagents: ['bot', 'Subagent'], hooks: ['plug', 'Hook'], rules: ['book', 'Rules'], agents: ['terminal', ''] };
const kindify = (body, active) => {
  const k = KIND[active];
  if (!k || /class="kind-ic"/.test(body) || /class="list"/.test(body) || /class="table five"/.test(body)) return body; // dropped options A and B stay as they were
  let b = body.replace(/<h1>([^<]+)<\/h1>/, `<h1><span class="kind-ic">${I(k[0], 18)}</span>$1</h1>`);
  if (!k[1] || b.includes('Review removal')) return b;
  return b
    .replace(/<div class="rail-title"><h2/, `<div class="rail-title"><span class="kind-tile" title="${k[1]}">${I(k[0], 15)}</span><h2`)
    .replace(/(<div class="rail-title">(?:(?!<\/div>)[\s\S])*)<\/div>/, `$1<span class="rail-x" title="Close, back to the task lists">${I('x', 15)}</span></div>`)
    .replace(/<p class="rail-sub">(.)/, (m, c) => `<p class="rail-sub">${k[1]} · ${c.toLowerCase()}`)
    .replace('most used skill ·', 'most used ·');
};
const page = (title, body0, active = 'skills', extraCss = '', body = kindify(body0, active)) => `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=1440"><title>${title}</title>
<style>
${fonts}
${css}
${extraCss}
/* O1 on every page, after page css so a page cannot lose it */
.all li.on,.rl-list li.on,.rl-codex-list li.on{box-shadow:inset 0 0 0 1px var(--accent) !important;border-radius:9px}
.all-card.picking .all li.on{box-shadow:none !important}
</style></head>
<body><div class="app">${sidebar(active)}<main class="main">${body}</main></div></body></html>
`;

const head = (sub, tools, title = 'Skills', search = 'Search skills') => `
<header class="head">
  <div><h1>${title}</h1><p>${sub}</p></div>
  <div class="tools"><label class="field">${I('search', 16)}<span>${search}</span></label>${tools}</div>
</header>`;
const btn = (icon, label, cls = '') => `<button class="btn ${cls}">${icon ? I(icon, 16) : ''}<span>${label}</span></button>`;
const pill = (label, on = false) => `<span class="pill${on ? ' on' : ''}">${label}</span>`;
const drop = (label) => `<span class="pill drop">${label}${I('chevDown', 14)}</span>`;
const badge = (label, tone = 'grey', icon = '') => `<span class="badge ${tone}">${icon ? I(icon, 12) : ''}${label}</span>`;
const MAX = 67;

/* ───────────────────────── A · decision queue ───────────────────────── */
const tileA = (icon, tone, label, value, unit) => `
<div class="tile"><span class="tile-ic ${tone}">${I(icon, 20)}</span><div><small>${label}</small><p><strong>${value}</strong><span>${unit}</span></p></div></div>`;
const itemA = ({ name, extra = '', right = '', badges = '', on = false, icon = 'file' }) => `
<article class="item${on ? ' on' : ''}">
  <span class="item-ic">${I(icon, 16)}</span>
  <div class="item-body">
    <div class="item-top"><h3>${name}</h3>${right ? `<span class="item-time">${I('clock', 14)}${right}</span>` : ''}</div>
    <p class="item-meta">${strip(name)}<span>${cnt(name)} of 5${extra}</span></p>
    <p class="item-line"><span>Sessions</span><b>${SK[name][1]}</b>${badges}</p>
  </div>
</article>`;

const bodyA = `
${head('Skills nobody has called in 24 days of logs, waiting for a keep or a remove', btn('listChecks', 'Select') + btn('sliders', 'Oldest first'))}
<section class="tiles">
  ${tileA('moon', 'amber', 'Never used', '4', 'skills')}
  ${tileA('columns', 'violet', 'Missing somewhere', '11', 'skills')}
  ${tileA('flame', 'green', 'Most used · lint-fixer', '67', 'sessions')}
  ${tileA('layers', 'teal', 'Installed', '14', 'skills')}
</section>
<div class="filters">
  ${pill('Never used · 4', true)}${pill('Missing somewhere · 11')}${pill('In use · 9')}${pill('All · 14')}
  <span class="gap"></span>${drop('All 5 agents')}${drop('Any origin')}
</div>
<div class="split-a">
  <div class="list">
    ${itemA({ name: 'pdf-extract', right: '41 days', on: true })}
    ${itemA({ name: LONG, right: '63 days' })}
    ${itemA({ name: 'release-notes', right: '2 hours', badges: badge('Too new to judge', 'amber') })}
    ${itemA({ name: 'brand-voice', extra: ' · from a plugin', badges: badge('Open only', 'grey', 'lock'), icon: 'lock' })}
    <div class="list-foot">${I('circleCheck', 16, 'g')}<span>9 skills in use · 1 with no usage on record</span>${I('chevRight', 16)}</div>
  </div>
  <section class="detail">
    <div class="d-head">
      <div class="d-title">
        <h2>pdf-extract</h2>
        <p><span class="tag">2 of 5</span>Added 41 days ago</p>
      </div>
      <div class="d-actions">${btn('bookmark', 'Keep')}${btn('folder', 'Reveal in Finder')}${btn('trash', 'Remove from 2 agents', 'primary')}</div>
    </div>
    <div class="chips">
      <span class="chip"><b class="dot a"></b>0 sessions in 24 days</span>
      <span class="chip"><b class="dot g"></b>In 2 of 5 agents</span>
      <span class="chip"><b class="dot g"></b>Editable</span>
    </div>
    <div class="d-body">
      <div class="d-main">
        <div class="inner">
          <div class="inner-head"><h4>What it does</h4>${badge('Never used', 'amber')}</div>
          <p class="prose">Pulls text, tables and form fields out of PDF files and hands them to the agent as clean Markdown. Triggers when a prompt names a PDF, a scanned form or a table to extract, and writes the result next to the source file.</p>
          <div class="inner-head sub"><h4>SKILL.md</h4><a class="link">Open ${I('arrowUpRight', 14)}</a></div>
<pre class="code"><span class="c-dim">---</span>
<span class="c-key">name:</span> pdf-extract
<span class="c-key">description:</span> Extracts text and tables from PDF files as Markdown.
<span class="c-key">allowed-tools:</span> Read, Write, Bash(pdftotext:*)
<span class="c-dim">---</span>
<span class="c-head"># pdf-extract</span>
Use when a prompt names a PDF, a scanned form or a table.
Write the result next to the source file.</pre>
          <div class="note">${I('info', 16)}<p>Removing moves 2 folders to the Trash. ⌘Z brings them back.</p></div>
        </div>
      </div>
      <aside class="d-side">
        <div class="h-row"><h4>Installed in</h4><a class="link hi">Add to all 3</a></div>
        ${inst('pdf-extract')}
        <ul class="links tail"><li><span>1 more tracked agent, not pinned</span>${I('chevRight', 14)}</li></ul>
        <dl class="kv">
          <div><dt>Sessions · 24 days</dt><dd>0</dd></div>
          <div><dt>Added</dt><dd>41 days ago</dd></div>
          <div><dt>Allowed tools</dt><dd>Read, Write, Bash</dd></div>
        </dl>
      </aside>
    </div>
  </section>
</div>`;

/* ───────────────────────── B · coverage table ───────────────────────── */
const tileB = (icon, label, value, unit, sub, tone = '') => `
<div class="tile stack"><small>${I(icon, 15)}${label}</small><p><strong>${value}</strong><span>${unit}</span></p><em class="${tone}">${sub}</em></div>`;
const rowB = ({ name, flag = '', on = false, checked = false, locked = false }) => {
  const [has, n] = SK[name];
  const cells = has
    .map((h, i) => `<span class="td c-ag">${h ? chip(AG[i][0], true) : locked ? chip(AG[i][0], false) : `<span class="cell-add2" title="Add to ${AG[i][1]}">${chip(AG[i][0], false)}${I('plus', 12)}</span>`}</span>`)
    .join('');
  return `
<div class="tr${on ? ' on' : ''}">
  <span class="td c-check">${locked ? `<span class="lockbox">${I('lock', 13)}</span>` : `<span class="cb${checked ? ' on' : ''}">${checked ? I('check', 12) : ''}</span>`}</span>
  <span class="td c-name"><span class="nm">${name}</span>${flag}</span>
  ${cells}
  <span class="td c-use">${n === null ? '<span class="unknown">Not known</span>' : `<b>${n}</b><span class="bar"><i style="width:${Math.max(n ? 6 : 0, Math.round((n / MAX) * 100))}%"></i></span>`}</span>
</div>`;
};

const bodyB = `
${head('Which of your pinned agents has each skill, and where one is missing', btn('filter', 'Filters') + btn('sliders', 'Gaps first'))}
<section class="tiles">
  ${tileB('circleCheck', 'In all 5 agents', '3', 'skills', 'Nothing to do', 'g')}
  ${tileB('columns', 'Missing somewhere', '11', 'skills', '30 gaps to fill', 'v')}
  ${tileB('terminal', 'In one agent only', '2', 'skills', '1 Claude Code · 1 Codex')}
  ${tileB('layers', 'Installed', '14', 'skills', 'Across 5 pinned agents')}
</section>
<div class="filters">
  ${pill('All · 14', true)}${pill('Missing somewhere · 11')}${pill('In all 5 · 3')}${pill('Never used · 4')}
  <span class="gap"></span>
  ${drop('5 pinned agents')}
  <span class="sel-count">2 selected</span><button class="btn sm ghost"><span>Clear</span></button><button class="btn sm">${I('trash', 15)}<span>Review removal</span></button>
</div>
<div class="split-b">
  <section class="table five">
    <div class="tr th">
      <span class="td c-check"><span class="cb mixed"><i></i></span></span>
      <span class="td c-name">Skill</span>${AG.map((a) => `<span class="td c-ag" title="${a[1]}">${chip(a[0], null)}<span>${a[1]}</span></span>`).join('')}<span class="td c-use">Sessions</span>
    </div>
    ${rowB({ name: 'screenshot-diff' })}
    ${rowB({ name: LONG, flag: badge('Never used', 'amber'), on: true, checked: true })}
    ${rowB({ name: 'test-scaffold' })}
    ${rowB({ name: 'review-pr' })}
    ${rowB({ name: 'pdf-extract', flag: badge('Never used', 'amber'), checked: true })}
    ${rowB({ name: 'brand-voice', flag: badge('Plugin', 'grey'), locked: true })}
    ${rowB({ name: 'checkout-flows', flag: badge('Plugin', 'grey'), locked: true })}
    ${rowB({ name: 'tidy-imports' })}
    ${rowB({ name: 'api-docs' })}
    ${rowB({ name: 'sql-explain' })}
    ${rowB({ name: 'commit-helper' })}
    ${rowB({ name: 'lint-fixer' })}
    ${rowB({ name: 'db-seed' })}
    ${rowB({ name: 'release-notes', flag: badge('Too new', 'grey') })}
  </section>
  <aside class="panel">
    <div class="panel-top"><span>Skill</span>${I('x', 16)}</div>
    <h2 class="wrap">${LONG}</h2>
    <div class="badges">${badge('In 1 of 5 agents', 'violet')}${badge('Never used', 'amber')}</div>
    <button class="btn primary wide">${I('copyPlus', 16)}<span>Add to all 4</span></button>
    <div class="btn-row">${btn('bookmark', 'Keep')}${btn('trash', 'Remove')}</div>
    <div class="h-row"><h4>Installed in</h4><span class="muted-s">or pick one below</span></div>
    ${inst(LONG)}
    <dl class="kv">
      <div><dt>Sessions · 24 days</dt><dd>0</dd></div>
      <div><dt>Added</dt><dd>63 days ago</dd></div>
    </dl>
    <ul class="links two">
      <li>${I('file', 15)}<span>Open SKILL.md</span></li>
      <li>${I('folder', 15)}<span>Reveal in Finder</span></li>
    </ul>
  </aside>
</div>`;

/* ───────────────────────── C · all skills, ranked (decisions.md D1–D9) ───────────────────────── */
const rank = ['lint-fixer', 'commit-helper', 'test-scaffold', 'tidy-imports', 'review-pr', 'screenshot-diff', 'db-seed', 'api-docs', 'sql-explain'];
const ORDER = [...rank, 'pdf-extract', LONG, 'release-notes', 'brand-voice', 'checkout-flows'];
const WORTH = new Set(['test-scaffold', 'tidy-imports', 'review-pr']); // S12 on the reach of D25: used 20+ times and some pinned agent cannot read it
const PLUGIN = new Set(['brand-voice', 'checkout-flows']);
const MARK = {
  'release-notes': ['clock', 'Added 2 hours ago, too new to judge'],
  'brand-voice': ['lock', 'From a plugin, open only'],
  'checkout-flows': ['lock', 'From a plugin, open only'],
};
// st: { sel: selected skill or null, checked: Set of ticked skills or null (null = not in select mode) }
const rowAll = (st) => (name, i) => {
  const n = SK[name][1];
  const ranked = n > 0;
  const mk = MARK[name] ? `<span class="mk" title="${MARK[name][1]}">${I(MARK[name][0], 13)}</span>` : '';
  const box = !st.checked ? '' : PLUGIN.has(name) ? '<span class="cb dis" title="From a plugin: it can be opened, not removed"></span>' : `<span class="cb${st.checked.has(name) ? ' on' : ''}">${st.checked.has(name) ? I('check', 12) : ''}</span>`;
  const cls = [st.sel === name || (st.checked && st.checked.has(name)) ? 'on' : '', ranked ? '' : 'idle', WORTH.has(name) ? 'worth' : ''].join(' ');
  return `
<li class="${cls}" title="${name}">${box}<span class="num${ranked ? (i < 3 ? ' r' + (i + 1) : '') : ' none'}">${ranked ? i + 1 : ''}</span><span class="r-name"><span class="nm">${name}</span>${mk}</span>${strip(name)}<span class="r-bar">${ranked ? `<i style="width:${(n / MAX) * 100}%"></i>` : ''}</span><b${n === null ? ' title="Sessions not known"' : ''}>${n === null ? '–' : n}</b></li>`;
};

const rowAct = (name, sub, right) => `
<li title="${name}"><div class="a-text"><strong>${name}</strong><small>${sub}</small></div><div class="a-right">${right}</div></li>`;
const sbtn = (label, icon = '', cls = '', caret = false) => `<button class="btn sm ${cls}">${icon ? I(icon, 14) : ''}<span>${label}</span>${caret ? I('chevDown', 13) : ''}</button>`;
const ibtn = (icon, title) => `<button class="btn sm icon" title="${title}">${I(icon, 15)}</button>`;
const addRow = (name) => rowAct(name, `${strip(name)}<span>${SK[name][1]} sessions</span>`, sbtn('Add to', 'plus', '', true));

// Right column: one continuous panel (S27). Sections split by hairlines; the action group sits at the bottom.
const panel = (sections, actions) => `
  <aside class="rail one"><section class="card">
    ${sections.map((s) => `<div class="sec">${s}</div>`).join('')}
    ${actions ? `<div class="sec actions">${actions}</div>` : ''}
  </section></aside>`;
const titleSec = (name, sub, rankNo) => `
      <div class="rail-title"><h2 class="wrap">${name}</h2>${rankNo ? `<span class="num r${rankNo <= 3 ? rankNo : ''}">${rankNo}</span>` : ''}</div>
      <p class="rail-sub">${sub}</p>`;
const instSec = (name, act) => `
      <div class="card-head"><h4>Installed in</h4><span>${cnt(name)} of 5</span></div>
      ${inst(name, { path: false, act })}`;

// One block per selected skill: two or three key figures, then one row per pinned agent
// (installed or not, its sessions when a split is on record, and the action for that agent).
const SPLIT = { 'lint-fixer': [40, 27, null, null, null] };
const ADDED = { 'pdf-extract': '41 days ago', [LONG]: '63 days ago', 'release-notes': '2 hours ago' };
const agentBlock = (name, act) => {
  const [has, n] = SK[name];
  const split = SPLIT[name];
  const top = Math.max(...(split || [0]).map((v) => v || 0), 1);
  const stat = (label, value, unit) => `<div><small>${label}</small><p><strong>${value}</strong><span>${unit}</span></p></div>`;
  const rows = AG.map((a, i) => {
    const use = !split ? '' : split[i] === null ? '<span class="a-use none" title="No per-agent count on record">–</span>' : `<span class="a-use"><span class="bar"><i style="width:${(split[i] / top) * 100}%"></i></span><b>${split[i]}</b></span>`;
    const via = VIA(name, i);
    // D26: copies are never hidden. An agent that reads the same skill from several folders says so.
    const copies = PLUG.has(name) ? 1 : i === 3 ? OWN[name][3] + OWN[name][0] + OWN[name][1] : i === 4 ? OWN[name][4] + OWN[name][0] : OWN[name][i];
    const src = !has[i] ? '' : copies > 1 ? `<span class="a-src dup" title="${a[1]} loads this skill from ${copies} folders; SpaceVibe does not keep copies in sync">reads ${copies} copies</span>` : via ? `<span class="a-src" title="${a[1]} loads this folder too; there is no copy of its own">reads <code>${via}</code></span>` : PLUG.has(name) ? '<span class="a-src">from a plugin</span>' : '<span class="a-src">own folder</span>';
    const action = !act ? '' : has[i] ? (via || PLUG.has(name) ? '<span class="row-act none"></span>' : `<span class="row-act" title="Remove the folder in ${a[1]}">${I('trash', 14)}</span>`) : PLUG.has(name) ? '' : `<span class="mini-add${WORTH.has(name) ? '' : ' plain'}">${I('plus', 12)}Add</span>`;
    return `<li class="${has[i] ? '' : 'miss'}">${chip(a[0], !!has[i])}<span class="a-name">${a[1]}</span>${src}${use}${action}</li>`;
  }).join('');
  return `<div class="stats">${stat('Sessions · last 24 days', n, 'sessions')}${stat('Available in', cnt(name), 'of 5 agents')}${ADDED[name] ? stat('Added', ADDED[name].replace(' ago', ''), 'ago') : ''}</div>
      <div class="a-head"><span>Agent</span>${split ? '<span>Sessions</span>' : ''}</div>
      <ul class="agents${act ? ' act' : ''}">${rows}</ul>`;
};
const cols = (a, b) => `<div class="cols"><div>${a}</div><div>${b}</div></div>`;
const railLint = panel(
  [
    titleSec('lint-fixer', 'Most used skill · editable', 1),
    agentBlock('lint-fixer', true),
  ],
  `${sbtn('Open SKILL.md', 'file', 'primary')}<span class="gap"></span>${ibtn('folder', 'Reveal in Finder')}${ibtn('trash', 'Remove')}`,
);
const railUnused = panel(
  [
    titleSec('pdf-extract', 'Never used · editable'),
    `<p class="prose flush">Pulls text, tables and form fields out of PDF files and hands them to the agent as clean Markdown. Triggers when a prompt names a PDF, a scanned form or a table to extract, and writes the result next to the source file.</p>`,
    agentBlock('pdf-extract', true),
    `<ul class="links disclose"><li>${I('file', 15)}<span>SKILL.md</span><em>8 lines</em>${I('chevDown', 14)}</li></ul>`,
  ],
  `${sbtn('Remove 2 folders', 'trash', 'primary')}${sbtn('Keep', 'bookmark')}<span class="gap"></span>${ibtn('file', 'Open SKILL.md')}${ibtn('folder', 'Reveal in Finder')}`,
);
const railAdd = panel(
  [
    titleSec('test-scaffold', 'Worth adding · editable', 3),
    agentBlock('test-scaffold', true),
  ],
  `${sbtn('Add to 2 agents', 'plus', 'primary')}<span class="gap"></span>${ibtn('file', 'Open SKILL.md')}${ibtn('folder', 'Reveal in Finder')}${ibtn('trash', 'Remove')}`,
);
const railIdle = panel(
  [
    `<div class="card-head"><h4>Never used</h4><span>4 skills</span></div>
      <ul class="acts">
        ${rowAct('pdf-extract', `${strip('pdf-extract')}<span>added 41 days ago</span>`, sbtn('Keep') + sbtn('Remove'))}
        ${rowAct(LONG, `${strip(LONG)}<span>added 63 days ago</span>`, sbtn('Keep') + sbtn('Remove'))}
        ${rowAct('release-notes', `${strip('release-notes')}<span>added 2 hours ago</span>`, badge('Too new', 'grey', 'clock'))}
        ${rowAct('brand-voice', `${strip('brand-voice')}`, badge('Open only', 'grey', 'lock'))}
      </ul>`,
    `<div class="card-head"><h4>Worth adding</h4><span>3 of 9 missing somewhere</span></div>
      <ul class="acts worth">
        ${['test-scaffold', 'tidy-imports', 'review-pr'].map(addRow).join('')}
      </ul>
      <ul class="links tail seeall"><li><span>See all 9 skills that are missing somewhere</span>${I('chevRight', 14)}</li></ul>`,
  ],
  '',
);
const railSelect = panel(
  [
    `<div class="rail-title"><h2>Review removal</h2></div>
      <p class="rail-sub">2 skills selected</p>`,
    `<ul class="acts">
        ${rowAct('pdf-extract', `${strip('pdf-extract')}<span>2 folders · 4 agents read them</span>`, ibtn('x', 'Take out of the selection'))}
        ${rowAct(LONG, `${strip(LONG)}<span>1 folder · 3 agents read it</span>`, ibtn('x', 'Take out of the selection'))}
      </ul>`,
    `<div class="note">${I('info', 16)}<p>3 folders move to the Trash. Every agent that reads them loses the skill, also Cursor CLI and OpenCode. ⌘Z brings them back.</p></div>`,
  ],
  `${sbtn('Move 3 folders to Trash', 'trash', 'primary')}${sbtn('Cancel')}`,
);

const bodyC = (rail, st) => `
${head('Every skill you have, which agents carry it, and how many sessions used it in 24 days', st.checked ? btn('check', 'Done') : btn('listChecks', 'Select'))}
<section class="tiles">
  ${tileB('layers', 'Installed', '14', 'skills', 'Across 5 pinned agents')}
  ${tileB('activity', 'In use', '9', 'of 14', '4 never used · 1 not known')}
  ${tileB('moon', 'Never used', '4', 'skills', '2 ready to decide')}
  ${tileB('copyPlus', 'Worth adding', '3', 'skills', '20+ sessions, missing somewhere', 'v')}
</section>
<div class="filters">
  ${pill('All · 14', true)}${pill('In use · 9')}${pill('Never used · 4')}${pill('Worth adding · 3')}
  <span class="gap"></span>${drop('All agents')}
</div>
<div class="split-c">
  <section class="card all-card${st.checked ? ' picking' : ''}">
    <div class="card-head"><h4>All skills · most used first</h4><span>Sessions · last 24 days</span></div>
    <ol class="all">${ORDER.map(rowAll(st)).join('')}</ol>
  </section>
  ${rail}
</div>`;
const C_STATES = [
  ['skills-c', 'lint-fixer selected', railLint, { sel: 'lint-fixer' }],
  ['skills-c-idle', 'nothing selected', railIdle, {}],
  ['skills-c-unused', 'a never-used skill selected', railUnused, { sel: 'pdf-extract' }],
  ['skills-c-add', 'a worth-adding skill selected', railAdd, { sel: 'test-scaffold' }],
  ['skills-c-select', 'selecting several to remove', railSelect, { checked: new Set(['pdf-extract', LONG]) }],
];

writeFileSync(join(out, 'skills-a.html'), page('SpaceVibe · Skills · A', bodyA));
writeFileSync(join(out, 'skills-b.html'), page('SpaceVibe · Skills · B', bodyB));
for (const [file, label, rail, st] of C_STATES) writeFileSync(join(out, file + '.html'), page('SpaceVibe · Skills · C · ' + label, bodyC(rail, st)));

// Extra pages: every src/pages/*.mjs default-exports (lib) => [{ file, title, active, body, css }].
// One page per file, so pages can be drawn in parallel without touching this file or base.css.
const lib = { I, P, AG, NAME, SK, LONG, cnt, chip, strip, inst, head, btn, pill, drop, badge, tileB, panel, sbtn, ibtn, rowAct, titleSec };
const pagesDir = join(here, 'pages');
const extra = [];
const bodies = {};
if (existsSync(pagesDir)) {
  for (const f of readdirSync(pagesDir).filter((x) => x.endsWith('.mjs')).sort()) {
    // A page that fails to load must not stop the others: pages are drawn in parallel.
    try {
      const mod = await import(pathToFileURL(join(pagesDir, f)).href + '?t=' + Date.now());
      for (const p of mod.default(lib)) {
        writeFileSync(join(out, p.file + '.html'), page(p.title, p.body, p.active, p.css || ''));
        extra.push(p.file);
        bodies[p.file] = p;
      }
    } catch (e) {
      console.error('PAGE FAILED ' + f + ': ' + e.message);
    }
  }
}

console.log('built a b c agents-config', extra.join(' '));
