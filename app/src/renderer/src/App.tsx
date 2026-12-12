import { useEffect, useState } from 'react'
import type { CoreFailure, CoreIdentity } from '@shared/methods'
import { ALL_PAGES, type PageKey } from './pages'
import { Sidebar } from './Sidebar'

type CoreState = { kind: 'starting' } | { kind: 'ready'; identity: CoreIdentity } | { kind: 'failed'; message: string }

export function App() {
  const [page, setPage] = useState<PageKey>('skills')
  const [core, setCore] = useState<CoreState>({ kind: 'starting' })

  useEffect(() => {
    window.winch.identity().then(
      (identity) => setCore({ kind: 'ready', identity }),
      (failure: CoreFailure) => setCore({ kind: 'failed', message: failure.message }),
    )
  }, [])

  // ⌘1…⌘9 open the pages in sidebar order.
  useEffect(() => {
    const onKey = (event: KeyboardEvent) => {
      if (!event.metaKey || event.altKey || event.ctrlKey) return
      const n = Number(event.key)
      if (n >= 1 && n <= 9 && ALL_PAGES[n - 1]) {
        event.preventDefault()
        setPage(ALL_PAGES[n - 1].key)
      }
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [])

  const current = ALL_PAGES.find((p) => p.key === page) ?? ALL_PAGES[0]
  return (
    <div className="app">
      <Sidebar active={page} onSelect={setPage} />
      <main className="main" data-page={page} data-core={core.kind}>
        <header className="head">
          <div>
            <h1>{current.label}</h1>
            <p>
              {core.kind === 'starting' && 'Starting the engine…'}
              {core.kind === 'ready' && `Engine ${core.identity.core.version} is running.`}
              {core.kind === 'failed' && core.message}
            </p>
          </div>
        </header>
      </main>
    </div>
  )
}
