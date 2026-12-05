#!/usr/bin/env node
// Writes the app's icons as SwiftUI path code into Sources/SpaceVibe/Components, from two icon packages: Phosphor in its Iconify
// JSON form and lucide-static's `icon-nodes.json`. No SVG is shipped or parsed at run time (spec
// docs/specs/2026-11-03-spacevibe-design-language.md, v3 "Icons"; v5 spec V5-R9, V5-R12; port spec
// docs/specs/2026-12-05-dark-mock-to-swiftui.md PT8, PT-R6).
//
//   Kept for the v5 files that still read them (StyleBoundaryTests.v5Files), deleted with their last reader:
//   ContentIconData.swift   Phosphor Duotone (Phosphor Icons, MIT): the v5 content and Settings glyphs
//   StateIconData.swift     Phosphor Bold (Phosphor Icons, MIT): the session state glyphs of the glance widget and Activity
//   The frame's set (PT8):
//   LucideIconData.swift    Lucide (lucide-static, ISC): every interface icon the frame and the dark mock draw
//   FrameIcon.swift         every icon the frame draws, by name, and the Lucide glyph it takes
//
//   cd <scratch folder outside the repo; never commit it>
//   npm pack @iconify-json/ph@1.2.2 lucide-static@1.87.0
//   for f in *.tgz; do mkdir "${f%.tgz}" && tar xzf "$f" -C "${f%.tgz}"; done
//   node scripts/generate-icons.mjs <ph>/package/icons.json <lucide-static>/package/icon-nodes.json
//
// Phosphor glyphs become one or two filled layers in their 24 x 24 box (scaled down from the 256 grid): the solid layer and, for
// the duotone set, the lighter one. Lucide glyphs are outlines on the 24 grid: every element is a stroked line, drawn by
// SpaceVibeIcon and FrameGlyph at the mock's stroke 1.7 with round caps and joins, so the stroke scales with the icon as the
// mock's SVG does. All take one colour in the app. Every path is reduced to absolute move, line, cubic and close: H and V become
// lines, Q, T and S become cubics, and arcs are split into cubics of at most 90 degrees. Numbers are rounded to 3 decimals,
// glyphs are sorted by name, so a rerun on the same input writes the same files. Each file's header names the package version,
// and the licence notices live in Credits.swift (V5-R15).
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const REPO = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const OUT_DIR = join(REPO, 'Sources/SpaceVibe/Components');

// MARK: SVG body

