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
│   ├── screens_a.py              ← dashboard, matters, matter workspace, Assessment (case brief), intake
│   ├── screens_b.py              ← compliance, client 360°, team & capacity, branding, users & roles
│   ├── screens_c.py              ← platform console, prototype bar
│   ├── screens_d.py              ← calendar, documents, knowledge, reports
│   ├── screens_e.py              ← intake journey, matters board, matter workspace tabs, close, AI start, tasks
│   ├── screens_f.py              ← client portal journey (13 mobile screens)
│   ├── screens_g.py              ← sign-in/MFA, clients, notifications, search, help, team allocation, settings, states
│   ├── dialogs.py                ← every dialog (one copy per page), each with a real outcome
│   ├── screen_docs.py            ← hand-written notes per screen (users, purpose, rules, requirements)
│   └── build.py                  ← screen list + router + interactions + white-label script; writes ../dist/, CSS and the single-file prototype
├── docs/
│   ├── DESIGN_GUIDE.md           ← this file
│   ├── SCREENS.md                ← generated catalogue: every screen and dialog, its flows and rules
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
   ```
   This writes `dist/`, rebuilds `dist/styles.css` (local Tailwind, or `npx tailwindcss@3.4.17` if not installed) and then
   refreshes `Legal_Ops_UI_Prototype.html` with the CSS inlined. If Tailwind cannot run, it warns and inlines the existing CSS.
   Tip: ask Claude to add `npm run build` / `npm run watch` scripts for this (see PROMPTS.md #1).
5. Open `dist/index.html` with Live Preview. Use the round grid button
   (bottom right) to jump between screens. That button and the top “Prototype views” bar exist
   only in the prototype — do not build them in the real product.

> Inter loads from Google Fonts, so preview with an internet connection.

## 3. Design direction

| Decision | Value | Why |
|---|---|---|
| Style | Trust & Authority + Minimal, case-management dashboard | UI UX Pro Max recommendation for legal services |
| Theme | Dark navy ground, gold accent (SN&A concept) | Client’s chosen look; light mode tokens also exist |
| Headings | Inter 600 (`font-display`, tracking −0.02em) | Clean and neutral; page/section titles and big numbers |
| Body | Inter 400/500/700 | Very readable at small sizes in dense tables; tabular numbers (`tnum`) |
| Icons | Lucide-style line icons, 1.75 stroke, 16/20/22 px | One style everywhere; no emoji |
| Density | Dashboard density (8 px rhythm, 16–24 px gaps) | Lawyers scan many records |
| Avoid | Purple/pink outside the dashboard AI shortcut tiles (`violet`, `rose`: Dec 2026, to match the concept walkthrough), colour-only status, tiny text (<12 px) | Credibility and accessibility |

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
| Page title | Inter 600, 30–34/36–40 | `font-display text-[30px] leading-9 font-semibold` |
| Section title (display) | Inter 600, 20–26 | `font-display text-xl` / `text-[26px]` |
| Card title | Inter 700, 16/24 | `text-base font-bold` |
| Body | Inter 400, 14/21 | `text-sm` |
| Small body | Inter 400, 13/19 | `text-[13px]` |
| Caption | Inter 400, 12/16 | `text-xs` |
| Overline label | Inter 700, 12, uppercase, wide tracking | `text-xs font-bold uppercase tracking-wider text-muted` |
| KPI number | Inter 700, 28/32, tabular | `text-[28px] leading-8 font-bold tnum` |
| Mobile body | Inter 400, 15–16 | `text-[15px]` / `text-base` |

Never go below 12 px. Use `tnum` (tabular numbers) for figures in tables and KPIs.

### 4.3 Spacing, radius, elevation

- Spacing scale: 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48 px (Tailwind 1, 2, 3, 4, 5, 6, 8, 10, 12).
- Page padding: `px-4 md:px-8`, vertical `pt-6 pb-24`. Card padding `p-5` (dense tables `p-4`).
- Gaps between cards: `gap-6`; inside cards `gap-3`/`gap-4`.
- Radius: `rounded-sm` 6 (pills) · `rounded-md` 8 (buttons, inputs) · `rounded-lg` 12 (cards) · `rounded-xl` 16 (hero) · `rounded-full` (badges, avatars).
- Elevation: borders, not shadows. Shadows only on floating things (menus, dialogs, toasts).

### 4.4 Layout and breakpoints

- Desktop shell: sidebar 248 px + content (max 1320 px). Sidebar shows at `lg` (≥1024 px).
- Sidebar groups (`kit.NAV`): Workspace (Dashboard, Intake, Matters, Tasks, Clients, Calendar, Documents, Archive → `#knowledge`),
  Operations (Compliance, Team & Capacity, Reports). The AI assistant (`#ai-start`) is not in the menu; open it from the dashboard banner or Help & Support.
