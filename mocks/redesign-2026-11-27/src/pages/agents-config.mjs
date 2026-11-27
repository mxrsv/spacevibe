// Agents · configuration screen (20 agents). Brought to the approved Skills standard:
// decisions.md D4 (little text on rows), D10 (small buttons at the bottom), D11 (list narrower, panel wider),
// S27 (right column is one continuous panel), S35 (key figures in one row).
// Facts only from data.md "Update 2026-11-27: more than two agents".

// [key into NAME, skills folder | null (not found), tracked, pinned position | 0]
const ALL = [
  ['CC', '~/.claude/skills', 1, 1],
  ['CX', '~/.codex/skills', 1, 2],
  ['GE', '~/.gemini/skills', 1, 3],
  ['CU', '~/.cursor/skills', 1, 4],
  ['OC', '~/.config/opencode/skills', 1, 5],
  ['CO', '~/.copilot/skills', 1, 0],
  ['AI', '~/.aider/skills', 0, 0],
  ['GO', '~/.config/goose/skills', 0, 0],
  ...['AM', 'CL', 'CN', 'WI', 'ZE', 'KI', 'QW', 'CR', 'DR', 'RO', 'KC', 'WA'].map((k) => [k, null, 0, 0]),
];

export default ({ I, NAME, chip, head, pill, badge, sbtn, panel }) => {
  const found = ALL.filter((a) => a[1]).length; // 8
  const tracked = ALL.filter((a) => a[2]).length; // 6
  const pinned = ALL.filter((a) => a[3]).sort((a, b) => a[3] - b[3]); // 5, in order
  const lost = ALL.length - found; // 12
  const firstFree = ALL.find((a) => a[2] && !a[3]); // Copilot CLI

  // One row per agent. Identity = logo tile + name (the tile is the neutral one on every row; the
  // found state is said once, in its own column). A not-found agent has no folder to show: the folder
  // cell stays empty instead of repeating "No skills folder" next to "Not found".
  const row = ([key, dir, isTracked, pos]) => {
    const pin = pos
      ? badge(`Pinned ${pos}`, 'violet', 'pin')
      : isTracked
        ? sbtn('Pin')
        : dir
          ? '<span class="unknown">Track to pin</span>'
          : '';
    return `
<div class="tr${dir ? '' : ' off'}">
  <span class="td c-agent">${chip(key, null)}<span class="nm">${NAME[key]}</span></span>
  <span class="td c-dir">${dir ? `<code>${dir}</code>` : ''}</span>
  <span class="td c-found"><span class="found"><b class="dot ${dir ? 'g' : 'n'}"></b>${dir ? 'Found' : 'Not found'}</span></span>
  <span class="td c-track"><span class="sw${isTracked ? ' on' : ''}${dir ? '' : ' dis'}" title="${dir ? (isTracked ? 'Tracked' : 'Not tracked') : 'Not found, so it cannot be tracked'}"></span></span>
  <span class="td c-pin">${pin}</span>
</div>`;
  };

  const pins = pinned
    .map(
      (a, i) =>
        `<li>${I('grip', 15)}<span class="num">${i + 1}</span>${chip(a[0], null)}<span class="p-name">${NAME[a[0]]}</span><span class="row-act" title="Unpin ${NAME[a[0]]}">${I('x', 15)}</span></li>`,
    )
    .join('');

  const stat = (label, value, unit) => `<div><small>${label}</small><p><strong>${value}</strong><span>${unit}</span></p></div>`;

  const rail = panel(
    [
      `<div class="card-head"><h4>Pinned order</h4><span>${pinned.length} of 5</span></div>
      <ol class="pins">${pins}</ol>
      <p class="fine">Drag to reorder. Pages show and count these five, in this order. Pinning a sixth asks which one it replaces.</p>`,
      `<div class="card-head"><h4>On this Mac</h4></div>
      <div class="stats">${stat('Found', found, `of ${ALL.length}`)}${stat('Tracked', tracked, 'agents')}${stat('Not found', lost, 'agents')}</div>`,
    ],
    '',
  );

  const body = `
${head('Which coding agents SpaceVibe watches, and which five lead every page', '', 'Agents', 'Search agents')}
<div class="filters">
  ${pill(`All · ${ALL.length}`, true)}${pill(`On this Mac · ${found}`)}${pill(`Tracked · ${tracked}`)}${pill(`Pinned · ${pinned.length}`)}${pill(`Not found · ${lost}`)}
</div>
<div class="split-agents">
  <section class="table cfg">
    <div class="tr th"><span class="td">Agent</span><span class="td">Skills folder</span><span class="td">On this Mac</span><span class="td">Track</span><span class="td c-pin">Pinned</span></div>
    ${ALL.map(row).join('')}
  </section>
  ${rail}
</div>`;

  const css = `
/* Agents configuration: list 680px, panel takes the rest (about 440px), as the Skills split does in proportion (D11) */
.split-agents{display:grid;grid-template-columns:680px minmax(0,1fr);gap:14px;margin-top:14px;flex:1;min-height:0}
.split-agents .table.cfg .tr{grid-template-columns:minmax(0,1fr) 188px 92px 48px 92px;column-gap:14px}
.split-agents .table.cfg .tr.th{font-size:12.5px}
.split-agents .table.cfg .tr.off .nm{font-weight:400;color:var(--text-2)}
.split-agents .c-dir code{font-size:12px;color:var(--text-2)}
.split-agents .found{gap:8px}
.dot.n{background:#5A5759}
.split-agents .tr.off .found{color:var(--text-3)}
.split-agents .table.cfg .btn.sm{height:26px;padding:0 12px}
.split-agents .c-pin .badge{min-width:78px;justify-content:center}
/* pinned order inside the one continuous panel */
.split-agents .rail.one .pins li{height:38px;gap:12px}
.split-agents .rail.one .pins li:first-child{border-top:0}
.split-agents .rail.one .pins .row-act{padding-top:0;display:grid;place-items:center}
.split-agents .rail.one .pins .ic{color:var(--text-3)}
.split-agents .rail.one .stats{margin:0}
.split-agents .rail.one .fine{margin-top:6px}
/* no action belongs in this panel, so the closing note takes the bottom slot the action group has on the Skills panel */
.split-agents .rail.one .sec:last-child{margin-top:auto;padding-bottom:16px}
`;

  return [{ file: 'agents-config', title: 'SpaceVibe · Agents', active: 'agents', body, css }];
};