/** The filled elements of an icon body, each with its own opacity and fill rule. Refuses anything it does not draw. */
export function elements(body) {
  const out = [];
  const stack = [{ opacity: 1, evenOdd: false }];
  const tag = /<(\/?)([a-zA-Z]+)((?:\s+[a-zA-Z:-]+="[^"]*")*)\s*(\/?)>/g;
  let index = 0;
  for (let match = tag.exec(body); match; match = tag.exec(body)) {
    if (body.slice(index, match.index).trim()) throw new Error(`text between tags at ${index}`);
    index = tag.lastIndex;
    const [, closing, name, rawAttrs, selfClosing] = match;
    if (closing) {
      if (name !== 'g' || stack.length === 1) throw new Error(`unexpected </${name}>`);
      stack.pop();
      continue;
    }
    const attrs = Object.fromEntries([...rawAttrs.matchAll(/([a-zA-Z:-]+)="([^"]*)"/g)].map((m) => [m[1], m[2]]));
    for (const key of Object.keys(attrs)) {
      if (!['d', 'fill', 'opacity', 'fill-rule', 'clip-rule', 'cx', 'cy', 'r', 'rx', 'ry', 'x', 'y', 'width', 'height'].includes(key)) {
        throw new Error(`attribute ${key} on <${name}> is not drawn`);
      }
    }
    if (attrs.fill && attrs.fill !== 'currentColor') throw new Error(`fill ${attrs.fill}`);
    const parent = stack[stack.length - 1];
    const state = {
      opacity: parent.opacity * (attrs.opacity === undefined ? 1 : Number(attrs.opacity)),
      evenOdd: attrs['fill-rule'] === undefined ? parent.evenOdd : attrs['fill-rule'] === 'evenodd',
    };
    if (name === 'g') {
      if (!selfClosing) stack.push(state);
      continue;
    }
    if (!selfClosing) throw new Error(`<${name}> with children`);
    out.push({ ...state, commands: shapeCommands(name, attrs) });
  }
  if (body.slice(index).trim() || stack.length !== 1) throw new Error('unbalanced body');
  return out;
}

function shapeCommands(name, a) {
  const n = (key, fallback) => (a[key] === undefined ? fallback : Number(a[key]));
  switch (name) {
    case 'path':
      return pathCommands(a.d);
    case 'circle':
      return ellipseCommands(n('cx', 0), n('cy', 0), n('r'), n('r'));
    case 'ellipse':
      return ellipseCommands(n('cx', 0), n('cy', 0), n('rx'), n('ry'));
    case 'rect': {
      const [x, y, w, h] = [n('x', 0), n('y', 0), n('width'), n('height')];
      const rx = Math.min(n('rx', n('ry', 0)), w / 2);
      const ry = Math.min(n('ry', n('rx', 0)), h / 2);
      if (!rx || !ry) return [['M', x, y], ['L', x + w, y], ['L', x + w, y + h], ['L', x, y + h], ['Z']];
      return pathCommands(`M${x + rx} ${y}H${x + w - rx}A${rx} ${ry} 0 0 1 ${x + w} ${y + ry}V${y + h - ry}A${rx} ${ry} 0 0 1 ${x + w - rx} ${y + h}H${x + rx}A${rx} ${ry} 0 0 1 ${x} ${y + h - ry}V${y + ry}A${rx} ${ry} 0 0 1 ${x + rx} ${y}Z`);
    }
    case 'line':
      return [['M', n('x1', 0), n('y1', 0)], ['L', n('x2', 0), n('y2', 0)]];
    case 'polyline': {
      const values = (a.points ?? '').trim().split(/[\s,]+/).map(Number);
      if (values.length < 4 || values.length % 2 || values.some((v) => !Number.isFinite(v))) throw new Error(`bad points ${a.points}`);
      const out = [];
      for (let i = 0; i < values.length; i += 2) out.push([i ? 'L' : 'M', values[i], values[i + 1]]);
      return out;
    }
    default:
      throw new Error(`<${name}> is not drawn`);
  }
}

function ellipseCommands(cx, cy, rx, ry) {
  return pathCommands(`M${cx - rx} ${cy}A${rx} ${ry} 0 1 0 ${cx + rx} ${cy}A${rx} ${ry} 0 1 0 ${cx - rx} ${cy}Z`);
}

// MARK: Path data

/** Tokens of path data: command letters and numbers, with packed forms ("1.5.5", "1-2", arc flags "01") split. */
function tokens(d) {
  const out = [];
  const re = /([MmLlHhVvCcSsQqTtAaZz])|([-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)|([\s,]+)/y;
  let at = 0;
  while (at < d.length) {
    re.lastIndex = at;
    const match = re.exec(d);
    if (!match) throw new Error(`cannot read path data at ${at}: ${d.slice(at, at + 12)}`);
    if (match[1]) out.push(match[1]);
    else if (match[2]) out.push(match[2]);
    at = re.lastIndex;
  }
  return out;
}

const ARITY = { M: 2, L: 2, H: 1, V: 1, C: 6, S: 4, Q: 4, T: 2, A: 7, Z: 0 };

/** Absolute M, L, C and Z only. */
export function pathCommands(d) {
  const list = tokens(d);
  const out = [];
  let i = 0;
  let command = null;
  let x = 0, y = 0, startX = 0, startY = 0;
  let lastCubic = null, lastQuad = null;

  const number = () => {
    const value = list[i++];
    if (value === undefined || /[a-zA-Z]/.test(value)) throw new Error(`missing number for ${command}`);
    return Number(value);
  };
  // An arc flag may be packed against the next number: "a1 1 0 01.5 2" holds flags 0 and 1, then .5.
  const flag = () => {
    const value = list[i];
    if (value === '0' || value === '1') { i++; return Number(value); }
    if (/^[01]/.test(value)) { list[i] = value.slice(1); return Number(value[0]); }
    throw new Error(`bad arc flag ${value}`);
  };

  while (i < list.length) {
    if (/[a-zA-Z]/.test(list[i])) command = list[i++];
    else if (!command) throw new Error('path data starts with a number');
    const upper = command.toUpperCase();
    const relative = command !== upper;
    const ox = relative ? x : 0, oy = relative ? y : 0;
    let cubic = null, quad = null;
    switch (upper) {
      case 'M': {
        x = ox + number(); y = oy + number();
        startX = x; startY = y;
        out.push(['M', x, y]);
        command = relative ? 'l' : 'L'; // pairs after a move are lines
        break;
      }
      case 'L': x = ox + number(); y = oy + number(); out.push(['L', x, y]); break;
      case 'H': x = ox + number(); out.push(['L', x, y]); break;
      case 'V': y = oy + number(); out.push(['L', x, y]); break;
      case 'C': {
        const c = [ox + number(), oy + number(), ox + number(), oy + number(), ox + number(), oy + number()];
        out.push(['C', ...c]);
        cubic = [c[2], c[3]]; x = c[4]; y = c[5];
        break;
      }
      case 'S': {
        const [rx1, ry1] = lastCubic ? [2 * x - lastCubic[0], 2 * y - lastCubic[1]] : [x, y];
        const c = [ox + number(), oy + number(), ox + number(), oy + number()];
        out.push(['C', rx1, ry1, ...c]);
        cubic = [c[0], c[1]]; x = c[2]; y = c[3];
        break;
      }
      case 'Q': {
        const q = [ox + number(), oy + number(), ox + number(), oy + number()];
        out.push(quadToCubic(x, y, ...q));
        quad = [q[0], q[1]]; x = q[2]; y = q[3];
        break;
      }
      case 'T': {
        const [qx, qy] = lastQuad ? [2 * x - lastQuad[0], 2 * y - lastQuad[1]] : [x, y];
        const end = [ox + number(), oy + number()];
        out.push(quadToCubic(x, y, qx, qy, ...end));
        quad = [qx, qy]; [x, y] = end;
        break;
      }
      case 'A': {
        const rx = number(), ry = number(), rotation = number(), large = flag(), sweep = flag();
        const ex = ox + number(), ey = oy + number();
        out.push(...arcToCubics(x, y, rx, ry, rotation, large, sweep, ex, ey));
        x = ex; y = ey;
        break;
      }
      case 'Z':
        out.push(['Z']);
        x = startX; y = startY;
        break;
      default:
        throw new Error(`unknown command ${command}`);
    }
    lastCubic = cubic; lastQuad = quad;
    if (ARITY[upper] === 0 && i < list.length && !/[a-zA-Z]/.test(list[i])) throw new Error('number after Z');
  }
  return out;
}

function quadToCubic(x0, y0, qx, qy, x, y) {
  return ['C', x0 + (2 / 3) * (qx - x0), y0 + (2 / 3) * (qy - y0), x + (2 / 3) * (qx - x), y + (2 / 3) * (qy - y), x, y];
}

/** SVG arc (endpoint form) as cubics, per the SVG 1.1 implementation notes (F.6.5 and F.6.6). */
function arcToCubics(x1, y1, rxIn, ryIn, angle, large, sweep, x2, y2) {
  if (x1 === x2 && y1 === y2) return [];
  let rx = Math.abs(rxIn), ry = Math.abs(ryIn);
  if (!rx || !ry) return [['L', x2, y2]];
  const phi = (angle * Math.PI) / 180;
  const cos = Math.cos(phi), sin = Math.sin(phi);
  const dx = (x1 - x2) / 2, dy = (y1 - y2) / 2;
  const x1p = cos * dx + sin * dy, y1p = -sin * dx + cos * dy;
  const lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry);
  if (lambda > 1) { rx *= Math.sqrt(lambda); ry *= Math.sqrt(lambda); }
  const sign = large === sweep ? -1 : 1;
  const num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p;
  const den = rx * rx * y1p * y1p + ry * ry * x1p * x1p;
  const coef = sign * Math.sqrt(Math.max(0, num / den));
  const cxp = (coef * rx * y1p) / ry, cyp = (-coef * ry * x1p) / rx;
  const cx = cos * cxp - sin * cyp + (x1 + x2) / 2, cy = sin * cxp + cos * cyp + (y1 + y2) / 2;
  const vecAngle = (ux, uy, vx, vy) => Math.atan2(ux * vy - uy * vx, ux * vx + uy * vy);
  const theta1 = vecAngle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry);
  let delta = vecAngle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry);
  if (!sweep && delta > 0) delta -= 2 * Math.PI;
  if (sweep && delta < 0) delta += 2 * Math.PI;
  const segments = Math.max(1, Math.ceil(Math.abs(delta) / (Math.PI / 2) - 1e-9));
  const step = delta / segments;
  const k = (4 / 3) * Math.tan(step / 4);
  const point = (t) => [cx + rx * Math.cos(t) * cos - ry * Math.sin(t) * sin, cy + rx * Math.cos(t) * sin + ry * Math.sin(t) * cos];
  const tangent = (t) => [-rx * Math.sin(t) * cos - ry * Math.cos(t) * sin, -rx * Math.sin(t) * sin + ry * Math.cos(t) * cos];
  const out = [];
  for (let s = 0; s < segments; s++) {
    const t1 = theta1 + s * step, t2 = t1 + step;
    const [p1x, p1y] = point(t1), [p2x, p2y] = s === segments - 1 ? [x2, y2] : point(t2);
    const [d1x, d1y] = tangent(t1), [d2x, d2y] = tangent(t2);
    out.push(['C', p1x + k * d1x, p1y + k * d1y, p2x - k * d2x, p2y - k * d2y, p2x, p2y]);
  }
  return out;
}