- Below 1024 px: sidebar becomes a dark sticky header with a hamburger (44 px, `aria-label="Open menu"`) that opens the full
  grouped nav as a left drawer (`kit.nav_drawer()`, native `<dialog>`): focus moves to Close, Escape / backdrop / any link closes it,
  focus returns to the hamburger. The vendor console uses the same drawer. Never use a horizontally scrolling nav row.
- Grids: `xl:grid-cols-3` with a `xl:col-span-2` main column; side panels drop below on smaller screens.
- Tables never squeeze: each table sits in `.scroll` with a `min-width`.
- Client portal is responsive and mobile-first, in its own shell (`pscreen()` in `screens_f.py`):
  - **< 768 px (phones):** brand header, single column, fixed bottom tab bar (5 items, safe-area padding), 48 px controls, full-width CTAs.
  - **768–1023 px (tablets):** sticky top bar with brand, the 5 links, notifications and profile; content in one or two columns.
  - **≥ 1024 px (desktop):** same top bar; content up to 1152 px in 2–3 columns (main + side panel). Messages use a conversation list + thread layout.
  - No phone frames: what you see at each width is the real layout.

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
| `act(dialog, toast, go, close)` / `btn(..., dialog=, toast=, go=)` | `onClick` handlers | — | Prototype behaviour. In React: open a Dialog, show a Toast, navigate. |
| `modal(id, title, body, actions)` (dialogs.py) | `<Dialog>` (shadcn) | — | Native `<dialog>`: Escape closes, focus returns to the opener. |
| `filt(label, opts)` | `<Select>` filter chip | — | Labelled select; replaces inert “dropdown” buttons. |
| `tabpanels(name, items)` | `<Tabs>` (shadcn) | — | In-page tabs with `role=tablist` and arrow keys. `tabs()` = linked tabs (separate routes). |
| `stepper(steps)` | `<Stepper>` | done · now · upcoming; done steps link back | Moved into kit.py. |
| `state_empty/error/loading/denied/working` | `<EmptyState>` etc. | — | Section 5.2 patterns; see `#states`. |
| `settings_page(...)`, `settings_nav(active)` | `<SettingsLayout>` | — | Shared settings shell. |
| `linkcard`, `note`, `dl`, `timeline`, `checkrow`, `dropzone`, `richtext`, `overline` | small layout parts | — | Reuse before writing new markup. |
| `stat_tile(tone, label, value, delta, icon, href, trend, delta_tone)` | `<StatTile>` | tone: gold · blue · green · red · sky · amber; trend up/down | Dashboard KPI: tinted gradient tile, big number, delta in words. Always a link to the filtered records. |
| `panel(title, body, action, href, sub, pad)` | `<Panel>` | `pad=''` for a grid of cards with no outer card | Dashboard section: heading and “View all →” sit above the card. |
| `action_tile(tone, icon, label, sub, href, dialog)` | `<ActionTile>` | link or dialog button | AI shortcuts and quick actions. |
| `matter_card(...)` | `<MatterCard>` | lead or “Assign lead” | Matter summary card: stage badge, ID, next date, readiness, lead. |

