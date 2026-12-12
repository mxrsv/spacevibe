import { Activity, Book, Bot, BrushCleaning, Gauge, Inbox, Layers, Plug, Settings, Terminal, type LucideIcon } from 'lucide-react'

// The sidebar's pages, groups and order from the approved mock (PT-R3); ⌘1…⌘9 follow this order.
export type PageKey = 'inbox' | 'skills' | 'subagents' | 'hooks' | 'rules' | 'clean' | 'limits' | 'activity' | 'agents' | 'settings'

export interface PageDef {
  key: PageKey
  label: string
  icon: LucideIcon
}

export const NAV_GROUPS: { label: string | null; pages: PageDef[] }[] = [
  { label: null, pages: [{ key: 'inbox', label: 'Inbox', icon: Inbox }] },
  {
    label: 'Equipment',
    pages: [
      { key: 'skills', label: 'Skills', icon: Layers },
      { key: 'subagents', label: 'Subagents', icon: Bot },
      { key: 'hooks', label: 'Hooks', icon: Plug },
      { key: 'rules', label: 'Rules', icon: Book },
    ],
  },
  {
    label: 'Upkeep',
    pages: [
      { key: 'clean', label: 'Clean', icon: BrushCleaning },
      { key: 'limits', label: 'Limits', icon: Gauge },
      { key: 'activity', label: 'Activity', icon: Activity },
    ],
  },
  { label: 'Setup', pages: [{ key: 'agents', label: 'Agents', icon: Terminal }] },
]

export const SETTINGS_PAGE: PageDef = { key: 'settings', label: 'Settings', icon: Settings }

export const ALL_PAGES: PageDef[] = [...NAV_GROUPS.flatMap((g) => g.pages), SETTINGS_PAGE]