// MARK: Sources

/** [Swift case, Phosphor icon without the "-duotone" suffix, what it stands for]. The mock's sidebar and content glyphs
 *  (system/shared.js sprite), plus the stop, copy and bug glyphs Activity drew page-locally, and the Settings and Undo glyphs
 *  that were Solar until Settings moved to the v5 blocks (2026-11-16). */
const CONTENT_GLYPHS = [
  ['bug', 'bug', 'a failed command (Activity: Failed tab); the mock draws its own bug, this is Phosphor\'s nearest'],
  ['caretDown', 'caret-down', 'a disclosure or menu chevron'],
  ['caretLeft', 'caret-left', 'back (Settings)'],
  ['check', 'check', 'done, chosen'],
  ['clock', 'clock', 'a time, a stale or unknown reading, a newly added item'],
  ['close', 'x', 'dismiss, clear, remove a filter chip'],
  ['copy', 'copy', 'copy'],
  ['download', 'arrow-circle-down', 'an update is available (Settings)'],
  ['enter', 'arrow-elbow-down-left', 'Return, and refresh in the mock'],
  ['file', 'file', 'a file (Activity: Files tab, file rows)'],
  ['filter', 'funnel', 'the Filter button and its menu'],
  ['gauge', 'gauge', 'Limits (sidebar)'],
  ['info', 'info', 'a note (Settings: why this build cannot update)'],
  ['lock', 'lock', 'owned by a plugin, read-only; Codex read-only'],
  ['monitor', 'monitor', 'the System theme, which follows macOS (Settings)'],
  ['moon', 'moon', 'switch to the dark appearance'],
  ['open', 'arrow-square-out', 'open a file or a session'],
  ['palette', 'palette', 'the Appearance section (Settings)'],
  ['plus', 'plus', 'add'],
  ['pulse', 'pulse', 'Activity (sidebar, Running tab)'],
  ['rank', 'chart-bar', 'the Rank field of the filter menu; the mock draws three bars, this is Phosphor\'s nearest'],
  ['refresh', 'arrows-clockwise', 'the Update section, checking for an update (Settings)'],
  ['rule', 'list-checks', 'Rules category glyph (the mock\'s checklist; D32 names none)'],
  ['search', 'magnifying-glass', 'search (sidebar, fields)'],
  ['sliders', 'sliders-horizontal', 'Settings (sidebar), the View button'],
  ['stack', 'stack', 'Agents (sidebar), the CLI filter group'],
  ['stop', 'stop-circle', 'stop a session; the mock fills a rounded square, this is Phosphor\'s outlined one'],
  ['sun', 'sun', 'switch to the light appearance'],
  ['terminal', 'terminal-window', 'a CLI (the CLI field of the filter menu)'],
  ['trash', 'trash', 'remove'],
  ['undo', 'arrow-counter-clockwise', 'Undo (the palette\'s Undo entry)'],
  ['warning', 'warning', 'a warning (never ran, can\'t run)'],
];

