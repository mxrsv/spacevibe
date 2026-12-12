import { useEffect, useState } from 'react'
import type { CoreFailure, CoreIdentity } from '@shared/methods'
import { SidebarProvider } from '@/components/ui/sidebar'
import { Toaster } from '@/components/ui/sonner'
import { TooltipProvider } from '@/components/ui/tooltip'
import { ALL_PAGES, type PageKey } from './pages'
import { AppSidebar } from './Sidebar'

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
    <TooltipProvider>
      <SidebarProvider className="h-full min-h-0">
        <AppSidebar active={page} onSelect={setPage} />
        <main className="flex min-w-0 flex-1 flex-col px-8 pb-6" data-page={page} data-core={core.kind}>
          <header className="flex min-h-18 flex-none items-start justify-between gap-6 pt-4" data-drag>
            <div>
              <h1 className="h-8 text-title font-medium tracking-[-0.015em]">{current.label}</h1>
              <p className="mt-1 leading-5 text-fg-2">
                {core.kind === 'starting' && 'Starting the engine…'}
                {core.kind === 'ready' && `Engine ${core.identity.core.version} is running.`}
                {core.kind === 'failed' && core.message}
              </p>
            </div>
          </header>
        </main>
      </SidebarProvider>
      <Toaster />
    </TooltipProvider>
  )
}
