# Prompts for the Claude extension in VS Code

Open the project folder, open the Claude panel, and paste one prompt at a time.
Claude reads `CLAUDE.md` automatically; mention `@docs/DESIGN_GUIDE.md` when a prompt needs the full guide.

## Setup
1. **Project tooling**
   > Read @CLAUDE.md and @docs/DESIGN_GUIDE.md. Set up the project so `npm run build` runs the Python generator
   > (output to `dist/`) and then compiles Tailwind to `dist/styles.css`, and `npm run watch` rebuilds on changes
   > in `generator/` and `src/`. Don't change any design.

2. **Light-mode check**
   > Add `data-theme="light"` support to the prototype preview (a dev-only toggle in the "All screens" menu),
   > then review every screen in light mode and fix any contrast or border issues using tokens only.

## New screens (HTML generator)
3. **Sign-in**
   > Following CLAUDE.md, add screens `#signin` and `#mfa` for the firm workspace and `#portal-signin` for the
   > client portal: firm logo and name from branding, email + password, "Forgot password", MFA 6-digit code,
   > generic error messages, 44 px controls. Register them in build.py and rebuild.

4. **Intake flow**
   > Add the missing intake steps: `#intake-start` (choose channel: WhatsApp screenshot upload, pasted email,
   > document upload, voice note, portal, manual — no direct WhatsApp or mailbox connection), `#intake-supporting` (attachments with Received status, add notes), `#intake-review`
   > (summary of all fields, mandatory checklist, Convert to matter). Reuse `stepper()` with the right step active.
   > Also add `#intake-queue`: list of incoming intakes with source, client match, status and age.

5. **Matter tabs**
   > In the matter workspace, design the Tasks, Documents & evidence, Hearings, Internal notes, Client updates and
   > Activity tabs as separate screens `#matter-tasks`, `#matter-docs`, … that reuse the matter header, stepper and tabs.
   > Internal notes need visibility scopes (partner-only, matter team). Client updates need an approval state.

6. **Clients list**
   > Add `#clients`: CRM index with search, filters (relationship owner, industry, status), table with active matters,
   > open obligations, last interaction, relationship owner; plus an "Add client" drawer with duplicate warning.

7. **Notifications**
   > Add `#notifications`: grouped by Today / Earlier, filters (All, Needs acknowledgement, Assignments, Client
   > actions, Deadlines), critical alerts with an Acknowledge button, and a link to notification preferences.

8. **Settings pages**
   > Add settings screens: Practice areas & matter types, Matter statuses (editable list with allowed next states),
   > Checklists & templates, Alert rules (reminder offsets T-90…T-1 and escalation recipients), Audit log (filter by
   > actor, entity, action, date; read-only). Use the existing settings side nav from `branding()`.

9. **Client portal pages**
   > Add portal screens: Matters list, Documents (requested and shared, upload states), Messages (thread with the
   > firm), Profile & notification preferences, and Client admin → users (invite colleague, matter access).
   > Mobile-first, bottom tab bar, 48 px buttons, only client-visible content.

10. **States**
   > For Dashboard, Matters, Documents and AI assessment, add loading (skeleton), empty, error (with Retry and a
   > manual fallback) and no-permission variants as separate hash screens, e.g. `#matters-empty`.

## Convert to React
11. **Scaffold**
   > Create a Vite + React + TypeScript app in `app/` with Tailwind 3.4 using our `tailwind.config.js` and the
   > `:root` tokens from `src/input.css`. Install lucide-react and shadcn/ui, and map shadcn variables to our tokens.
   > Don't build screens yet.

12. **UI kit**
   > Convert `generator/kit.py` helpers into typed React components in `app/src/components/ui` and
   > `app/src/components/layout` (Button, IconButton, Badge, Avatar, PersonChip, Card, KpiCard, DataTable with
   > sorting and aria-sort, Field, Tabs, SegmentedControl, Stepper, Meter, PageHeader, AppShell, Sidebar, Topbar,
   > MobileNav). Keep the same Tailwind classes. Add a `/kit` route that shows every component and variant.

13. **Screens**
   > Convert `screens/dashboard.html` into `app/src/features/dashboard/DashboardPage.tsx` using our components.
   > Put sample data in `dashboard.mock.ts` with TypeScript types that match the SRS entities (Matter, Hearing,
   > Task, ComplianceObligation). Match the HTML pixel for pixel. Then do the same for Matters and Matter workspace.

14. **Branding**
   > Implement white-label branding in React: a `BrandingProvider` that loads `{ name, tagline, logoUrl, accent }`,
   > sets `--accent`, firm name and logo across the shell and portal, and a settings form with live preview like
   > `screens/branding.html`.

## Documentation
16. **Document a screen**
   > Add or update the entry for `#<id>` in `generator/screen_docs.py` (users, purpose, rules, reqs), rebuild, and check
   > its section in `docs/SCREENS.md`.

## Review
15. **Audit**
   > Review all screens against the checklist in DESIGN_GUIDE §9 and the UX rules in CLAUDE.md. List problems by
   > screen with the fix, then apply the fixes.