/** [Swift case, Phosphor icon without the "-bold" suffix, what it stands for]. The session state glyphs of the glance widget
 *  (spec docs/specs/2026-11-19-session-glance-widget.md GW-R2, GW19, GW20): Orca's shapes from another library. */
const STATE_GLYPHS = [
  ['chatCircleDots', 'chat-circle-dots', 'a session waiting for the user; Phosphor has no bubble with a question mark, this is the mock\'s pick'],
  ['checkCircle', 'check-circle', 'a session that finished its turn (done)'],
  ['circleDashed', 'circle-dashed', 'a session whose state cannot be measured'],
  ['circleNotch', 'circle-notch', 'a working session (the ring the widget rotates)'],
];

const camel = (icon) => icon.replace(/-([a-z0-9])/g, (_, c) => c.toUpperCase());

/** [Lucide icon, what it stands for]. The frame's interface glyphs (PT8): every Lucide icon the dark mock draws (its `P` table in
 *  `src/build.mjs` and `X` in `src/icons-extra.mjs`, under the name lucide-static 1.87.0 gives the drawn paths), and the Lucide
 *  glyph for each frame icon the mock has no drawing of. The Swift case is the icon name in camel case. */
const LUCIDE_GLYPHS = [
  ['activity', 'the Activity page'],
  ['arrow-up', 'an ascending sort column; the Push and deploy capability of a rule'],
  ['arrow-up-right', 'open elsewhere (a link out of a row)'],
  ['ban', 'a denied rule; a dead item to clean'],
  ['book-open', 'the Rules page (the mock\'s `book`)'],
  ['bookmark', 'a kept item'],
  ['bot', 'the Subagents page; a subagent'],
  ['brush-cleaning', 'the Clean page'],
  ['check', 'a ticked box, a chosen entry, an allowed rule'],
  ['chevron-down', 'a menu or sort chevron'],
  ['chevron-right', 'a disclosure chevron; a row that opens'],
  ['chevrons-up-down', 'a picker that opens a menu (the workspace card)'],
  ['circle-check', 'done; the ok severity'],
  ['circle-dashed', 'a reading that cannot be measured'],
  ['circle-dot', 'a live or selected state'],
  ['circle-exclamation-point', 'an error'],
  ['circle-question-mark', 'a page\'s help; an unmeasurable reading'],
  ['circle-stop', 'stop a session'],
  ['circle-x', 'the critical severity'],
  ['clock', 'a time; when an item was added'],
  ['coins', 'a token cost'],
  ['columns-2', 'the split view'],
  ['copy', 'copy; a gap between CLIs'],
  ['copy-plus', 'copy to another CLI'],
  ['database', 'a cache folder (Clean)'],
  ['download', 'an update to download'],
  ['ellipsis', 'more actions'],
  ['external-link', 'open in another app'],
  ['eye', 'the Read files capability of a rule'],
  ['file-text', 'a file; the Edit files capability of a rule'],
  ['flame', 'the most used'],
  ['folder', 'a folder; the project picker'],
  ['folder-clock', 'an old log folder'],
  ['folder-open', 'Show in Finder'],
  ['gauge', 'the Limits page'],
  ['globe', 'the Network capability of a rule'],
  ['grip-vertical', 'a drag handle'],
  ['hard-drive', 'the Data section (Settings)'],
  ['hard-drive-download', 'an install on disk'],
  ['inbox', 'the Inbox page'],
  ['info', 'a note; the note severity'],
  ['key', 'the Secrets capability of a rule'],
  ['layers', 'the Skills page; a skill'],
  ['link', 'an item a CLI reads through another folder (via)'],
  ['link-off', 'a dead hook: the script it points at is missing (the mock\'s `unlink`)'],
  ['list-checks', 'a checklist'],
  ['list-filter', 'a job tile that filters the list; the Filter button'],
  ['loader-circle', 'work in progress (the ring that rotates)'],
  ['lock', 'read-only: owned by a plugin or not writable'],
  ['lock-open', 'a wide allow: an allow rule that opens a whole tool (Rules)'],
  ['message-circle-more', 'a session waiting for the user'],
  ['minus', 'a partly ticked box; nothing set'],
  ['monitor', 'the System appearance'],
  ['moon', 'the dark appearance'],
  ['panel-left', 'hide the sidebar, show the inspector'],
  ['pin', 'pinned; the kept findings'],
  ['plug', 'the Hooks page; a hook'],
  ['plus', 'add'],
  ['refresh-cw', 'reload, try again, scan again'],
  ['scroll-text', 'session logs (Clean)'],
  ['rotate-ccw-clock', 'the Journal (history)'],
  ['search', 'search'],
  ['settings', 'the Settings page'],
  ['shield-exclamation-point', 'an open rule'],
  ['sliders-horizontal', 'the General section (Settings); view options'],
  ['square', 'an empty box'],
  ['square-terminal', 'the Agents page; a CLI (the mock\'s `terminal`)'],
  ['sun', 'the light appearance'],
  ['terminal', 'a command line'],
  ['trash', 'remove'],
  ['triangle-exclamation-point', 'a warning; the warning severity'],
  ['undo-2', 'Undo'],
  ['x', 'close, dismiss'],
];