**Tints (dashboard look).** `.tint-accent|info|ok|warn|bad|ai` set `--tint` (fills, borders) and `--tint-ink` (text, 4.5:1 in both
themes). `.tile` = tinted gradient card, `.tint-chip` = icon or date chip, `.tint-text` = tinted text. `.ai-banner` is the AI banner background. All are built from existing tokens with `color-mix()` in `src/input.css`,
so they follow the firm accent: no new colours.
`kpi()` renders a `stat_tile` (delta in the tile's tone); wrap KPI rows in `KPI_GRID` (2 per row on phones).

**Dashboard hero.** Full-width dark band (`.hero`, dark in both themes) with the photo as its own layer (`.hero-photo .hero-img`):
right-aligned, filling the strip above the KPI tiles so the whole statue shows. It fades out slowly like the concept walkthrough:
eased 12-stop masks on the left, bottom and top edges (no banding), a navy colour grade and a vignette, so text over it keeps 4.5:1.
A replacement photo should be wide (about 2.3:1) with the subject on the right third. KPI tiles
overlap the bottom of the band. A small “View as” select sits in the top-right corner (own row on phones) with the walkthrough’s two firm roles:
Firm Management and Lawyer / Associate (Team Resource Update is management only; clients use the portal); a `<select data-panel>`
switches `[data-panel-of]` blocks like a radio does. Text: greeting, “Here’s what’s happening at {firm} today.”, the firm motto as a gold-quoted italic line with a short gold rule,
and over the photo (≥1280 px) the firm values, a gold rule, the firm name and tagline. All white-label: `data-firm-name`,
`data-firm-tagline`, `data-firm-values`, `data-firm-motto` and the photo are set in Settings → Firm branding. The default photo is `src/assets/dashboard-hero.jpg` (original AI-generated
image, no text); `build.py` inlines it only in pages that show the dashboard.

**Dashboard sections (as the concept walkthrough, nothing else).** Hero · 4 KPI tiles (Active Matters, Active Clients,
Upcoming Hearings, Pending Tasks) · AI banner · Recent Matters (4 cards) · Upcoming Hearings + Tasks For Today ·
Team Resource Update (management) · Quick Actions · Compliance & Renewal Alerts. Priority badges: High red, Medium blue, Low green.

**AI banner (dashboard).** `.ai-banner` (dark in both themes, starfield) with a decorative planet (`.ai-orb`, `.ai-flare`),
“{firm} AI assistant” overline, title, “Try AI Assistant →” and a `.ai-tray` of four tinted shortcut tiles (violet, info, ok, rose).
The description says drafts always need lawyer approval.
| `pscreen(sid, inner, tab, chrome)` (screens_f) | `<PortalLayout>` | signed-in / signed-out | Responsive portal shell: bottom tabs below 768 px, top bar from 768 px. |
| `ptop`, `pcard`, `pbtn`, `mrow`, `lawyer_card` (screens_f) | portal parts | — | Page header, card, 48 px CTA, matter card, lawyer contact. |

### 5.1 Status → badge tone mapping

Use these consistently everywhere (they follow BRD §10 and SRS §6):

| Domain | Status | Tone |
|---|---|---|
| Matter | Intake, Assessment, On hold, Closed/Archived, Cancelled | neutral |
| Matter | Preparation | info |
| Matter | Active / Execution, Completed | ok |
| Matter | Awaiting client / Client review | warn |
| Matter | Hearing scheduled | accent |
| Matter | Unassigned (exception) | bad |
| Document | Requested, Revision required | warn |
| Document | Received, Scanning, Archived | neutral · Quarantined = bad |
| Document | Under review | ai |
| Document | Verified | ok |
| Document visibility | Internal | neutral · Client visible = info · Restricted = bad |
| Task | Not started, Cancelled | neutral · In progress = info · Blocked/Overdue = bad · Awaiting client = warn · Under review = ai · Completed = ok |
| Client action | Sent/Open, Viewed | info · Responded = ai · Overdue = bad · Completed = ok |
| Assessment (case brief) versions; section labels: AI draft = ai · Edited = info · Approved = ok | Draft, Needs clarification | warn · Approved = ok · Rejected = bad · Superseded = neutral |
| Compliance | Due in > 30 days | neutral · ≤ 30 days = warn · Overdue = bad · Completed = ok |
| Priority | High = bad · Medium = warn · Low = neutral |
| Capacity | > 100% = bad · 80–100% = warn · < 80% = info |

**Document visibility** uses exactly three labels everywhere: *Internal*, *Client visible*, *Restricted* (`kit.VIS`, `vis_badge()`,
`vis_choice()`). New documents take the firm default for their type (Settings → Matter setup, SRS FR-122; AI drafts are fixed to
Internal). Changing it later always goes through the **Change visibility** dialog (`dlg-visibility`): reason required, a suitability
check for Client visible, an access list for Restricted, and an audit entry. Never change visibility with a plain dropdown.

### 5.2 Matter lifecycle (Dec 2026)

Stages (the stepper on every matter screen, `MATTER_STAGES` in `screens_a.py`):
**Intake → Assessment → Preparation → Active → Completed → Closed.**

| Stage | Reached when | How |
|---|---|---|
| Active | Filed or work under way (filing, hearings, negotiation, drafting) | Change status → Active, reason required |
| Completed | Legal work done (judgment/order received, settlement signed, deliverable accepted, withdrawn) but admin still open | `#matter-close` step 1 · Mark completed; only from Active |
| Closed | Closing checklist done: final order uploaded, closing update approved, final bill, originals returned, tasks finished | `#matter-close` step 2 · Close matter; only from Completed. Archived and read-only; reopen needs a reason |

Awaiting client, Hearing scheduled and On hold are temporary statuses inside Active. They are shown as a badge on the
current step (`stepper` 5th tuple item), never as extra steps. Done steps link back: Intake → `#intake`, Assessment → `#ai`.
Proposed in the UI pending confirmation against SRS §6.

### 5.3 States every new screen needs

Design these when you add or convert a screen (the prototype mostly shows the filled state):
- **Loading:** skeleton rows/cards in `bg-raised`, no spinners for whole pages.
- **Empty:** short sentence + one primary action (e.g. “No obligations yet · Add obligation”).
- **Error:** inline message near the problem; for failed AI/integration jobs show “Retry” and the manual fallback (SRS ERR-004/005).
- **No permission:** generic “You don’t have access” — never reveal the title of a restricted matter (SRS SEC-AUTH-010).
- **AI working:** “Generating…” with job status; the page stays usable (SRS NFR-003).

## 6. Screen inventory

64 screens, checked against the SN&A concept walkthrough (10 modules, 54 concept screens) and the SRS.
Open the round button in the prototype for the grouped list. Every link, button and dialog leads somewhere.

| Journey (walkthrough module) | Screens (hash) | Key requirements |
|---|---|---|
| Sign in | `#signin` → `#mfa` → `#dashboard`; `#forgot` | SEC-AUTH-001/002 |
| 01 Dashboard | `#dashboard` (role view select), `#notifications`, `#search`, `#tasks` | FR-085, FR-093, FR-103, FR-112–115 |
| 02 New matter intake | `#intake-queue` → `#intake-start` (1 source & documents) → `#intake` (2 automation suggestion, WhatsApp screenshot) or `#intake-email` (2 automation suggestion, pasted email) → `#intake-team` (3 assign team) → `#intake-verify` (4 details & verify, **Create matter**) → back to `#intake-queue` with a success message | FR-004–012, FR-116 |
| 03 All matters | `#matters` ↔ `#matters-board` | FR-025, FR-086 |
| 04 Matter workspace | `#matter`, `#matter-tasks`, `#matter-docs`, `#matter-hearings`, `#ai`, `#matter-team`, `#matter-notes`, `#matter-updates`, `#matter-activity`, `#matter-close` | FR-013–024, FR-031 |
| 05 Assessment (case brief) | `#ai-start` (from the dashboard banner, not the menu) → `#ai` (formats, generate, edit, approve / reject, export PDF) | FR-026–038, AI-001–012 |
| 06 Team allocation | `#team` → `#team-assign` (3 steps) / `#team-member` / `#team-calendar`; rebalance dialog | FR-050–060 |
| 07 Compliance | `#compliance` (+ add obligation, request documents, evidence & complete dialogs), `#settings-alerts` | FR-073–084 |
| 08 Client 360° | `#clients` → `#client` (tabs: overview, matters, documents, interactions, obligations, notes) | FR-001–003, FR-097–099 |
| 09/10 Client mobile | `#portal` (journey index) → `#portal-signin`, `-home`, `-matters`, `-matter`, `-action`, `-upload`, `-sent`, `-docs`, `-messages`, `-updates`, `-profile`, `-users`, `-help`, `-forgot` | FR-061–072 |
| Also | `#calendar`, `#documents`, `#knowledge` (Archive) → `#knowledge-record` (Archive record), `#reports`, `#help` | FR-017, FR-039–049, FR-086–096 |
| Settings | `#branding`, `#users`, `#settings-matters`, `#settings-templates`, `#settings-alerts`, `#settings-audit` | FR-100–102, FR-117–122 |
| States | `#states`, `#denied` | §5.3, SEC-AUTH-010, ERR-004/005 |
| Miaki console (vendor) | `#vendor-signin`, `#platform` (overview), `#vendor-firms` → `#vendor-firm`, `#vendor-onboard`, `#vendor-plans`, `#vendor-billing`, `#vendor-support`, `#vendor-chat`, `#vendor-status`, `#vendor-team`, `#vendor-audit`; firm side `#support`, `#settings-subscription` | FAQ Q9, Q170; §6.3 |

Every screen and dialog is described in **`docs/SCREENS.md`** (users, purpose, sections, rules, requirements,
where it is reached from, where it leads, dialogs and their outcomes). It is generated on each build, and the
build fails if a screen has no entry in `generator/screen_docs.py`.

### 6.0 Intake capture: no direct WhatsApp or email connection
The platform does not connect to WhatsApp or to any mailbox. Intake step 1 (`#intake-start`) is one simple form (Dec 2026 decision):

| Field | Control | Rule |
|---|---|---|
| Client name * | Text box with suggestions of existing clients (`datalist`) | New names allowed; the client record is confirmed in step 3 |
| Matter type | Dropdown from the firm's list (Settings → Matter setup), starts as *Not set* | Optional at step 1; suggested in step 2 if empty; required at step 4 |
| Source type * | Multi-select toggle chips (`kit.chip_checks`): WhatsApp, Email, Phone call, Meeting, Letter or courier, Walk-in, Other | At least one; a request can arrive through several channels |
| Request * | Rich text (`kit.richtext`): bold, italic, underline, bulleted/numbered list, clear formatting | Type it, or paste the WhatsApp chat or email text |
| Attachments | Multiple files (`kit.dropzone`) | WhatsApp screenshots, email attachments, letters, voice notes; originals kept unchanged |

Client portal requests arrive in the queue by themselves.

**Step 2 · Automation suggestion** (no “AI” wording on this step) (`#intake`, `#intake-email`), Dec 2026 layout:
1. **Suggested summary** – summary, then *Issues* and *Laws that may apply* as checklists, all ticked by default. Only ticked
   items go into the matter draft; staff can add items. Labelled “Draft · lawyer to confirm” (rule 5 without the word AI).
   Below it, **Similar past matters** – same matter type, from the **firm archive** and **published judgments** in third-party
   databases (Manupatra, BD Law Services, Digital BLD, BD LPR, AIN BD). Each card shows the source name on the right
   (`src_tag`: firm archive in accent, third party neutral with a globe), outcome badge and “% similar”.
   Each row opens a detail dialog (`dlg-pc-<id>`): source, why it matched, outcome/holding, issues, laws, documents;
   actions “Use as reference” and “Open full record” (`#knowledge-record`) or “Open in <source>”. Firm archive items are
   access-checked, other clients' names hidden, Internal.
2. **Suggested fields** – client match, title, matter type (optional, *Not set* allowed), practice area, urgency, forum,
   opposing party, key date, each tagged “Suggested” with a confidence circle (`conf()`: full / half / quarter filled = high / medium / low, green/amber/red, tooltip + aria-label; `conf_legend()` explains it).
3. **Required documents** – the firm's checklist for the selected matter type (Settings → Matter setup), matched to the
   uploaded files automatically: received vs missing counts, progress bar, Upload per missing item. Missing items carry over to the
   matter as a request list and never block continuing.
The original source (screenshots, pasted text) is no longer shown on this step.
Layout: left column = Suggested summary + Similar past matters, right column = Suggested fields + Required documents.
From 1280 px the two columns are the same height (the last card of each column stretches, its footnote sits at the bottom).
The main button is **Assign team**.

**Step 3 · Assign team** (`#intake-team`), Dec 2026:
- Top: an **expandable matter summary** (`kit.expand_card`, native `<details>`): title, client, type, urgency; expands to summary, issues, laws, key facts and documents status.
- Two matter roles: **Lead** (the accountable owner, exactly one) and **Support** (optional, any number).
- *Suggested people* (AI suggested): ranked by expertise, similar past matters, client familiarity, urgency and workload;
  each row shows why, capacity, and a segmented control *Not on team / Lead / Support* (`role_pick` in `screens_e.py`).
  The name is a link (`person(..., href=, new_tab=True)`) that opens that lawyer's profile in a new tab
  (`#team-member`, `#team-member-mk|rh|ta`; data in `PEOPLE` in `screens_g.py`), so the intake stays open.
- *Add someone else* (`dlg-add-member`): any person in the firm, role Support or Lead (a new Lead moves the old one to Support);
  shown as “Added by you”.
- *Matter team* panel: chosen people with capacity before → after and Lead / Support counts. The assignment reason is recorded
  automatically (“Assigned at intake. AI suggested … / added by you”) with actor and time, which meets SRS FR-059. No reason field and no
  over-capacity warning (removed by decision, Dec 2026).
- AI never assigns on its own; capacity is operational, not a performance rating (rule 9).
Step 4 shows the team read-only (“Change team” returns to step 3); the owner is no longer chosen in step 4.

**Step 4 · Complete details and verify** is the final step (Dec 2026): its primary button is **Create matter** → `#intake-queue` with a success message (the Matter created page was removed, Dec 2026); **Reject intake** is also available.
The source snapshot card was removed from this step.
The separate “Readiness review and create” step was removed. The intake has four steps:
Source and documents → Automation suggestion → Assign team → Complete details and verify.

**Bottom action bar** (`intake_foot` in `screens_e.py`), identical on every step: a bordered surface bar; left = Back
(Cancel on step 1); right = Save draft, any step-specific action (Reject intake on steps 2 and 4), then the primary button
(Extract with AI and continue → Assign team → Continue to verify → Create matter).

Consequences elsewhere: no “Import from email or WhatsApp” action; source badges read “WhatsApp screenshot” and
“Pasted email”; client updates go by portal and email only (the platform does not send WhatsApp messages); the portal
has no WhatsApp notification switch. A WhatsApp provider remains OPEN in SRS FR-116; adding one later would be a new channel.

### 6.3 Miaki console (platform vendor)
Miaki provides the platform. The console is a separate app for Miaki staff (`#vendor-signin`, `#platform`, `#vendor-*`).
The documents only say multi-firm productization is Phase 3 (FAQ Q9, Q170); these rules are the vendor decisions of Dec 2026.

**Separation (the most important rule)**
- Each firm gets its own portal: own address (`<firm>.legalops.example`, optional custom domain), database schema, storage, encryption key and data region.
- Miaki staff never see firm content: no matters, clients, documents, messages or notes, and no counts or titles of them.
  The console shows only the firm account, plan, billing, usage totals (seats, storage, AI credits) and support conversations.
- There is no “sign in as firm” and no support-access option. Miaki has no user account inside any firm portal.
- Support uses what the firm chooses to share: error reference IDs and screenshots with client information removed.
- The firm’s clients never contact Miaki. The client portal stays fully white-label; Miaki appears in the firm workspace
  only under Help and support (`#help`, `#support`) and Settings → Subscription.

**Firm lifecycle:** Onboarding → Trial → Live → Past due → Suspended → Offboarding → Closed.
Past due: reminders on the due date, day 3 and day 7, suspension review on day 15 (Owner approval, never automatic).
Suspended: everyone can sign in and read, nothing new is created, data kept. Offboarding: the firm admin exports from inside
the portal for 30 days. Closed: data and backups deleted within 30 days, deletion certificate issued.

**Onboarding** (`#vendor-onboard`): firm details → portal address and region → plan and modules → first firm admin → starter pack (templates only).
The first firm admin, not Miaki, sets up branding, users and roles.

**Support** (`#vendor-support`, `#vendor-chat`, firm side `#support`): ticket, live chat (Sun–Thu 09:00–18:00 BST), phone (P1 24/7).
| Priority | Meaning | First response |
|---|---|---|
| P1 · Critical | Platform down or data at risk | 1 hour, 24/7 by phone |
| P2 · High | A module unusable for many users | 4 business hours |
| P3 · Normal | Something wrong for some users | 1 business day |
| P4 · Low | Question or request | 3 business days |
Ticket flow: New → Open → Waiting on firm / Escalated → Resolved → Closed (5 days after resolve). Chats can become tickets.
Firm admins see every firm ticket; other firm staff see their own.

**Console roles** (`#vendor-team`): Owner, Support lead, Support agent, Onboarding manager, Billing, Engineering. MFA required.
“Firm content” is not available to any role, with no override. Everything staff do is in the console audit log (`#vendor-audit`).

**Visual identity:** Miaki logo (`src/assets/miaki-logo.png`, white wordmark, dark surfaces only) and Miaki red accent via the
`.vendor` scope in `src/input.css` (`--vendor-accent`). The console never follows a firm’s white-label colour.
In the console, red is used for the accent and for problems only, so KPI cards use neutral tones, not the accent tone.

### 6.1 Deliberate differences from the concept walkthrough
- Matter type is chosen manually in intake step 1. SRS FR-006 / BRD “Intake Classification” say AI suggests it; this was
  changed by decision in Dec 2026 to keep step 1 simple. AI still suggests practice area, urgency and issues.
- The walkthrough's lawyer profile shows “Performance (last 6 months)” and client-satisfaction scores. We do not:
  SRS FR-057 forbids default legal-quality ranking and CLAUDE.md rule 9 says capacity is never a performance rating.
- Walkthrough “Matter created” marks the matter Active immediately; we follow the SRS status workflow (Intake → Assessment).
- The portal bottom bar uses Messages instead of Notifications (FR-067 secure messages); notifications live behind the bell.
- AI suggestions to assign lawyers never auto-assign (FR-058); management confirms with a recorded reason.

### 6.2 Still open
1. External specialist and auditor limited views (BRD R11, R12).
2. Per-screen loading/empty/error variants beyond the `#states` gallery (apply the helpers when converting to React).
3. Bangla language and RTL are out of scope for the MVP.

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
3. Register it in `build.py` → `SCREENS` (id, title, group, description, function), and add its entry
   (users, purpose, rules, reqs) to `generator/screen_docs.py`. The build stops if you forget.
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
→ 6. Intake → 7. Documents → 8. Calendar → 9. Assessment (case brief) → 10. Compliance → 11. Client 360° → 12. Team
→ 13. Archive → 14. Reports → 15. Settings → 16. Client portal → 17. Platform console (Phase 3).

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
