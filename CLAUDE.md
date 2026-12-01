# CLAUDE.md — Legal Ops Platform UI

You are helping build the UI of a white-label legal operations platform for law firms
(first customer: SN&A). Read `docs/DESIGN_GUIDE.md` before changing anything.

## Project facts
- Product: one platform, 8 modules (CRM & intake, matters, AI intelligence, knowledge, capacity,
  client portal, compliance, reporting) + shared RBAC, documents, notifications, audit.
- Apps: firm workspace (desktop-first web), client portal (responsive, mobile-first web), Miaki console (platform vendor, multi-firm).
- Target stack: React + TypeScript + Tailwind CSS 3.4 + shadcn/ui + lucide-react.
- Current design source: Python generator in `generator/` writes static Tailwind HTML.

## Commands
- Rebuild everything: `python3 generator/build.py` (writes `dist/`, rebuilds `dist/styles.css` with Tailwind 3.4.17, then writes the
  self-contained `Legal_Ops_UI_Prototype.html` with the CSS inlined). Never edit `Legal_Ops_UI_Prototype.html` by hand.
- Preview: open `dist/index.html` with VS Code Live Preview. Screens are hash routes (`#dashboard`, `#matter`, …).

## Design rules (must follow)
1. Use token classes only: `bg-canvas|surface|raised|hover`, `border-line|line-strong`, `text-ink|muted`,
   `bg-accent`, `text-accent-on|accent-text`, `bg-accent-subtle`, status `ok|warn|bad|info|ai` (+ `-bg`).
   Never add raw hex colours to markup. New colour → add a CSS variable in `src/input.css` and a Tailwind key.
2. Reuse helpers in `generator/kit.py` (btn, badge, card, kpi, table, field, tabs, tabpanels, pills, filt, stepper, page_head, shell,
   state_* helpers, settings_page, dropzone, richtext) and `modal()` dialogs in `generator/dialogs.py`. No `href="#"` and no button without an outcome.
   Repeated pattern → new helper, not copy-paste.
3. Font: Inter everywhere. Page/section titles and big numbers use `font-display` (Inter semibold, tighter tracking); everything else `font-sans`. Min 12 px.
4. Status is always a `badge()` with words. Follow the status → tone table in DESIGN_GUIDE §5.1.
5. AI content is always labelled as AI-suggested/draft and needs lawyer approval before reaching a client.
6. Client-facing items show visibility: Internal / Client visible / Restricted.
7. White-label: never hard-code a firm name, logo or colour. Use `data-firm-name`, `data-firm-tagline`, `--accent`.
8. Accessibility: visible labels, `aria-label` on icon-only buttons, 44 px touch targets on mobile, focus visible,
   contrast ≥ 4.5:1 in dark and light, tables in `.scroll` wrappers, no sideways page scroll at 360 px.
9. Capacity/workload screens are operational, never performance ratings — keep that note on them.
10. The prototype-only helpers (round “All screens” button, “Prototype views” bar) are not product UI.
    The client portal is responsive (bottom tabs below 768 px, top navigation from 768 px); never wrap it in a phone frame.
11. Intake has no direct WhatsApp or email connection: requests come in as uploaded WhatsApp screenshots or pasted email text
    (originals kept unchanged, AI-read text editable). Do not design import/sync from WhatsApp or a mailbox.
12. Miaki (the vendor) must never see firm or client data: no matters, clients, documents, messages or their counts/titles,
    no “sign in as firm”. Vendor screens use `vshell()` in `screens_h.py` (Miaki logo + `.vendor` accent). Miaki is never named
    in the client portal. See DESIGN_GUIDE §6.3.

## When adding a screen
Write a function in a `screens_*.py` file → register it in `build.py` `SCREENS` → document it in `generator/screen_docs.py`
(the build fails otherwise; `docs/SCREENS.md` is regenerated) → add nav in `kit.NAV` if needed →
rebuild → check at 1440, 1024 and 390 px → design loading, empty, error and no-permission states.

## When converting to React
Follow DESIGN_GUIDE §8: components in `src/components/ui`, layout in `src/components/layout`, features per module,
status maps in `src/lib/status.ts`, branding in `src/lib/branding.ts`. Keep class names identical to the HTML.

## Requirement references
BRD v1.0, SRS v1.0 (FR-xxx, SEC-xxx, AI-xxx, NFR-xxx), FAQ v1.0. When unsure about behaviour, ask; do not invent rules.
All data in the prototype is sample data.