/** [FrameIcon case, Lucide icon, what it stands for]. The frame's names from before PT8 (RD23, RD37), kept so the screens need no
 *  edit, each with the Lucide glyph that means the same thing. Every Lucide glyph no name here takes gets a case of its own. */
const FRAME_NAMES = [
  ['activity', 'activity', 'the Activity page; its empty state'],
  ['arrowClockwise', 'refresh-cw', 'reload, try again, scan again; a scan in progress'],
  ['arrowCounterClockwise', 'undo-2', 'Undo'],
  ['arrowUp', 'arrow-up', 'an ascending sort column; the Push and deploy capability of a rule'],
  ['caretDown', 'chevron-down', 'a menu or sort chevron'],
  ['chatCircleDots', 'message-circle-more', 'a session waiting for the user'],
  ['check', 'check', 'a ticked box, a chosen menu entry, an allowed rule'],
  ['checkCircle', 'circle-check', 'a session that finished its turn (done)'],
  ['checkCircleFill', 'circle-check', 'the ok severity'],
  ['circleDashed', 'circle-dashed', 'a session whose state cannot be measured'],
  ['circleNotch', 'loader-circle', 'a working session (the ring that rotates)'],
  ['clean', 'brush-cleaning', 'the Clean page'],
  ['clock', 'clock', 'when an item was added'],
  ['clockCounterClockwise', 'rotate-ccw-clock', 'the Journal (Settings: Show Journal)'],
  ['copy', 'copy', 'copy; a gap between CLIs (an Inbox finding)'],
  ['eye', 'eye', 'the Read files capability of a rule'],
  ['fileText', 'file-text', 'the Edit files capability of a rule'],
  ['folderOpen', 'folder-open', 'Show in Finder'],
  ['folderSimple', 'folder', 'the project picker (Rules)'],
  ['gear', 'settings', 'Settings (sidebar)'],
  ['hardDrives', 'hard-drive', 'the Data section (Settings)'],
  ['hooks', 'plug', 'the Hooks page; a hook'],
  ['inbox', 'inbox', 'the Inbox page'],
  ['info', 'info', 'the legend of the CLI logos'],
  ['infoFill', 'info', 'the note severity (information, no action)'],
  ['limits', 'gauge', 'the Limits page; a Window finding (Inbox)'],
  ['link', 'link', 'an item a CLI reads through another folder (via)'],
  ['lockKey', 'key', 'the Secrets capability of a rule'],
  ['lockSimple', 'lock', 'read-only: owned by a plugin or not writable'],
  ['magnifyingGlass', 'search', 'search'],
  ['minus', 'minus', 'a partly ticked box; nothing set'],
  ['plugsConnected', 'globe', 'the Network capability of a rule'],
  ['plus', 'plus', 'add (Add Rule)'],
  ['prohibit', 'ban', 'a denied rule; a dead item to clean'],
  ['pushPin', 'pin', 'the kept findings (Inbox)'],
  ['question', 'circle-question-mark', 'a page\'s help; an unmeasurable reading'],
  ['rules', 'book-open', 'the Rules page'],
  ['shieldWarning', 'shield-exclamation-point', 'an open rule (an Inbox finding)'],
  ['sidebarSimple', 'panel-left', 'hide the sidebar, show the inspector; the inspector\'s empty state'],
  ['skills', 'layers', 'the Skills page; a skill'],
  ['slidersHorizontal', 'sliders-horizontal', 'the General section (Settings)'],
  ['stopCircle', 'circle-stop', 'stop a session'],
  ['subagents', 'bot', 'the Subagents page; a subagent'],
  ['terminalWindow', 'square-terminal', 'a CLI; Show Terminal; the Run commands capability; the Agents page'],
  ['trash', 'trash', 'remove'],
  ['warning', 'triangle-exclamation-point', 'a finding about what a CLI may do (Inbox)'],
  ['warningFill', 'triangle-exclamation-point', 'the warning severity (needs attention)'],
  ['x', 'x', 'close, dismiss'],
  ['xCircleFill', 'circle-x', 'the critical severity'],
];

