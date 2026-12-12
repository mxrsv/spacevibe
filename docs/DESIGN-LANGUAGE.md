# Winch design language

The look target is the approved dark mock set (`system.md` and the `out/*.png` shots in the owner's scratch folder `~/scratch/spacevibe-reins/2026-11-27-kanu-redesign/`, outside git; eye-approved as mock D51). Where the app and a mock shot differ, the mock wins. Decisions: the [Electron shell spec](specs/2026-12-12-electron-shell.md) (EL6, EL-R4), which carries over PT1, PT4, PT7 to PT10 and PT-R3 to PT-R5 from the [dark mock port spec](specs/2026-12-05-dark-mock-to-swiftui.md). Colour meanings and copy rules are in [PRODUCT.md](../PRODUCT.md); how the app reaches the core is in [shell-data-flow.md](internals/shell-data-flow.md).

## Tokens

Every value lives in one file, [`globals.css`](../app/src/renderer/src/styles/globals.css): shadcn/ui's CSS variables carry the mock's colours, and Tailwind classes read them. Screens use those classes, never a raw colour, size or radius. Nothing checks this automatically yet, so a review does.

- **Colour.** The names follow shadcn, not the mock, and two of them mean something else than they seem: `--primary` is the mock's violet accent (#7256F6: filled primary button, checked box, switch on, the selected-row ring), and `--accent` is shadcn's hover fill (#272527), not the accent. `--muted-foreground` is text level 3 (also `text-fg-3`); level 2 is `--fg-2`. `--destructive` is for errors and Stop only. The mock's tokens shadcn has no slot for are extra variables: `--raised`, `--hover-line`, `--press`, `--primary-hover`, `--primary-press`, `--primary-text`, `--meter` and `--meter-hi` (usage meters are neutral grey, never a state colour, D43), `--ok`, `--warn`, `--brand-from` and `--brand-to`.
- **Type.** Inter is the only typeface (OFL, bundled from [`assets/`](../app/src/renderer/src/assets)). Tailwind's type scale is replaced by the mock's seven sizes, each with its line height: `text-caption` 12, `text-small` 13, `text-body` 14, `text-lead` 15, `text-figure` 17, `text-title` 25, `text-hero` 68. Tailwind's `text-xs`, `sm`, `base`, `lg`, `xl` and `2xl` map onto the first six, so stock shadcn classes land on the scale. Weights are 400 and 500 only: `font-semibold` and `font-bold` draw at 500.
- **Radii.** 4, 6, 8, 10 and 14 (`rounded-xs`, `sm`, `md`, `lg`, `xl`; D47).
- **Dark only (PT4).** The values sit on `:root` and `<html>` carries `dark`; there is no light theme and no theme control.

## Components

The kit is shadcn/ui on Base UI, in [`components/ui`](../app/src/renderer/src/components/ui). A component carries the theme as soon as it is added, but its stock heights, radii and fills are shadcn's, not the mock's: it is reshaped to the mock (`system.md`) before a page uses it, and a page never restyles it locally. Reshaped so far: Button (heights 40, 32 and 24; radii 10, 8 and 6; the D44 fills) and Sidebar (240 wide, 36 px items 2 px apart, group labels). A page that needs something the kit lacks gets a new shared component first.

Icons are Lucide through `lucide-react` (1.87.0, the set the mock uses; PT8), drawn at stroke 1.7. No other icon set is used.

## Rules a screen keeps

- Green, amber and red mean state only (`--ok`, `--warn`, `--destructive`); category and CLI identity never reuse them ([PRODUCT.md](../PRODUCT.md)).
- Stop is the one red action, and its confirmation is the only red confirming button (PT9). Stop has no Undo; every other write answers with one toast whose Undo calls `journal.undo` on the entry the write returned.
- Button labels are Title Case; other copy is sentence case (PT9).
- Settings is a page of the main window, with no hero row (PT7).

## Checking the look

`scripts/dev-fixture.sh --shots <dir>` writes one headless 1440 x 900 PNG per page (`<page>.png`) on a synthetic home; `SPACEVIBE_SHOT_SCREEN` takes a comma list of page keys. A shot is compared with its mock shot by eye; a headless shot proves neither keyboard behaviour nor the owner's approval.
