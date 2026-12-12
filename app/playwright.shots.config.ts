// Headless screenshots for the eye, one per page, on the synthetic home scripts/dev-fixture.sh --shots made.
import { defineConfig } from '@playwright/test'

export default defineConfig({
  testDir: 'test/page-shots',
  timeout: 120_000,
  workers: 1,
  reporter: [['list']],
})