/** Lucide's notice, as the generated file's header carries it. */
const LUCIDE_CREDIT = 'Lucide (https://lucide.dev), ISC, Copyright (c) 2026 Lucide Icons and Contributors; icons derived from Feather, MIT, Copyright (c) 2013-present Cole Bemis.\n// Changed from the original: the SVG elements are rewritten as absolute move, line and cubic commands. The full licence is Resources/Licenses/Lucide-ISC.txt.';

/** The Lucide set: outlines on the 24 grid, stroked at the mock's 1.7 (`system.md` section 1, "Icons"). */
const LUCIDE_SOURCE = {
  key: 'lucide', label: 'Lucide', pkg: 'lucide-static', license: 'ISC', box: 24, out: 'LucideIconData.swift', type: 'LucideGlyph',
  glyphs: LUCIDE_GLYPHS.map(([icon, meaning]) => [camel(icon), icon, meaning]),
  light: false, lines: true, layerOpacity: 1, outline: 0, lineWidth: 1.7,
  credit: LUCIDE_CREDIT,
  doc: ['The frame\'s interface glyphs (spec PT8), from Lucide: outlines on its 24 x 24 grid, every shape a line stroked at `lineWidth`',
    '(the mock\'s 1.7) with round caps and joins, in one colour; the stroke scales with the icon. `FrameIcon` is how a view picks one.'],
};

/**
 * One icon set and the Swift enum it becomes. `sourceOpacity` is the opacity the set gives its light layer, `layerOpacity`
 * the one the app draws it at; `outline` is the stroke the mock adds to a glyph (system/shared.css `.ico`, in the set's own
 * box units), reproduced so the app's glyphs weigh the same.
 */
const SOURCES = [
  {
    key: 'phosphor', label: 'Phosphor', prefix: 'ph', pkg: '@iconify-json/ph', license: 'MIT', box: 256, suffix: '-duotone',
    glyphs: CONTENT_GLYPHS, out: 'ContentIconData.swift', type: 'ContentGlyph', light: true, sourceOpacity: 0.2, layerOpacity: 0.25, outline: 8,
    credit: 'Phosphor Icons, Copyright (c) 2023 Phosphor Icons, MIT (https://github.com/phosphor-icons/core/blob/main/LICENSE).\n// Changed from the original: the SVG path data is rewritten as absolute move, line and cubic commands and scaled from the 256 grid to 24.',
    doc: ['The sidebar and content glyphs, from Phosphor Duotone, scaled from its 256 grid to a 24 x 24 box. Each has a solid layer and a lighter',
      'one (`SpaceVibeIcon` draws them in one colour, the lighter at `layerOpacity`, both with the kit\'s thin outline `outlineWidth`).'],
  },
  {
    key: 'phosphor-bold', label: 'Phosphor', prefix: 'ph', pkg: '@iconify-json/ph', license: 'MIT', box: 256, suffix: '-bold',
    glyphs: STATE_GLYPHS, out: 'StateIconData.swift', type: 'StateGlyph', light: false, sourceOpacity: 1, layerOpacity: 1, outline: 0,
    credit: 'Phosphor Icons, Copyright (c) 2023 Phosphor Icons, MIT (https://github.com/phosphor-icons/core/blob/main/LICENSE).\n// Changed from the original: the SVG path data is rewritten as absolute move, line and cubic commands and scaled from the 256 grid to 24.',
    doc: ['The session state glyphs of the glance widget (spec GW-R2), from Phosphor Bold, scaled from its 256 grid to a 24 x 24 box:',
      'one layer, drawn in one colour (the state\'s), with no outline; the Bold weight is already the mock\'s.'],
  },
];

// MARK: Glyphs

const DRAW_BOX = 24;

/** Scales path commands from the set's own box to the 24 box the app draws in. */
function scaled(commands, k) {
  return commands.map(([op, ...args]) => [op, ...args.map((v) => v * k)]);
}

/** The layers of one icon: commands and fill rule each. Throws on anything the source's layers cannot hold. */
export function glyphLayers(set, name, source) {
  const icon = set.icons[name];
  if (!icon) throw new Error(`${name}: not in the set`);
  if ((icon.width ?? set.width ?? DRAW_BOX) !== source.box || (icon.height ?? set.height ?? DRAW_BOX) !== source.box) {
    throw new Error(`${name}: not a ${source.box} box`);
  }
  if (icon.left || icon.top || icon.rotate || icon.hFlip || icon.vFlip) throw new Error(`${name}: transformed`);
  const k = DRAW_BOX / source.box;
  const layers = { solid: { commands: [], evenOdd: null }, light: { commands: [], evenOdd: null } };
  for (const element of elements(icon.body)) {
    const key = Math.abs(element.opacity - 1) < 1e-9 ? 'solid' : source.light && Math.abs(element.opacity - source.sourceOpacity) < 1e-9 ? 'light' : null;
    if (!key) throw new Error(`${name}: opacity ${element.opacity}`);
    const layer = layers[key];
    layer.commands.push(...scaled(element.commands, k));
    // One fill rule per layer. A layer that mixes them takes even-odd, which matches as long as its non-zero parts do not
    // overlap anything; check the result against the source (the plan's verification renders both).
    layer.evenOdd = (layer.evenOdd ?? false) || element.evenOdd;
  }
  for (const [key, layer] of Object.entries(layers)) {
    if (key === 'light' && !source.light) {
      if (layer.commands.length) throw new Error(`${name}: a light layer in a single-layer set`);
    } else if (!layer.commands.length) throw new Error(`${name}: no ${key} layer`);
    layer.evenOdd = Boolean(layer.evenOdd);
  }
  return layers;
}

