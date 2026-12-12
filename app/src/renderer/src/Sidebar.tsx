import { NAV_GROUPS, SETTINGS_PAGE, type PageDef, type PageKey } from './pages'

function NavItem({ page, active, onSelect }: { page: PageDef; active: boolean; onSelect: (key: PageKey) => void }) {
  const Icon = page.icon
  return (
    <a
      className={active ? 'on' : undefined}
      title={page.label}
      role="button"
      tabIndex={0}
      aria-current={active ? 'page' : undefined}
      onClick={() => onSelect(page.key)}
      onKeyDown={(e) => {
        if (e.key === 'Enter' || e.key === ' ') {
          e.preventDefault()
          onSelect(page.key)
        }
      }}
    >
      <Icon className="ic" size={17} strokeWidth={1.7} />
      <span>{page.label}</span>
      <em />
    </a>
  )
}

export function Sidebar({ active, onSelect }: { active: PageKey; onSelect: (key: PageKey) => void }) {
  return (
    <aside className="side">
      <div className="lights" />
      <div className="brand">
        <span className="logo">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#fff" strokeWidth="2.2" strokeLinecap="round">
            <circle cx="12" cy="12" r="3.2" fill="#fff" stroke="none" />
            <path d="M4.5 16.5c-2-3.5 1-9 6-11.5" />
            <path d="M19.5 7.5c2 3.5-1 9-6 11.5" />
          </svg>
        </span>
        <span className="brand-name">Winch</span>
      </div>
      <nav>
        {NAV_GROUPS.map((group) => [
          group.label ? (
            <div className="nav-label" key={`label-${group.label}`}>
              {group.label}
            </div>
          ) : null,
          ...group.pages.map((p) => <NavItem key={p.key} page={p} active={active === p.key} onSelect={onSelect} />),
        ])}
      </nav>
      <div className="side-foot">
        <nav className="set">
          <NavItem page={SETTINGS_PAGE} active={active === 'settings'} onSelect={onSelect} />
        </nav>
      </div>
    </aside>
  )
}
