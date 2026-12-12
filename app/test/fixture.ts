// A synthetic home for tests, never under the real home (S-R1). Written by scripts/fixture-home.mjs.
import { execFileSync } from 'node:child_process'
import { mkdtempSync, realpathSync, rmSync, existsSync } from 'node:fs'
import { tmpdir, userInfo } from 'node:os'
import { join, resolve } from 'node:path'

export const REPO = resolve(__dirname, '..', '..')

export function coreBinary(): string {
  const bin = process.env.SPACEVIBE_CORE_BINARY ?? join(REPO, '.build', 'winch-core', 'winch')
  if (!existsSync(bin)) throw new Error(`No core binary at ${bin}; run scripts/build-core.sh ${bin}`)
  return bin
}

export interface FixtureHome {
  dir: string
  env: NodeJS.ProcessEnv
  remove(): void
}

export function makeFixtureHome(): FixtureHome {
  const dir = realpathSync(mkdtempSync(join(tmpdir(), 'winch-app-fixture-')))
  const realHome = userInfo().homedir
  if (dir === realHome || dir.startsWith(realHome + '/')) throw new Error(`refusing: ${dir} is under the real home`)
  execFileSync('node', [join(REPO, 'scripts', 'fixture-home.mjs'), dir], { stdio: 'ignore' })
  const env: NodeJS.ProcessEnv = {
    PATH: process.env.PATH,
    HOME: dir,
    CLAUDE_CONFIG_DIR: join(dir, '.claude'),
    CODEX_HOME: join(dir, '.codex'),
    SPACEVIBE_HOME: join(dir, '.spacevibe'),
    SPACEVIBE_TEST: '1',
    SPACEVIBE_PROC_FIXTURE: join(dir, '.spacevibe', 'activity-proc.json'),
  }
  return { dir, env, remove: () => rmSync(dir, { recursive: true, force: true }) }
}
