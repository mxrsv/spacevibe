// Hooks page. Built from the approved Skills parts (system.md): stat tiles, filter pills, one list card
// (584px) and one continuous right panel with the action group at the bottom.
// Facts only from data.md "Hooks (9)". Decisions used: D1 (how many, which, which CLI, then numbers),
// D4 (little text on rows), D10 (small buttons at the bottom), D11 (584px list), S27/S28 (panel, task lists).

// [id, CLI key, event, matcher | null, command, scope, runs | null (unmeasurable), errors | null, state]
// state: 'fine' | 'dead' | 'never'. Scope: 'global' or a project name (read-only).
const H = [
  [1, 'CC', 'PreToolUse', 'Bash', 'guard-destructive.sh', 'global', 412, 0, 'fine'],
  [2, 'CC', 'PreToolUse', 'Edit|Write', 'block-env-edit.sh', 'global', 96, 3, 'fine'],
  [3, 'CC', 'PostToolUse', 'Edit|Write', 'prettier --write "$FILE"', 'global', 1204, 17, 'fine'],
  [4, 'CC', 'SessionStart', null, 'load-context.sh', 'global', 58, 0, 'fine'],
  [5, 'CC', 'Stop', null, 'notify-done.sh', 'global', 203, 0, 'fine'],
  [6, 'CX', 'Stop', null, 'notify-done.sh', 'global', null, null, 'fine'],
  [7, 'CC', 'Stop', null, 'old-dotfiles/notify.sh', 'global', 0, 0, 'dead'],
  [8, 'CC', 'PostToolUse', 'Edit', 'tools/tsc-watch.sh', 'global', 0, 0, 'dead'],
  [9, 'CC', 'PostToolUse', 'Edit', 'echo checked', 'spacevibe-bench', 0, 0, 'never'],
].map(([id, cli, ev, m, cmd, scope, runs, err, state]) => ({ id, cli, ev, m, cmd, scope, runs, err, state }));

const EVENTS = ['SessionStart', 'PreToolUse', 'PostToolUse', 'Stop']; // lifecycle order
const FILE = { CC: '~/.claude/settings.json', CX: '~/.codex/hooks.json' };
const fileOf = (h) => (h.scope === 'global' ? FILE[h.cli] : `${h.scope}/.claude/settings.local.json`);
const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;');
const num = (n) => n.toLocaleString('en-US');