// MARK: Swift

const num = (v) => {
  const s = String(Number(v.toFixed(3)));
  return s === '-0' ? '0' : s;
};

function swiftLines(commands) {
  const lines = [];
  let line = [];
  for (const [op, ...args] of commands) {
    if (op === 'M' && line.length) { lines.push(line.join('; ')); line = []; }
    line.push(`p.${op.toLowerCase()}(${args.map(num).join(', ')})`);
  }
  if (line.length) lines.push(line.join('; '));
  return lines;
}

/** The glyphs of a package set, each with its layers. */
export function packageGlyphs(source, set) {
  return source.glyphs.map(([name, icon, meaning]) => ({ name, icon: icon + source.suffix, meaning, layers: glyphLayers(set, icon + source.suffix, source) }));
}

/** One set as a Swift enum. `from` is what the header names (a package and its version, or a repo file); `lineWidth` is the
 *  stroke of a set with lines, in the 24 box. */
export function swiftSource(source, glyphs, from, lineWidth = 0) {
  const built = [...glyphs].sort((a, b) => a.name.localeCompare(b.name, 'en'));
  const cap = (s) => s[0].toUpperCase() + s.slice(1);
  const layerKeys = source.light ? ['solid', 'light'] : ['solid'];
  const drawn = (g, key) => g.layers[key].commands.length > 0;
  const out = [];
  out.push(`// Generated by scripts/generate-icons.mjs from ${from}. Do not edit; rerun the script.`);
  out.push(`// ${source.credit}`);
  out.push('import CoreGraphics');
  out.push('');
  for (const line of source.doc) out.push(`/// ${line}`);
  out.push(`enum ${source.type}: CaseIterable, GlyphSource {`);
  for (const g of built) out.push(`    /// ${cap(g.meaning)}.`, `    case ${g.name}`);
  out.push('', `    /// The ${source.label} icon the glyph is drawn from.`);
  out.push('    var iconName: String {', '        switch self {');
  for (const g of built) out.push(`        case .${g.name}: "${g.icon}"`);
  out.push('        }', '    }', '');
  out.push(`    var hasLightLayer: Bool { ${source.light} }`);
  out.push(`    var layerOpacity: Double { ${source.layerOpacity} }`);
  out.push(`    var outlineWidth: CGFloat { ${num(source.outline * DRAW_BOX / source.box)} }`);
  if (source.lines) out.push(`    var lineWidth: CGFloat { ${num(lineWidth)} }`);
  out.push('');
  out.push('    /// Whether a layer fills even-odd, where the source cuts a hole.');
  out.push('    func evenOdd(_ layer: GlyphLayer) -> Bool {', '        switch layer {');
  for (const key of ['solid', 'light']) {
    const names = built.filter((g) => g.layers[key].evenOdd).map((g) => `.${g.name}`);
    out.push(`        case .${key}: ${names.length ? `[${names.join(', ')}].contains(self)` : 'false'}`);
  }
  out.push('        }', '    }', '');
  if (built.some((g) => layerKeys.some((key) => drawn(g, key)))) {
    out.push('    func draw(_ layer: GlyphLayer, into p: inout GlyphPen) {', '        switch (self, layer) {');
    for (const g of built) for (const key of layerKeys) if (drawn(g, key)) out.push(`        case (.${g.name}, .${key}): Self.${g.name}${cap(key)}(&p)`);
    if (built.some((g) => !drawn(g, 'solid'))) out.push('        case (_, .solid): break');
    if (!source.light) out.push('        case (_, .light): break');
    out.push('        }', '    }');
  } else {
    out.push('    /// Nothing is filled: every shape is a stroked line.', '    func draw(_ layer: GlyphLayer, into p: inout GlyphPen) {}');
  }
  if (source.lines) {
    out.push('', '    func drawLines(into p: inout GlyphPen) {', '        switch self {');
    for (const g of built) out.push(`        case .${g.name}: Self.${g.name}Lines(&p)`);
    out.push('        }', '    }');
  }
  for (const g of built) {
    for (const key of [...layerKeys, ...(source.lines ? ['lines'] : [])]) {
      if (!drawn(g, key)) continue;
      out.push('', `    private static func ${g.name}${cap(key)}(_ p: inout GlyphPen) {`);
      for (const line of swiftLines(g.layers[key].commands)) out.push(`        ${line}`);
      out.push('    }');
    }
  }
  out.push('}', '');
  return out.join('\n');
}

