# Legal Ops Platform — Design Guide (MVP)

A white-label legal operations platform for law firms. The first customer is SN&A, and the
platform must work for any firm. This guide explains the design so you, your team and the
Claude extension in VS Code can extend it consistently, and later turn it into React + Tailwind.

> Requirement sources: BRD v1.0, SRS v1.0, FAQ v1.0, the SN&A concept walkthrough, and the
> Business Logic Questionnaire + Addendum. Where this guide and the SRS disagree, the SRS wins.

---

## 1. What is in this package

```
Legal_Ops_UI/
├── Legal_Ops_UI_Prototype.html   ← one self-contained clickable prototype (all screens)
├── dist/
│   ├── index.html + styles.css   ← same prototype, stylesheet separate (rebuilt by the generator)
│   └── screens/*.html            ← one static file per screen (developer handoff, no prototype helpers)
├── tailwind.config.js            ← design tokens for Tailwind
├── src/input.css                 ← CSS variables (colours, dark/light), base styles
├── generator/                    ← Python source that writes all HTML (edit this, then rebuild)
│   ├── kit.py                    ← shared components: icons, Button, Badge, Card, KPI, Table, Field, AppShell
│   ├── screens_a.py              ← dashboard, matters, matter workspace, AI assessment, intake
│   ├── screens_b.py              ← compliance, client 360°, team & capacity, branding, users & roles
│   ├── screens_c.py              ← client portal (mobile), platform console
│   ├── screens_d.py              ← calendar, documents, knowledge, reports
│   └── build.py                  ← screen list + router + white-label script; writes ../dist/
├── docs/
│   ├── DESIGN_GUIDE.md           ← this file
│   └── PROMPTS.md                ← ready-to-paste prompts for the Claude extension
└── CLAUDE.md                     ← rules the Claude extension reads automatically
```

## 2. Set up VS Code

1. Unzip and open the `Legal_Ops_UI` folder in VS Code (`File → Open Folder`).
2. Install these extensions:
   - **Claude Code** (Anthropic) — the AI agent. It reads `CLAUDE.md` at the project root.
   - **Tailwind CSS IntelliSense** — class autocomplete and colour previews from `tailwind.config.js`.
   - **Live Preview** (Microsoft) or **Live Server** — open `index.html` and see changes live.
   - **Python** (Microsoft) — for the generator.
   - **Prettier** — format HTML/TSX.
3. Install the build tools once (Node 18+ and Python 3.10+ required):
   ```bash
   npm init -y
   npm i -D tailwindcss@3.4.17
   ```
