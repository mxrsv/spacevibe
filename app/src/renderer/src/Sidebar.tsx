import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarGroup,
  SidebarGroupLabel,
  SidebarHeader,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
} from '@/components/ui/sidebar'
import { NAV_GROUPS, SETTINGS_PAGE, type PageDef, type PageKey } from './pages'

function NavItem({ page, active, onSelect }: { page: PageDef; active: boolean; onSelect: (key: PageKey) => void }) {
  const Icon = page.icon
  return (
    <SidebarMenuItem>
      <SidebarMenuButton isActive={active} aria-current={active ? 'page' : undefined} onClick={() => onSelect(page.key)}>
        <Icon strokeWidth={1.7} />
        <span>{page.label}</span>
      </SidebarMenuButton>
    </SidebarMenuItem>
  )
}

// The window's sidebar (mock section 2): traffic-light row, brand row, grouped nav, Settings pinned to the bottom.
export function AppSidebar({ active, onSelect }: { active: PageKey; onSelect: (key: PageKey) => void }) {
  return (
    <Sidebar collapsible="none" className="border-r border-sidebar-border px-3 pb-3">
      <SidebarHeader className="gap-0 p-0">
        <div className="h-10" data-drag />
        <div className="flex h-10 items-center gap-2 px-1.5">
          <span className="grid size-7 place-items-center rounded-md bg-linear-145 from-brand-from to-brand-to">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#fff" strokeWidth="2.2" strokeLinecap="round" aria-hidden>
              <circle cx="12" cy="12" r="3.2" fill="#fff" stroke="none" />
              <path d="M4.5 16.5c-2-3.5 1-9 6-11.5" />
              <path d="M19.5 7.5c2 3.5-1 9-6 11.5" />
            </svg>
          </span>
          <span className="text-lead font-medium tracking-[-0.01em] text-foreground">Winch</span>
        </div>
      </SidebarHeader>
      <SidebarContent className="gap-0 pt-2">
        {NAV_GROUPS.map((group) => (
          <SidebarGroup key={group.label ?? 'top'}>
            {group.label && <SidebarGroupLabel>{group.label}</SidebarGroupLabel>}
            <SidebarMenu>
              {group.pages.map((p) => (
                <NavItem key={p.key} page={p} active={active === p.key} onSelect={onSelect} />
              ))}
            </SidebarMenu>
          </SidebarGroup>
        ))}
      </SidebarContent>
      <SidebarFooter className="p-0">
        <SidebarMenu>
          <NavItem page={SETTINGS_PAGE} active={active === 'settings'} onSelect={onSelect} />
        </SidebarMenu>
      </SidebarFooter>
    </Sidebar>
  )
}