/** The Lucide glyphs from lucide-static's `icon-nodes.json`: every element is a stroked line on the 24 grid, nothing is filled. */
export function lucideGlyphs(source, nodes) {
  return source.glyphs.map(([name, icon, meaning]) => {
    const node = nodes[icon];
    if (!node) throw new Error(`${icon}: not in lucide-static`);
    const commands = [];
    for (const [tag, attrs] of node) {
      for (const key of Object.keys(attrs)) {
        if (key === 'fill' || key.startsWith('stroke') || key === 'transform') throw new Error(`${icon}: <${tag} ${key}> is not drawn as a plain line`);
      }
      commands.push(...shapeCommands(tag, attrs));
    }
    if (!commands.length) throw new Error(`${icon}: no shapes`);
    return {
      name, icon, meaning,
      layers: { solid: { commands: [], evenOdd: false }, light: { commands: [], evenOdd: false }, lines: { commands } },
    };
  });
}

/**
 * The lookup of the frame: one case per icon a view picks, and the Lucide glyph it takes (PT8). The names from before PT8 come
 * first (`FRAME_NAMES`); every Lucide glyph none of them takes gets a case named after it, so each generated glyph is reachable.
 */
export function frameSource() {
  const lucide = new Map(LUCIDE_SOURCE.glyphs.map(([name, icon, meaning]) => [icon, { name, meaning }]));
  const entries = FRAME_NAMES.map(([name, icon, meaning]) => {
    if (!lucide.has(icon)) throw new Error(`FrameIcon.${name}: ${icon} is not in LUCIDE_GLYPHS`);
    return { name, icon, meaning };
  });
  const taken = new Set(entries.map((e) => e.icon));
  for (const [icon, { name, meaning }] of lucide) if (!taken.has(icon)) entries.push({ name, icon, meaning });
  entries.sort((a, b) => a.name.localeCompare(b.name, 'en'));
  const seen = new Set();
  for (const e of entries) {
    if (seen.has(e.name)) throw new Error(`FrameIcon: ${e.name} twice`);
    seen.add(e.name);
  }
  const cap = (s) => s[0].toUpperCase() + s.slice(1);
  const out = [];
  out.push('// Generated by scripts/generate-icons.mjs from its glyph lists. Do not edit; rerun the script.');
  out.push('');
  out.push('/// Every icon the frame draws (spec PT8), each a Lucide glyph (`LucideGlyph`, the set the dark mock draws). The names from');
  out.push('/// before PT8 stay, so a screen picks `.skills` or `.trash` as before; every other Lucide glyph the mock draws has a case');
  out.push('/// named after it (`.listFilter`, `.chevronRight`). It never returns a v5 Phosphor glyph.');
  out.push('enum FrameIcon: CaseIterable, Sendable {');
  for (const e of entries) out.push(`    /// ${cap(e.meaning)} (Lucide \`${e.icon}\`).`, `    case ${e.name}`);
  out.push('', '    /// The glyph `SpaceVibeIcon` and `FrameGlyph` draw for this icon.');
  out.push('    var glyph: LucideGlyph {', '        switch self {');
  for (const e of entries) out.push(`        case .${e.name}: .${lucide.get(e.icon).name}`);
  out.push('        }', '    }', '}', '');
  return out.join('\n');
}

function main() {
  const [phosphorPath, lucidePath, ...rest] = process.argv.slice(2);
  if (!phosphorPath || !lucidePath || rest.length) {
    console.error('usage: node scripts/generate-icons.mjs <@iconify-json/ph icons.json> <lucide-static icon-nodes.json>');
    process.exit(2);
  }
  const packageOf = (path, name, license) => {
    const pkg = JSON.parse(readFileSync(join(dirname(path), 'package.json'), 'utf8'));
    if (pkg.name !== name) throw new Error(`${path} is not ${name}`);
    if (pkg.license !== license) throw new Error(`${name}: licence changed to ${pkg.license}; check it before shipping`);
    return pkg;
  };
  const phosphor = JSON.parse(readFileSync(phosphorPath, 'utf8'));
  const outputs = SOURCES.map((source) => {
    const pkg = packageOf(phosphorPath, source.pkg, source.license);
    if (phosphor.prefix !== source.prefix) throw new Error(`${phosphorPath} is not ${source.pkg}`);
    return [join(OUT_DIR, source.out), swiftSource(source, packageGlyphs(source, phosphor), `${source.pkg} ${pkg.version}`)];
  });
  const lucidePkg = packageOf(lucidePath, LUCIDE_SOURCE.pkg, LUCIDE_SOURCE.license);
  const lucide = lucideGlyphs(LUCIDE_SOURCE, JSON.parse(readFileSync(lucidePath, 'utf8')));
  outputs.push([join(OUT_DIR, LUCIDE_SOURCE.out), swiftSource(LUCIDE_SOURCE, lucide, `${LUCIDE_SOURCE.pkg} ${lucidePkg.version}`, LUCIDE_SOURCE.lineWidth)]);
  outputs.push([join(OUT_DIR, 'FrameIcon.swift'), frameSource()]);
  // Nothing is written until every set has been read and checked.
  for (const [file, text] of outputs) {
    writeFileSync(file, text);
    console.log(file);
  }
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) main();

