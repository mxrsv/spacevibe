// Subagents page, drawn from the approved Skills page (option C) with the same parts.
// Facts only from data.md "Update 2026-11-27 (2)": the 6 subagents, two CLIs (Claude Code, Codex),
// split of sessions per CLI only for security-reviewer. Decisions applied by analogy: D1 (reading order),
// D4 (little text on rows), D5/D8 (rank + medals), D10 (small buttons at the bottom), D11 (584px list),
// S27 (one continuous panel), S35 (key figures, then one row per CLI).

const SECURITY_SPLIT = [3, 1];

// name, description, [in Claude Code, in Codex], sessions, scope (null = global, else project name), age note
const SUB = [
  { n: 'typescript-reviewer', d: 'Type safety and async correctness review', cli: [1, 0], s: 34 },
  { n: 'react-reviewer', d: 'Hooks, render performance, a11y', cli: [1, 0], s: 19 },
  { n: 'database-reviewer', d: 'PostgreSQL schema and query review', cli: [1, 0], s: 6 },
  { n: 'security-reviewer', d: 'OWASP-style vulnerability review', cli: [1, 1], s: 4, split: SECURITY_SPLIT },
  { n: 'architect', d: 'System design and trade-offs', cli: [1, 0], s: 0, age: 'File is 60 days old' },
  { n: 'migration-reviewer', d: 'Reviews database migrations', cli: [1, 0], s: 0, project: 'spacevibe-bench' },
];
const MAX = Math.max(...SUB.map((x) => x.s)); // 34
const CLI = [
  ['CC', 'Claude Code'],
  ['CX', 'Codex'],
];