export default ({ I, P, NAME, chip, head, btn, pill, drop, tileB, panel, sbtn, ibtn }) => {
  Object.assign(P, {
    unlink: '<path d="m18.84 12.25 1.72-1.71h-.02a5.004 5.004 0 0 0-.12-7.07 5.006 5.006 0 0 0-6.95 0l-1.72 1.71"/><path d="m5.17 11.75-1.71 1.71a5.004 5.004 0 0 0 .12 7.07 5.006 5.006 0 0 0 6.95 0l1.71-1.71"/><line x1="8" x2="8" y1="2" y2="5"/><line x1="2" x2="5" y1="8" y2="8"/><line x1="16" x2="16" y1="19" y2="22"/><line x1="19" x2="22" y1="16" y2="16"/>',
    alert: '<path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3"/><path d="M12 9v4"/><path d="M12 17h.01"/>',
  });

  // Counts, all from the table. A dead hook is counted as dead only (so "never ran" is the one that is not dead).
  const dead = H.filter((h) => h.state === 'dead'); // 7, 8
  const failing = H.filter((h) => h.err > 0); // 2, 3
  const never = H.filter((h) => h.state === 'never'); // 9
  const nCC = H.filter((h) => h.cli === 'CC').length; // 8
  const nCX = H.length - nCC; // 1

  // ───── list ─────
  const row = (h, sel) => {
    const idle = h.runs === 0;
    const mk =
      h.state === 'dead'
        ? `<span class="mk dead" title="Script missing: the command points at a file that no longer exists">${I('unlink', 13)}</span>`
        : h.scope !== 'global'
          ? `<span class="mk" title="Project hook (${esc(h.scope)}): read-only">${I('lock', 13)}</span>`
          : '';
    const t = `${h.ev}${h.m ? ' · ' + h.m : ''} · ${h.cmd} · ${NAME[h.cli]}`;
    const figs =
      h.runs === null
        ? `<span class="um" title="Codex does not log hook runs, so runs and errors cannot be measured">unmeasurable</span>`
        : `<b>${num(h.runs)}</b><span class="er">${h.err > 0 ? `<span class="e" title="${h.err} errors">${I('alert', 12)}${h.err}</span>` : ''}</span>`;
    return `
<li class="${[sel === h.id ? 'on' : '', idle ? 'idle' : ''].join(' ')}" title="${esc(t)}">${chip(h.cli, null)}<span class="cm"><code>${esc(h.cmd)}</code>${mk}${h.m ? `<i class="hk-m" title="Matcher">${esc(h.m)}</i>` : ''}</span>${figs}</li>`;
  };
  const group = (ev, sel) => {
    const hs = H.filter((h) => h.ev === ev);
    return `<li class="grp"><span>${ev} · ${hs.length}</span></li>${hs.map((h) => row(h, sel)).join('')}`;
  };
  const list = (sel) => `
  <section class="card all-card">
    <div class="card-head"><h4>All hooks · by event</h4><span>Runs · errors</span></div>
    <ol class="all">${EVENTS.map((e) => group(e, sel)).join('')}</ol>
    <p class="card-foot">Antigravity CLI, Cursor CLI and OpenCode: hooks not supported yet</p>
  </section>`;

  // ───── right panel: one selected hook ─────
  const stat = (label, valueHtml, unit) => `<div><small>${label}</small><p>${valueHtml}<span>${unit}</span></p></div>`;
  const sel = (h) => {
    const readOnly = h.scope !== 'global';
    const mt = h.m ? `Matcher <code class="hk-mv">${esc(h.m)}</code>` : 'No matcher';
    const sub = `${mt} · ${readOnly ? `project hook ${esc(h.scope)} · read-only` : 'global hook'}`;
    const runs =
      h.runs === null
        ? stat('Runs', `<strong class="hk-um" title="Codex does not log hook runs">unmeasurable</strong>`, '')
        : stat('Runs', `<strong>${num(h.runs)}</strong>`, 'runs');
    const errs =
      h.err === null
        ? stat('Errors', `<strong class="hk-um" title="Codex does not log hook runs">unmeasurable</strong>`, '')
        : stat('Errors', `<strong${h.err > 0 ? ' class="hk-red"' : ''}>${h.err}</strong>`, 'errors');
    const scope = readOnly ? stat('Scope', '<strong>Project</strong>', 'hook') : stat('Scope', '<strong>Global</strong>', 'user hook');

    const sections = [
      `<div class="rail-title"><h2>${h.ev}</h2></div>
      <p class="rail-sub">${sub}</p>`,
      `<small class="hk-lab">Command</small><div class="code hk-code">${esc(h.cmd)}</div>`,
      `<div class="stats">${runs}${errs}</div>
      <div class="a-head"><span>Lives in</span><span>File</span></div>
      <ul class="agents"><li>${chip(h.cli, null)}<span class="a-name">${NAME[h.cli]}</span><code class="hk-path" title="${esc(fileOf(h))}">${esc(fileOf(h))}</code></li></ul>`,
    ];
    if (h.state === 'dead')
      sections.push(`<div class="note">${I('info', 16)}<p>The script this hook points at no longer exists. Remove the hook from the settings file; ⌘Z brings it back.</p></div>`);
    else if (h.err > 0)
      sections.push(`<div class="note">${I('info', 16)}<p>Errors in the last 7 days. The app does not keep error text or hook output, so it cannot say why.</p></div>`);
    else if (h.cli === 'CX')
      sections.push(`<p class="prose flush">Codex does not log hook runs, so its runs and errors cannot be measured.</p>`);

    // Filled only for the recommended action (S44): a dead hook is removed, the Codex hook is copied; a hook that runs
    // is removed with the trash icon only. A read-only project hook has no action group at all (S42).
    const actions = readOnly
      ? ''
      : h.state === 'dead'
        ? sbtn('Remove hook', 'trash', 'primary')
        : h.cli === 'CX'
          ? `${sbtn('Copy to Claude Code', 'copyPlus', 'primary')}<span class="gap"></span>${ibtn('trash', 'Remove hook')}`
          : `<span class="gap"></span>${ibtn('trash', 'Remove hook')}`;
    return panel(sections, actions);
  };

  // ───── right panel: nothing selected ─────
  const task = (h, sub, right, mk = '') =>
    `<li title="${esc(h.ev + (h.m ? ' · ' + h.m : '') + ' · ' + h.cmd)}"><div class="a-text"><strong><code>${esc(h.cmd)}</code>${mk}</strong><small>${chip(h.cli, null)}<span>${sub}</span></small></div><div class="a-right">${right}</div></li>`;
  const evm = (h) => `${h.ev}${h.m ? ' · ' + esc(h.m) : ''}`;
  const lockMk = (h) => `<span class="mk" title="Project hook (${esc(h.scope)}): read-only">${I('lock', 13)}</span>`;
  const idle = panel(
    [
      `<div class="card-head"><h4>Dead</h4><span>${dead.length} hooks</span></div>
      <ul class="acts">${dead.map((h) => task(h, `${evm(h)} · script missing`, sbtn('Remove'))).join('')}</ul>`,
      `<div class="card-head"><h4>Errored in the last 7 days</h4><span>${failing.length} hooks</span></div>
      <ul class="acts">${failing.map((h) => task(h, evm(h), `<span class="hk-errn">${h.err} errors</span>`)).join('')}</ul>`,
      `<div class="card-head"><h4>Never ran</h4><span>${never.length} hook</span></div>
      <ul class="acts">${never.map((h) => task(h, `${evm(h)} · ${esc(h.scope)}`, '', lockMk(h))).join('')}</ul>`,
    ],
    sbtn('Remove all dead', 'trash', 'primary'),
  );

  // ───── page ─────
  const bodyOf = (rail, selId) => `
${head('Which command each agent runs on which event, how often it ran, and where it failed', btn('listChecks', 'Select'), 'Hooks', 'Search hooks')}
<section class="tiles">
  ${tileB('plug', 'Total', H.length, 'hooks', `Claude Code ${nCC} · Codex ${nCX}`)}
  ${tileB('unlink', 'Dead', dead.length, 'hooks', 'Script file missing')}
  ${tileB('alert', 'With errors', failing.length, 'hooks', 'Errored in the last 7 days', 'r')}
  ${tileB('moon', 'Never ran', never.length, never.length === 1 ? 'hook' : 'hooks', 'Read-only project hook')}
</section>
<div class="filters">
  ${pill(`All · ${H.length}`, true)}${pill(`Dead · ${dead.length}`)}${pill(`With errors · ${failing.length}`)}${pill(`Never ran · ${never.length}`)}
  <span class="gap"></span>${drop('All agents')}
</div>
<div class="split-c hk">
  ${list(selId)}
  ${rail}
</div>`;

  const css = `
.tile.stack em.r{color:var(--red-text)}
.hk-red{color:var(--red-text)}
/* list: fixed 40px rows, quiet event labels, no ranks */
.hk .all li{flex:none;height:40px;grid-template-columns:20px minmax(0,1fr) 84px 44px;column-gap:12px}
.hk .all li.grp{display:flex;align-items:flex-end;height:34px;padding:0 10px 7px;border-radius:0;font-size:12.5px;color:var(--text-3);box-shadow:none}
.hk .all li.grp + li{box-shadow:none}
.hk .all li.on + li.grp{box-shadow:none}
.hk-m{display:inline-flex;align-items:center;max-width:100%;height:20px;padding:0 7px;border:1px solid var(--line-2);border-radius:6px;font:400 11.5px ui-monospace,"SF Mono",Menlo,monospace;color:var(--text-2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.hk-mv{font-size:12.5px;color:var(--text)}
.hk-m{flex:none}
.hk .all .cm{display:flex;align-items:center;gap:8px;min-width:0}
.hk .all .cm code{flex:0 1 auto;min-width:0;font-size:12.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.hk .all li.idle .cm code{color:var(--text-3)}
.hk .all .mk{flex:none;color:var(--text-3)}
.hk .all .mk.dead{color:var(--amber)}
.rail.one .acts .mk{display:inline-block;vertical-align:-2px;margin-left:7px;color:var(--text-3)}
.hk .all li.idle .hk-m{color:var(--text-3)}
.hk .all .er{display:flex;justify-content:flex-end}
.hk .all .e{display:inline-flex;align-items:center;gap:4px;font-weight:500;color:var(--red-text)}
.hk .all .um{grid-column:3;text-align:right;font-size:12.5px;color:var(--text-3)}
/* panel */
.rail.one .hk-lab{display:block;font-size:12.5px;color:var(--text-3)}
.rail.one .hk-code{margin:7px 0 0;font-family:ui-monospace,"SF Mono",Menlo,monospace;font-size:12.5px;line-height:1.5;color:var(--text)}
.rail.one .hk-um{font-size:15px;font-weight:400;color:var(--text-3);line-height:1.9;letter-spacing:0}
.rail.one .stats{margin:0 0 14px}
.hk-path{font-size:12px;color:var(--text-2);white-space:nowrap}
.rail.one .rail-title{align-items:center}
.rail.one .agents li:last-child{border-bottom:0}
.rail.one .acts code{font-size:12.5px}
.hk-errn{font-size:13px;font-weight:500;color:var(--red-text)}
`;

  const S = (file, label, rail, selId) => ({ file, title: 'SpaceVibe · Hooks · ' + label, active: 'hooks', body: bodyOf(rail, selId), css });
  const byId = (id) => H.find((h) => h.id === id);
  return [
    S('hooks', 'PostToolUse prettier selected', sel(byId(3)), 3),
    S('hooks-idle', 'nothing selected', idle, null),
    S('hooks-dead', 'a dead hook selected', sel(byId(7)), 7),
    S('hooks-codex', 'the Codex hook selected', sel(byId(6)), 6),
    S('hooks-project', 'the project hook selected', sel(byId(9)), 9),
  ];
};
