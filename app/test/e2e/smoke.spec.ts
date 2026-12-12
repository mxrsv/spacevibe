// Launches the built app (out/) on a synthetic home with SPACEVIBE_TEST=1 and checks that the core answered, that
// the renderer has no Node access and that the bridge refuses a method outside the list (EL-R6, EL-A4).
import { _electron as electron, expect, test } from '@playwright/test'
import { mkdirSync } from 'node:fs'
import { join } from 'node:path'
import { coreBinary, makeFixtureHome } from '../fixture'

test('the app starts its core on the fixture home', async () => {
  const home = makeFixtureHome()
  const app = await electron.launch({
    args: [join(__dirname, '..', '..', 'out', 'main', 'index.js')],
    env: { ...home.env, SPACEVIBE_CORE_BINARY: coreBinary(), WINCH_HEADLESS: '1' },
  })
  try {
    const page = await app.firstWindow()
    await expect(page.locator('main[data-core]')).toHaveAttribute('data-core', 'ready', { timeout: 20_000 })
    const nav = page.locator('[data-slot="sidebar-menu-button"]')
    await expect(nav).toHaveCount(10)

    const isolated = await page.evaluate(() => ({
      require: typeof (globalThis as Record<string, unknown>).require,
      process: typeof (globalThis as Record<string, unknown>).process,
    }))
    expect(isolated).toEqual({ require: 'undefined', process: 'undefined' })

    const refused = await page.evaluate(() =>
      (window.winch.call as (m: string) => Promise<unknown>)('initialize').then(
        () => 'accepted',
        (f: { code: number }) => f.code,
      ),
    )
    expect(refused).toBe(-32601)

    const rows = await page.evaluate(() => window.winch.call<{ items: unknown[] }>('loadout.rows').then((r) => r.items.length))
    expect(rows).toBeGreaterThan(0)

    await nav.filter({ hasText: 'Limits' }).click()
    await expect(page.locator('main h1')).toHaveText('Limits')
    await expect(nav.filter({ hasText: 'Limits' })).toHaveAttribute('aria-current', 'page')

    if (process.env.WINCH_SHOT_DIR) {
      mkdirSync(process.env.WINCH_SHOT_DIR, { recursive: true })
      await page.setViewportSize({ width: 1440, height: 900 })
      await page.screenshot({ path: join(process.env.WINCH_SHOT_DIR, 'frame.png') })
    }
  } finally {
    await app.close()
    home.remove()
  }
})