export default ({ I, chip, head, btn, tileB, pill, drop, badge, panel, sbtn, ibtn, rowAct, titleSec }) => {
  // status line under the panel title (S42): state, then scope/ownership
  const state = (x) => [x.s > 0 ? 'In use' : 'Never ran', x.project ? `project ${x.project} · read-only` : 'editable', x.age ? x.age.toLowerCase() : null].filter(Boolean).join(' · ');
  const rank = (x) => (x.s > 0 ? SUB.filter((y) => y.s > 0).indexOf(x) + 1 : 0);
  const ro = (x) => !!x.project;
  const only = (x) => x.cli[0] + x.cli[1] === 1;
  const lockTitle = (x) => `Project subagent (${x.project}): read-only. It can be copied, not removed`;

  // Only the two CLIs that exist for subagents. Missing = dimmed with a dashed ring (never "not supported").
  const strip2 = (x) => `<span class="strip">${CLI.map((c, i) => chip(c[0], !!x.cli[i])).join('')}</span>`;

  const rowAll = (sel) => (x, i) => {
    const r = rank(x);
    const mk = ro(x) ? `<span class="mk" title="${lockTitle(x)}">${I('lock', 13)}</span>` : '';
    const cls = [sel === x.n ? 'on' : '', r ? '' : 'idle'].join(' ');
    return `
<li class="${cls}" title="${x.n}"><span class="num${r ? (r <= 3 ? ' r' + r : '') : ' none'}">${r || ''}</span><span class="r-name"><span class="nm">${x.n}</span>${mk}</span>${strip2(x)}<span class="r-bar">${r ? `<i style="width:${(x.s / MAX) * 100}%"></i>` : ''}</span><b>${x.s}</b></li>`;
  };

  // One block per selected subagent: three key figures, then one row per CLI.
  const stat = (label, value, unit) => `<div><small>${label}</small><p><strong>${value}</strong>${unit ? `<span>${unit}</span>` : ''}</p></div>`;
  const agentBlock = (x) => {
    const top = Math.max(...(x.split || [1]));
    const rows = CLI.map((c, i) => {
      const has = x.cli[i];
      const use = !x.split ? '' : `<span class="a-use"><span class="bar"><i style="width:${(x.split[i] / top) * 100}%"></i></span><b>${x.split[i]}</b></span>`;
      const action = has
        ? ro(x)
          ? `<span class="row-act" title="${lockTitle(x)}">${I('lock', 14)}</span>`
          : `<span class="row-act" title="Remove from ${c[1]}">${I('trash', 14)}</span>`
        : `<span class="mini-add plain" title="Copy to ${c[1]}">${I('plus', 12)}Copy</span>`;
      return `<li class="${has ? '' : 'miss'}">${chip(c[0], !!has)}<span class="a-name">${c[1]}</span>${use}${action}</li>`;
    }).join('');
    return `<div class="stats">${stat('Sessions · last 24 days', x.s, 'sessions')}${stat('Installed in', x.cli[0] + x.cli[1], 'of 2 agents')}</div>
      <div class="a-head"><span>Agent</span>${x.split ? '<span>Sessions</span>' : ''}</div>
      <ul class="agents act">${rows}</ul>`;
  };

  const titleOf = (x) => titleSec(x.n, state(x), rank(x) || 0);
  const proseOf = (x) => `<p class="prose flush">${x.d}</p>`;

  const actions = (x) => {
    if (ro(x)) return `${sbtn('Copy to Codex', 'copyPlus', 'primary')}<span class="gap"></span>`;
    if (x.cli[0] && x.cli[1]) return `<span class="gap"></span>${ibtn('trash', 'Remove from both')}`;
    if (x.s === 0) return `${sbtn('Remove', 'trash', 'primary')}${sbtn('Copy to Codex', 'copyPlus')}<span class="gap"></span>`;
    return `${sbtn('Copy to Codex', 'copyPlus', 'primary')}<span class="gap"></span>${ibtn('trash', 'Remove from Claude Code')}`;
  };

  const railFor = (x) =>
    panel(
      [titleOf(x), proseOf(x), agentBlock(x)],
      actions(x),
    );

  const by = (n) => SUB.find((x) => x.n === n);
  const copyRow = (x) =>
    rowAct(x.n, `${strip2(x)}<span>${x.s ? `${x.s} sessions` : 'never ran'}</span>`, sbtn('Copy to Codex', 'copyPlus'));
  const railIdle = panel(
    [
      `<div class="card-head"><h4>Never ran</h4><span>2 subagents</span></div>
      <ul class="acts">
        ${rowAct('architect', `${strip2(by('architect'))}<span>file is 60 days old</span>`, sbtn('Remove'))}
        ${rowAct('migration-reviewer', `${strip2(by('migration-reviewer'))}<span>project spacevibe-bench</span>`, `<span class="mk" title="${lockTitle(by('migration-reviewer'))}">${I('lock', 15)}</span>`)}
      </ul>`,
      `<div class="card-head"><h4>In one agent only</h4><span>3 of 5 · in use first</span></div>
      <ul class="acts">
        ${SUB.filter((x) => only(x) && x.s > 0).map(copyRow).join('')}
      </ul>`,
    ],
    '',
  );

  const bodyFor = (rail, sel) => `
${head('Every subagent you have, which agents carry it, and how many sessions used it in 24 days', btn('listChecks', 'Select'), 'Subagents', 'Search subagents')}
<section class="tiles">
  ${tileB('bot', 'Installed', '6', 'subagents', 'Across Claude Code and Codex')}
  ${tileB('activity', 'In use', '4', 'of 6', 'Ran at least once in 24 days')}
  ${tileB('moon', 'Never ran', '2', 'subagents', '1 ready to decide · 1 read-only')}
  ${tileB('copyPlus', 'In one agent only', '5', 'subagents', 'Can be copied to the other agent')}
</section>
<div class="filters">
  ${pill('All · 6', true)}${pill('In use · 4')}${pill('Never ran · 2')}${pill('In one agent only · 5')}
  <span class="gap"></span>${drop('All agents')}
</div>
<div class="split-c split-sub">
  <section class="card all-card">
    <div class="card-head"><h4>All subagents · most used first</h4><span>Sessions · last 24 days</span></div>
    <ol class="all">${SUB.map(rowAll(sel)).join('')}</ol>
    <div class="card-foot">Antigravity CLI, Cursor CLI and OpenCode: subagents not supported yet</div>
  </section>
  ${rail}
</div>`;

  const css = `
/* Subagents: 6 rows at a fixed 40px, the card keeps its full height and the space below stays empty */
.split-sub .all{flex:none}
.split-sub .all li{flex:none;height:40px}
/* the lock beside a read-only item in the idle list takes the action slot's place: same grey as on list rows */
.split-sub .acts .mk{color:var(--text-3);display:inline-flex;padding-right:4px}
`;

  const mk = (file, label, sel, rail) => ({ file, title: 'SpaceVibe · Subagents · ' + label, active: 'subagents', body: bodyFor(rail, sel), css });
  return [
    mk('subagents', 'security-reviewer selected', 'security-reviewer', railFor(by('security-reviewer'))),
    mk('subagents-idle', 'nothing selected', null, railIdle),
    mk('subagents-copy', 'typescript-reviewer selected', 'typescript-reviewer', railFor(by('typescript-reviewer'))),
    mk('subagents-never', 'architect selected', 'architect', railFor(by('architect'))),
    mk('subagents-readonly', 'migration-reviewer selected', 'migration-reviewer', railFor(by('migration-reviewer'))),
  ];
};
