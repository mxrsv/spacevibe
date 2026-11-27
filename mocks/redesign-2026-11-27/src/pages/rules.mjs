// Rules · Claude Code permission files (21 rules in 5 files) + Codex read-only summary.
// Facts only from data.md "Rules (21 in Claude Code; Codex is a summary)". Skeleton and parts from system.md.
// Rules have no usage: no sessions, no meter, no rank, no "unused". Each file is its own list; nothing is merged.

// [id, name, scope, path shown in the panel, rules[]]; a rule = [verdict, text, wide]
const FILES = [
  ['global', 'Global', 'all projects', '~/.claude/settings.json', [
    ['allow', 'Read(*)', true],
    ['allow', 'Bash(git status:*)'],
    ['allow', 'Bash(git diff:*)'],
    ['allow', 'Bash(pnpm run:*)'],
    ['allow', 'Bash(node:*)'],
    ['allow', 'WebFetch(domain:github.com)'],
    ['ask', 'Bash(git push:*)'],
    ['ask', 'Bash(vercel:*)'],
    ['deny', 'Bash(rm -rf:*)'],
    ['deny', 'Read(.env*)'],
    ['deny', 'Edit(~/.ssh/**)'],
  ]],
  ['bench', 'spacevibe-bench', 'shared', 'spacevibe-bench/.claude/settings.json', [
    ['allow', 'Bash(pnpm tsc:*)'],
    ['allow', 'Bash(pnpm test:*)'],
  ]],
  ['api', 'spacevibe-api', 'shared', 'spacevibe-api/.claude/settings.json', [
    ['deny', 'Bash(prisma migrate reset:*)'],
  ]],
  ['academy', 'spacevibe-academy', 'shared', 'spacevibe-academy/.claude/settings.json', [
    ['allow', 'Read', true],
    ['allow', 'Edit', true],
    ['ask', 'Bash'],
    ['ask', 'WebFetch'],
    ['ask', 'WebSearch'],
    ['deny', 'Bash(git push *)'],
  ]],
  ['academy-local', 'spacevibe-academy', 'local', 'spacevibe-academy/.claude/settings.local.json', [
    ['allow', 'Bash(pnpm dev)'],
  ]],
];
const SEL = 'academy'; // the file with the most parts: wide allows, all three verdicts, 6 rules (fits without scrolling)

// Capability values per file: engine output (golden), not derived. 'mixed' cannot be set; open = amber unlock on that cell.
const CAPS = {
  academy: [['Read', 'allow'], ['Edit', 'allow'], ['Run', 'ask'], ['Network', 'ask'], ['Push', 'deny'], ['Secrets', 'allow', 'Opened by the wide allow Read']],
  global: [['Read', 'allow'], ['Edit', 'mixed'], ['Run', 'mixed'], ['Network', 'mixed'], ['Push', 'ask'], ['Secrets', 'deny']],
};

const count = (rules, v) => rules.filter((r) => r[0] === v).length;
const wideOf = (rules) => rules.filter((r) => r[0] === 'allow' && r[2]);