4. Rebuild after any change (from the project root):
   ```bash
   python3 generator/build.py
   npx tailwindcss -c tailwind.config.js -i src/input.css -o dist/styles.css --minify
   ```
   Tip: ask Claude to add `npm run build` / `npm run watch` scripts for this (see PROMPTS.md #1).
5. Open `dist/index.html` with Live Preview. Use the round grid button
   (bottom right) to jump between screens. That button and the top “Prototype views” bar exist
   only in the prototype — do not build them in the real product.

> Fonts load from Google Fonts (EB Garamond, Lato), so preview with an internet connection.

## 3. Design direction

| Decision | Value | Why |
|---|---|---|
| Style | Trust & Authority + Minimal, case-management dashboard | UI UX Pro Max recommendation for legal services |
| Theme | Dark navy ground, gold accent (SN&A concept) | Client’s chosen look; light mode tokens also exist |
| Headings | EB Garamond 600 | Formal, legal tradition; used only for page/section titles and big numbers |
| Body | Lato 400/700 | Readable at small sizes in dense tables |
| Icons | Lucide-style line icons, 1.75 stroke, 16/20/22 px | One style everywhere; no emoji |
| Density | Dashboard density (8 px rhythm, 16–24 px gaps) | Lawyers scan many records |
| Avoid | Purple/pink AI gradients, colour-only status, tiny text (<12 px) | Credibility and accessibility |

**Product principles (from the BRD/SRS):**
1. *AI prepares, lawyer decides.* Every AI output is labelled “Draft / AI-suggested” until approved.
2. *Client sees only what is approved.* Every client-facing item carries an explicit visibility badge.
3. *One owner per thing.* Matters and obligations always show an accountable owner.
4. *Numbers drill down.* KPI cards and chart rows are links to the filtered records.
5. *Capacity is not performance.* Workload screens say so in plain words.
6. *White-label first.* Never hard-code a firm name, logo or colour.

## 4. Design tokens

All colours are CSS variables in `src/input.css`, exposed to Tailwind in `tailwind.config.js`.
Values use `light-dark(light, dark)`: dark is the default look; the page follows the OS or
`<html data-theme="light|dark">`.

### 4.1 Colour

| Tailwind class | CSS variable | Dark | Light | Use |
|---|---|---|---|---|
| `bg-canvas` | `--canvas` | `#07111B` | `#F6F7F9` | Page background |
| `bg-surface` | `--surface` | `#0B1723` | `#FFFFFF` | Cards, panels |
| `bg-raised` | `--raised` | `#142436` | `#F1F5F9` | Inputs, table headers, nested items |
| `bg-hover` | `--hover` | `#1C2F45` | `#E4E7EC` | Hover fill |
| `border-line` | `--line` | `#1C2F45` | `#E4E7EC` | Default borders/dividers |
| `border-line-strong` | `--line-strong` | `#2A3F5A` | `#CBD5E1` | Secondary buttons, empty states |
| `text-ink` | `--ink` | `#F1F5F9` | `#0F172A` | Primary text |
| `text-muted` | `--muted` | `#94A3B8` | `#475569` | Secondary text (passes 4.5:1) |
| `bg-accent` | `--accent` | `#E9B35E` (firm colour) | same | Primary buttons, active states |
| `text-accent-on` | `--accent-on` | `#07111B` | same | Text on accent (always dark) |
| `bg-accent-subtle` | `--accent-subtle` | accent 18% on navy | accent 16% on white | Selected rows, active nav, highlights |
| `text-accent-text` | `--accent-text` | accent lightened | accent darkened | Links, accent labels |
| `bg-side` … | `--side*` | navy `#0B1723` (both themes) | — | Sidebar is always dark |
| `text-ok` / `bg-ok-bg` | `--ok` | `#4ADE80` / `#0F2E1F` | `#15803D` / `#DCFCE7` | Success, verified, ready |
| `text-warn` / `bg-warn-bg` | `--warn` | `#FBBF24` / `#382A0B` | `#B45309` / `#FEF3C7` | Due soon, awaiting, revision |
| `text-bad` / `bg-bad-bg` | `--bad` | `#F87171` / `#3A1517` | `#B91C1C` / `#FEE2E2` | Overdue, high risk, restricted |
| `text-info` / `bg-info-bg` | `--info` | `#60A5FA` / `#12284A` | `#1D4ED8` / `#DBEAFE` | Neutral progress, info |
| `text-ai` / `bg-ai-bg` | `--ai` | `#38BDF8` / `#0C2A3A` | `#0369A1` / `#E0F2FE` | AI-generated / under review |

**White-label rule:** a firm sets only `--accent`. Every accent tint is derived with
`color-mix()`, and text on the accent stays dark for contrast. Do not add new hard-coded hex values in
markup — add a token instead.

### 4.2 Typography

| Role | Font / size / line-height | Tailwind |
|---|---|---|
| Page title | EB Garamond 600, 30–34/36–40 | `font-serif text-[30px] leading-9 font-semibold` |
| Section title (serif) | EB Garamond 600, 20–26 | `font-serif text-xl` / `text-[26px]` |
| Card title | Lato 700, 16/24 | `text-base font-bold` |
| Body | Lato 400, 14/21 | `text-sm` |
| Small body | Lato 400, 13/19 | `text-[13px]` |
| Caption | Lato 400, 12/16 | `text-xs` |
| Overline label | Lato 700, 12, uppercase, wide tracking | `text-xs font-bold uppercase tracking-wider text-muted` |
| KPI number | Lato 700, 28/32, tabular | `text-[28px] leading-8 font-bold tnum` |
| Mobile body | Lato 400, 15–16 | `text-[15px]` / `text-base` |

Never go below 12 px. Use `tnum` (tabular numbers) for figures in tables and KPIs.

### 4.3 Spacing, radius, elevation

- Spacing scale: 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48 px (Tailwind 1, 2, 3, 4, 5, 6, 8, 10, 12).
- Page padding: `px-4 md:px-8`, vertical `pt-6 pb-24`. Card padding `p-5` (dense tables `p-4`).
- Gaps between cards: `gap-6`; inside cards `gap-3`/`gap-4`.
- Radius: `rounded-sm` 6 (pills) · `rounded-md` 8 (buttons, inputs) · `rounded-lg` 12 (cards) · `rounded-xl` 16 (hero) · `rounded-full` (badges, avatars).
- Elevation: borders, not shadows. Shadows only on floating things (menus, phone frames, portal action card).

### 4.4 Layout and breakpoints

- Desktop shell: sidebar 248 px + content (max 1320 px). Sidebar shows at `lg` (≥1024 px).
- Below 1024 px: sidebar becomes a dark header with a horizontally scrolling nav.
- Grids: `xl:grid-cols-3` with a `xl:col-span-2` main column; side panels drop below on smaller screens.
- Tables never squeeze: each table sits in `.scroll` with a `min-width`.
- Client portal is mobile-first: 360–390 px wide, bottom tab bar (max 5 items), 44–48 px touch targets.

## 5. Components

Every component lives in `generator/kit.py` and maps to one React component later.

| kit.py helper | React component | Variants / props | Notes |
|---|---|---|---|
| `btn(label, v, size, icon, href)` | `<Button>` | variant: primary · secondary · ghost · danger; size: md (40 px) · sm (32 px); optional icon | One primary button per area. Mobile CTAs use 48 px height. |
| `iconbtn(icon, label, dot)` | `<IconButton>` | indicator dot | Always has `aria-label`. |
| `badge(label, tone, dot)` | `<Badge>` | tone: ok · warn · bad · info · ai · neutral · accent | Label always states the status (never colour alone). |
| `avatar(init)` / `person(...)` | `<Avatar>` / `<PersonChip>` | initials, name, sub-line | — |
| `card(title, body, action)` | `<Card>` | title, action link | Bordered surface, 12 px radius. |
| `kpi(tone, label, value, delta, icon, href)` | `<KpiCard>` | tone: gold · blue · green · red · sky | The whole card is a link (drill-down). |
| `table(cols, rows, minw)` | `<DataTable>` | columns, rows, min width | Header row on `bg-raised`; rows hover. Add sorting + `aria-sort` in React. |
| `meter(p)` / `bar(p, tone)` | `<Meter>` / `<ProgressBar>` | 0–100 | Meter colour: ≥70 ok, ≥50 warn, else bad. |
| `field(label, …)` | `<Field>` | input · select · textarea; icon; hint; `ai=True` adds “AI suggested” | Visible label always; 40 px desktop, 48 px mobile. |
| `tabs(items, active)` | `<Tabs>` | — | Underline tabs inside a page. |
| `pills(items, active)` | `<SegmentedControl>` | — | Filters/quick views. |
| `stepper(steps)` | `<Stepper>` | done · now · upcoming | Matter stages, intake steps. |
| `page_head(title, sub, actions)` | `<PageHeader>` | — | Serif title + muted subtitle + actions right. |
| `shell(...)`, `sidebar`, `topbar`, `mobilenav` | `<AppShell>` | active nav, breadcrumb, user | Firm workspace layout. |
| `phone(...)` (screens_c) | — | — | Presentation frame only; not a product component. |

### 5.1 Status → badge tone mapping

Use these consistently everywhere (they follow BRD §10 and SRS §6):

| Domain | Status | Tone |
|---|---|---|
| Matter | Intake, Assessment, On hold, Closed/Archived, Cancelled | neutral |
| Matter | Preparation | info |
| Matter | Active / Execution | ok |
| Matter | Awaiting client / Client review | warn |
| Matter | Hearing scheduled | accent |
| Matter | Unassigned (exception) | bad |
| Document | Requested, Revision required | warn |
| Document | Received | neutral |
| Document | Under review | ai |
| Document | Verified | ok |
| Document visibility | Internal | neutral · Client visible = info · Restricted = bad |
| Task | Not started | neutral · In progress = info · Blocked/Overdue = bad · Awaiting client = warn · Under review = ai · Completed = ok |
| Client action | Sent/Open, Viewed | info · Responded = ai · Overdue = bad · Completed = ok |
| AI assessment | Draft, Needs clarification | warn · Approved = ok · Rejected = bad · Superseded = neutral |
| Compliance | Due in > 30 days | neutral · ≤ 30 days = warn · Overdue = bad · Completed = ok |
| Priority | High = bad · Medium = warn · Low = neutral |
| Capacity | > 100% = bad · 80–100% = warn · < 80% = info |

### 5.2 States every new screen needs

Design these when you add or convert a screen (the prototype mostly shows the filled state):
- **Loading:** skeleton rows/cards in `bg-raised`, no spinners for whole pages.
- **Empty:** short sentence + one primary action (e.g. “No obligations yet · Add obligation”).
- **Error:** inline message near the problem; for failed AI/integration jobs show “Retry” and the manual fallback (SRS ERR-004/005).
- **No permission:** generic “You don’t have access” — never reveal the title of a restricted matter (SRS SEC-AUTH-010).
- **AI working:** “Generating…” with job status; the page stays usable (SRS NFR-003).

## 6. Screen inventory

| # | Screen (hash) | Module | What it shows | Key requirements |
|---|---|---|---|---|
| 1 | Dashboard `#dashboard` | M8 | Greeting, 6 KPIs, AI assistant, hearings, high-attention matters, tasks, capacity, compliance | FR-085, FR-093 |
| 2 | Intake review `#intake` | M1 | Source message, attachments, voice transcript, AI-suggested fields, duplicate warning, mandatory checklist, convert | FR-004–011 |
| 3 | Matters `#matters` | M2/M8 | Quick views, filters, saved view, table with readiness | FR-012, FR-025, FR-086 |
| 4 | Matter workspace `#matter` | M2 | Header, stage stepper, tabs, readiness breakdown, tasks, documents, next hearing, client actions, team, activity | FR-013–024, FR-031 |
| 5 | Calendar `#calendar` | M2/M5 | Week view: hearings, deadlines, meetings, compliance, leave; selected event prep | FR-017, FR-055, INT-003 |
| 6 | Documents `#documents` | SC6 | Verification queue, versions, visibility, audit note | FR-018, FR-107–111, FR-071 |
| 7 | AI assessment `#ai` | M3 | Draft label, summary with sources, issues, references, next-step draft, missing items, risks, similar matters | FR-026–038, AI-001–012 |
| 8 | Client 360° `#client` | M1/CRM | Profile, KPIs, matters, interactions (with visibility), contacts, related entities, obligations, opportunity | FR-001–003, FR-097–099 |
| 9 | Knowledge `#knowledge` | M4 | Search, filters, results with match reasons, permitted preview, link to matter | FR-039–049 |
| 10 | Compliance `#compliance` | M7 | KPIs, register, selected obligation checklist, reminder/escalation history | FR-073–084 |
| 11 | Team & capacity `#team` | M5 | AI team recommendation (needs confirmation), lawyer workload cards, rebalancing | FR-050–060 |
| 12 | Reports `#reports` | M8 | Report catalogue, portfolio report, charts, exports | FR-086–096, REP-01–10 |
| 13 | Firm branding `#branding` | SC9 | White-label settings with live preview (changes the whole prototype) | FR-120–122 |
| 14 | Users & roles `#users` | SC2 | Staff list, MFA status, role permission matrix | FR-100–102, SEC-AUTH |
| 15 | Client portal `#portal` | M6 | Mobile home, matter view, upload | FR-061–072 |
| 16 | Platform console `#platform` | Phase 3 | Firms, onboarding, modules per firm, audited support access | FAQ Q9, Q170 |

### 6.1 Not designed yet (suggested next)

1. Sign-in, MFA, forgot password (firm and client portal).
2. Intake steps 1, 3, 4 (Start, Supporting data, Review & create) and the intake queue list.
3. Matter workspace tabs: Tasks, Documents, Hearings, Team, Internal notes, Client updates, Activity.
4. Clients list (CRM index) and Add client.
5. Notifications centre (in-app list, acknowledge critical alerts).
6. Settings: practice areas, matter types and statuses, checklists/templates, alert rules, audit log viewer.
7. Client portal: Matters list, Documents, Messages, Profile & notification preferences, client-admin user management.
8. External specialist and auditor limited views (BRD R11, R12).
9. Light-mode review of every screen.
10. Empty, loading, error and no-permission states (section 5.2).

## 7. Extending the design (HTML)

### 7.1 Add a new screen

1. Pick the screens file it belongs to (or create `screens_e.py`).
2. Write a function that builds the body with kit helpers and returns `shell(...)`:
   ```python
   from kit import *

   def notifications():
       items = ''.join(
           f'<li class="flex gap-3 p-3 rounded-md bg-raised"><span class="text-accent">{ic(i)}</span>'
           f'<span class="flex-1"><span class="block text-sm font-bold text-ink">{t}</span>'
           f'<span class="block text-xs text-muted">{w}</span></span>{badge(s, tone)}</li>'
           for i, t, w, s, tone in [
               ('calendar', 'Hearing moved to 15 Jan', 'Jamuna Holdings · 5 min ago', 'Acknowledge', 'bad'),
               ('upload', 'Client uploaded board resolution', 'Meghna Agro · 1 h ago', 'New', 'info'),
           ])
       body = page_head('Notifications', 'Critical alerts must be acknowledged.', btn('Mark all read', 'secondary')) \
              + card('Today', f'<ul class="flex flex-col gap-2.5">{items}</ul>')
       return shell('notifications', 'Dashboard', 'Notifications', body)
   ```
3. Register it in `build.py` → `SCREENS` (id, title, group, description, function).
4. If it needs a sidebar link, add it to `NAV` in `kit.py` with its id as the target.
5. Rebuild (section 2, step 4) and check it in Live Preview at 1440 px, 1024 px and 390 px wide.

### 7.2 Rules for new markup
- Use only token classes (`bg-surface`, `text-muted`, `bg-accent`…). No raw hex.
- Use kit helpers before writing new markup. If a pattern repeats twice, add a helper.
- Every icon-only control gets `aria-label`; decorative icons are `aria-hidden` (kit does this).
- Every input has a visible `<label>`; `field()` handles it.
- Status always as a `badge()` with words.
- AI content: label it (`badge('AI suggested','ai')` or “Draft · needs lawyer review”).
- Client-facing items: show visibility (Internal / Client visible / Restricted).
- Sample data only; mark it as sample once per screen when it could be mistaken for real.

## 8. Moving to React + Tailwind

### 8.1 Recommended setup
- Vite + React + TypeScript (or Next.js App Router), Tailwind CSS 3.4, shadcn/ui for headless parts
  (Dialog, DropdownMenu, Popover, Tabs, Tooltip, Toast, Select, Switch, Checkbox).
- Copy `tailwind.config.js` colours/fonts/radius and the `:root` block from `src/input.css`
  into the app’s global CSS. Map shadcn’s variables (`--primary`, `--background`…) to these tokens.
- Icons: `lucide-react` (same icon family as the prototype).
- Routing: `/dashboard`, `/intake/:id`, `/matters`, `/matters/:id/(overview|tasks|documents|…)`,
  `/calendar`, `/documents`, `/knowledge`, `/clients/:id`, `/compliance`, `/team`, `/reports/:report`,
  `/settings/(branding|users|…)`; client portal as a separate app or route group `/portal/*`;
  platform console as a separate app `/platform/*`.

### 8.2 Suggested folders
```
src/
  components/ui/       Button, IconButton, Badge, Avatar, Card, KpiCard, DataTable, Field, Tabs, SegmentedControl, Stepper, Meter
  components/layout/   AppShell, Sidebar, Topbar, MobileNav, PageHeader
  features/            dashboard/, intake/, matters/, calendar/, documents/, ai/, clients/, knowledge/, compliance/, team/, reports/, settings/
  portal/              client portal pages and layout
  lib/status.ts        status → badge tone maps (section 5.1)
  lib/branding.ts      reads tenant branding and sets --accent, firm name, logo
```

### 8.3 Example components

```tsx
// components/ui/badge.tsx
const tones = {
  ok: 'bg-ok-bg text-ok', warn: 'bg-warn-bg text-warn', bad: 'bg-bad-bg text-bad',
  info: 'bg-info-bg text-info', ai: 'bg-ai-bg text-ai', neutral: 'bg-raised text-muted',
  accent: 'bg-accent-subtle text-accent-text',
} as const;
export type Tone = keyof typeof tones;
export function Badge({ tone = 'neutral', dot = true, children }: { tone?: Tone; dot?: boolean; children: React.ReactNode }) {
  return (
    <span className={`inline-flex items-center gap-1.5 rounded-full px-2 py-0.5 text-xs font-bold whitespace-nowrap ${tones[tone]}`}>
      {dot && <span className="w-1.5 h-1.5 rounded-full bg-current" aria-hidden />}
      {children}
    </span>
  );
}
```

```tsx
// components/ui/button.tsx
const variants = {
  primary: 'bg-accent text-accent-on hover:bg-accent-hover',
  secondary: 'bg-raised text-ink border border-line-strong hover:bg-hover',
  ghost: 'text-accent-text hover:bg-accent-subtle',
  danger: 'bg-bad-bg text-bad hover:opacity-90',
};
const sizes = { md: 'h-10 px-4 text-sm', sm: 'h-8 px-3 text-[13px]' };
export function Button({ variant = 'primary', size = 'md', icon: Icon, className = '', ...p }:
  React.ButtonHTMLAttributes<HTMLButtonElement> & { variant?: keyof typeof variants; size?: keyof typeof sizes; icon?: React.ComponentType<{ className?: string }> }) {
  return (
    <button {...p} className={`inline-flex items-center justify-center gap-2 rounded-md font-bold whitespace-nowrap transition-colors ${sizes[size]} ${variants[variant]} ${className}`}>
      {Icon && <Icon className="w-4 h-4" />}{p.children}
    </button>
  );
}
```

```ts
// lib/branding.ts — apply a firm's white-label settings
export function applyBranding(b: { accent: string; name: string; tagline?: string }) {
  document.documentElement.style.setProperty('--accent', b.accent);
  document.title = `${b.name} · Legal Operations`;
}
```

### 8.4 Conversion order
1. Tokens + global CSS → 2. ui components → 3. AppShell → 4. Dashboard → 5. Matters + Matter workspace
→ 6. Intake → 7. Documents → 8. Calendar → 9. AI assessment → 10. Compliance → 11. Client 360° → 12. Team
→ 13. Knowledge → 14. Reports → 15. Settings → 16. Client portal → 17. Platform console (Phase 3).

## 9. Accessibility and quality checklist (before any screen is “done”)

- [ ] Text contrast ≥ 4.5:1 in dark **and** light theme; icons that carry meaning ≥ 3:1.
- [ ] Keyboard: every control reachable, visible focus ring (`--accent`), Escape closes menus/dialogs, focus returns to the opener.
- [ ] Touch targets ≥ 44 px on mobile; ≥ 8 px between targets.
- [ ] No status shown by colour alone.
- [ ] Tables scroll inside their card on small screens; nothing scrolls the page sideways at 360 px.
- [ ] Labels visible on every field; errors appear next to the field.
- [ ] Reduced motion respected (`prefers-reduced-motion`).
- [ ] AI output labelled; client-visible items marked; restricted items never leak titles.
- [ ] Every number that looks clickable is a link to the records behind it.
- [ ] No firm name, logo or colour hard-coded.