export default ({ I, P, chip, head, btn, pill, drop, badge, tileB, panel, sbtn }) => {
  P.unlock = '<rect width="18" height="11" x="3" y="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 9.9-1"/>';

  const all = FILES.flatMap((f) => f[4]);
  const total = all.length; // 21
  const nAllow = count(all, 'allow'); // 11
  const nAsk = count(all, 'ask'); // 5
  const nDeny = count(all, 'deny'); // 5
  const wide = FILES.flatMap((f) => wideOf(f[4]).map((r) => ({ file: f, rule: r }))); // 3
  const filesWithWide = FILES.filter((f) => wideOf(f[4]).length).length; // 2

  const VERDICT = { allow: 'Allow', ask: 'Ask', deny: 'Deny' };
  const label = (f) => (f[0] === 'global' ? 'Global' : `${f[1]} · ${f[2]}`);
  const plural = (n, one, many) => `${n} ${n === 1 ? one : many}`;

  /* ───────── list: one row per file ───────── */
  const fileRow = (selId) => (f) => {
    const [, name, scope, , rules] = f;
    const nw = wideOf(rules).length;
    const fig = (v) => {
      const n = count(rules, v);
      return `<span class="rl-fig${n ? '' : ' zero'}">${n}</span>`;
    };
    return `
<li class="${f[0] === selId ? 'on' : ''}" title="${label(f)} · ${rules.length} rules">
  <span class="f-name"><span class="nm">${name}</span><span class="sc">${scope}</span></span>
  <b class="f-n">${rules.length}</b>${fig('allow')}${fig('ask')}${fig('deny')}
  <span class="f-wide"${nw ? ` title="${plural(nw, 'wide allow', 'wide allows')}"` : ''}>${nw ? `${I('unlock', 13)}${nw}` : ''}</span>
</li>`;
  };
  const codexRow = (selId) => `
<li class="ro${selId === 'codex' ? ' on' : ''}" title="Codex · read-only summary">
  <span class="f-name">${chip('CX', null)}<span class="nm">Codex</span><span class="mk" title="Read-only summary">${I('lock', 13)}</span></span>
</li>`;

  /* ───────── right panel, a file selected ───────── */
  const stat3 = (lbl, value, unit) => `<div><small>${lbl}</small><p><strong>${value}</strong><span>${unit}</span></p></div>`;
  // rows visible without scrolling; a file with more rules scrolls inside .scroll-y (S49)
  const FIT = 6;
  const dd = (v) => `<button class="rl-dd" title="Change verdict"><span>${VERDICT[v]}</span>${I('chevDown', 13)}</button>`;
  const ruleRow = ([v, text, w]) => `
<li>${dd(v)}<code class="rl-rule" title="${text}">${text}</code>${w ? badge('Wide', 'amber', 'unlock') : ''}<span class="row-act" title="Remove rule">${I('trash', 14)}</span></li>`;
  const FULL = { Read: 'Read files', Edit: 'Edit files', Run: 'Run commands', Network: 'Network', Push: 'Push and deploy', Secrets: 'Secrets (.env)' };
  const capCell = ([name, v, why]) => `<div class="rl-cap" title="${FULL[name]}"><small>${name}${why ? `<span class="why" title="${why}">${I('unlock', 13)}</span>` : ''}</small>${v === 'mixed' ? '<span class="rl-mixed" title="Narrow rules decide this; change them below">Mixed</span>' : dd(v)}</div>`;
  const railFile = (id) => {
    const [, name, scope, path, rules] = FILES.find((f) => f[0] === id);
    const nw = wideOf(rules).length;
    const where = id === 'global' ? 'All projects' : scope === 'shared' ? 'Shared' : 'Local';
    const shownPath = id === 'global' ? path : path.replace(name + '/', '');
    const scrolls = rules.length > FIT;
    const list = `<ul class="rl-rules">${rules.map(ruleRow).join('')}</ul>`;
    return panel(
      [
        `<div class="rail-title"><h2 class="wrap">${name}</h2></div>
      <p class="rail-sub">${where} · <code>${shownPath}</code></p>`,
        `<div class="stats rl-stats">
        ${stat3('Rules', rules.length, 'in this file')}
        ${stat3('Wide allows', nw, nw === 1 ? 'rule' : 'rules')}
        <div><small>Allow · ask · deny</small><p><strong>${count(rules, 'allow')}</strong><strong>${count(rules, 'ask')}</strong><strong>${count(rules, 'deny')}</strong></p></div>
      </div>`,
        ...(CAPS[id] ? [`<div class="card-head"><h4>What this file permits</h4></div>
      <div class="rl-caps">${CAPS[id].map(capCell).join('')}</div>`] : []),
        `<div class="card-head"><h4>Rules in this file</h4><span>${rules.length}</span></div>
      ${scrolls ? `<div class="scroll-y rl-scroll">${list}</div>` : list}`,
      ],
      `${nw ? sbtn(`Change ${plural(nw, 'wide allow', 'wide allows')} to ask`, '', 'primary') : ''}${sbtn('Add rule', nw ? 'plus' : 'plus', nw ? '' : 'primary')}`,
    );
  };

  /* ───────── right panel, nothing selected ───────── */
  const taskRow = ({ file, rule }) => `
<li title="${rule[1]} · ${label(file)}"><div class="a-text"><strong><code>${rule[1]}</code></strong><small>${label(file)}</small></div><div class="a-right">${sbtn('Change to ask')}</div></li>`;
  const railIdle = panel(
    [
      `<div class="card-head"><h4>Wide allows</h4><span>${wide.length} rules</span></div>
      <ul class="acts">${wide.map(taskRow).join('')}</ul>`,
    ],
    '',
  );

  /* ───────── right panel, the Codex row selected: read-only, no action group ───────── */
  const kv = (k, v) => `<div><dt>${k}</dt><dd>${v}</dd></div>`;
  const railCodex = panel(
    [
      `<div class="rail-title"><h2>Codex</h2></div>
      <p class="rail-sub">Read-only summary</p>`,
      `<dl class="kv flush rl-codex">
        ${kv('Approval policy', '<code>on-request</code>')}
        ${kv('Sandbox', '<code>workspace-write</code>')}
        ${kv('Network', 'Off')}
        ${kv('Trusted projects', '3')}
        ${kv('Command rules', '1 · prompt')}
      </dl>`,
    ],
    '',
  );

  const mkBody = (rail, selId) => `
${head('What Claude Code may do, file by file, and which permissions open a whole tool', btn('listChecks', 'Select'), 'Rules', 'Search rules')}
<section class="tiles">
  ${tileB('book', 'Rules', total, 'in Claude Code', `${nAllow} allow · ${nAsk} ask · ${nDeny} deny`)}
  ${tileB('unlock', 'Wide allows', wide.length, 'rules', 'Read in 2 files · Edit in 1', 'a')}
  ${tileB('file', 'Files', FILES.length, 'rule files', '1 global · 3 shared · 1 local')}
  ${tileB('terminal', 'Codex', 1, 'command rule', 'Read-only summary')}
</section>
<div class="filters">
  ${pill(`All files · ${FILES.length}`, true)}${pill(`With wide allows · ${filesWithWide}`)}${pill('Global · 1')}${pill('Shared · 3')}${pill('Local · 1')}
  <span class="gap"></span>${drop('All agents')}
</div>
<div class="split-c split-rules">
  <section class="card all-card rl-card">
    <div class="card-head"><h4>Rule files</h4><span>Each file stands alone</span></div>
    <div class="rl-head"><span>File</span><span>Rules</span><span>Allow</span><span>Ask</span><span>Deny</span><span></span></div>
    <ol class="rl-list">${FILES.map(fileRow(selId)).join('')}</ol>
    <ol class="rl-list rl-codex-list">${codexRow(selId)}</ol>
    <p class="card-foot">Antigravity CLI, Cursor CLI and OpenCode: rules not supported yet</p>
  </section>
  ${rail}
</div>`;

  const css = `
/* Rules page. List 584px, panel the rest, as on Skills (D11). Verdicts are neutral; amber marks a wide allow only (S48). */
.rl-card{display:flex;flex-direction:column}
.rl-head,.rl-list li{display:grid;grid-template-columns:minmax(0,1fr) 38px 40px 40px 40px 56px;align-items:center;column-gap:10px}
.rl-head{padding:0 10px;margin:0 -10px;height:26px;font-size:12.5px;color:var(--text-3)}
.rl-head span + span{text-align:right}
.rl-list{flex:none}
.rl-list li{flex:none;height:40px;padding:0 10px;margin:0 -10px;border-radius:9px;font-size:13.5px}
.rl-list li + li{box-shadow:0 -1px 0 var(--line)}
.rl-list li.on{background:var(--raised);box-shadow:none}
.rl-list li.on + li{box-shadow:none}
.rl-list li.on .nm{font-weight:500}
.rl-list .f-name{display:flex;align-items:baseline;gap:8px;min-width:0}
.rl-list .nm{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.rl-list .sc{flex:none;font-size:12.5px;color:var(--text-3)}
.rl-list .f-n{text-align:right;font-weight:500}
.rl-fig{text-align:right;color:var(--text-2)}
.rl-fig.zero{color:var(--text-3)}
.rl-list .f-wide{display:flex;align-items:center;justify-content:flex-end;gap:5px;color:var(--amber);font-weight:500}
/* the Codex row: apart from the files, dimmer, a lock after the name, no figures */
.rl-codex-list{margin-top:12px;padding-top:12px;border-top:1px solid var(--line)}
.rl-codex-list li{grid-template-columns:minmax(0,1fr)}
.rl-codex-list .f-name{align-items:center;gap:10px}
.rl-codex-list .nm{color:var(--text-2)}
.rl-codex-list li.on .nm{color:var(--text)}
.rl-codex-list .mk{flex:none;display:flex;color:var(--text-3)}
/* panel */
.split-rules .rail.one .stats{margin:0}
.rl-stats > div:last-child p{gap:0}
.rl-stats strong + strong::before{content:"·";display:inline-block;margin:0 7px;font-weight:400;color:var(--text-3)}
.rail-sub code{font-size:12px;color:var(--text-2)}
.rl-rules li{display:flex;align-items:center;gap:10px;height:38px;border-top:1px solid var(--line)}
.rl-rules li:first-child{border-top:0}
.rl-dd{flex:none;display:inline-flex;align-items:center;justify-content:space-between;gap:6px;width:70px;height:26px;padding:0 7px 0 11px;border:1px solid var(--line-2);border-radius:999px;background:transparent;font-size:12.5px;color:var(--text)}
.rl-dd .ic{color:var(--text-3)}
.rl-rule{flex:1;min-width:0;font-size:12.5px;color:var(--text);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.rl-rules .row-act{padding-top:0;display:grid;place-items:center}
/* capability grid: label above, control below */
.rl-caps{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:0 8px}
.rl-cap .rl-dd{width:auto;gap:3px;padding:0 5px 0 10px}
.rl-cap small{display:flex;align-items:center;gap:6px;margin-bottom:4px;font-size:12.5px;color:var(--text-3);white-space:nowrap}
.rl-cap .why{display:flex;color:var(--amber)}
.rl-mixed{display:flex;align-items:center;height:26px;padding-left:10px;font-size:12.5px;color:var(--text-3)}
/* scroll region: ends above the action group; 8 whole rows plus the cut start of the 9th (S49) */
.rl-scroll{height:${FIT * 38 + 16}px}
.rl-scroll::before{top:6px;height:34%}
.split-rules .rail.one .acts code{font-size:12.5px}
.rl-codex dd{font-weight:400;color:var(--text-2)}
.rl-codex code{font-size:12.5px}
.rl-codex div{padding:9px 0}
.rl-codex div:first-child{padding-top:0}
`;

  return [
    { file: 'rules', title: 'SpaceVibe · Rules · one file selected', active: 'rules', body: mkBody(railFile(SEL), SEL), css },
    { file: 'rules-idle', title: 'SpaceVibe · Rules · nothing selected', active: 'rules', body: mkBody(railIdle, null), css },
    { file: 'rules-global', title: 'SpaceVibe · Rules · global file selected', active: 'rules', body: mkBody(railFile('global'), 'global'), css },
    { file: 'rules-codex', title: 'SpaceVibe · Rules · Codex selected', active: 'rules', body: mkBody(railCodex, 'codex'), css },
  ];
};
