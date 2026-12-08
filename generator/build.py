import os, re, json, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
OUT = HERE.parent / 'dist'
from kit import *
from screens_a import dashboard, matters, matter, ai
from screens_b import compliance, client, team, branding, users
from screens_d import report_capacity, report_crm, report_compliance, report_risk, report_knowledge, report_portal, report_sla, calendar, documents, knowledge, reports
from screens_e import (intake, intake_email, intake_queue, intake_start, intake_team, intake_verify, matters_board, matter_tasks, matter_docs,
                       matter_hearings, matter_team, matter_notes, matter_updates, matter_activity, matter_close, ai_start, tasks, knowledge_record)
from screens_f import (portal_invite, portal_mfa, portal_actions, portal_ack, portal_approve, portal_answer, portal, portal_signin, portal_forgot, portal_home, portal_matters, portal_matter, portal_action, portal_upload, portal_sent,
                       portal_docs, portal_messages, portal_updates, portal_profile, portal_users, portal_help)
from screens_g import (signin, mfa, forgot, invite_accept, clients, notifications, search, help_, team_assign, team_member, team_member_for, team_calendar, settings_capacity, settings_security, settings_notifications, settings_integrations, settings_retention,
                       settings_matters, settings_templates, settings_alerts, settings_audit, states, denied)
from dialogs import all_dialogs
from screens_h import (platform, vendor_signin, vendor_firms, vendor_firm, vendor_onboard, vendor_plans, vendor_billing, vendor_support, vendor_chat,
                       vendor_status, vendor_team, vendor_audit, vendor_approvals, support, settings_subscription)

SCREENS = [  # id, title, group, description, builder
 ('signin','Sign in','Sign in','Firm workspace sign-in, SSO',signin),
 ('mfa','Multi-factor check','Sign in','6-digit authenticator code',mfa),
 ('forgot','Reset password','Sign in','Generic, non-revealing reset',forgot),
 ('invite-accept','Accept invite','Sign in','New staff: password, MFA, profile',invite_accept),
 ('dashboard','Management dashboard','Firm workspace','KPIs, hearings, AI shortcuts, high-attention matters, capacity, compliance',dashboard),
 ('notifications','Notifications','Firm workspace','Acknowledge critical alerts',notifications),
 ('search','Search results','Firm workspace','Permission-aware search across records',search),
 ('tasks','Tasks','Firm workspace','My and team tasks across matters',tasks),
 ('help','Help and support','Firm workspace','Guides and shortcuts',help_),
 ('support','Miaki support','Firm workspace','Tickets, live chat and phone with the platform vendor',support),
 ('intake-queue','Intake queue','Intake journey','All incoming requests by channel',intake_queue),
 ('intake-start','1 · Source and documents','Intake journey','Channel, client, files',intake_start),
 ('intake','2 · Automation suggestion (WhatsApp screenshot)','Intake journey','Suggested summary and fields with confidence, similar matters by source, duplicate warning',intake),
 ('intake-email','2 · Automation suggestion (pasted email)','Intake journey','Pasted email kept as-is, suggested fields',intake_email),
 ('intake-team','3 · Assign team','Intake journey','AI-suggested people, Lead and Support roles',intake_team),
 ('intake-verify','4 · Complete, verify and create','Intake journey','Mandatory fields, team, checklist, Create matter',intake_verify),
 ('matters','Matters portfolio','Matters','Search, filters, saved views, readiness',matters),
 ('matters-board','Matters board','Matters','Board by stage',matters_board),
 ('matter','Matter · Overview','Matter workspace','Stage, readiness, tasks, documents, hearing, team, activity',matter),
 ('matter-tasks','Matter · Tasks','Matter workspace','Tasks, dependencies, hearing prep',matter_tasks),
 ('matter-docs','Matter · Documents','Matter workspace','Versions, visibility, requests, missing',matter_docs),
 ('matter-hearings','Matter · Hearings','Matter workspace','Upcoming, past, reschedule, outcome',matter_hearings),
 ('ai','Matter · Assessment','Matter workspace','Case brief in internal, court and client formats: AI drafts, lawyer edits, approves and exports',ai),
 ('matter-team','Matter · Team','Matter workspace','Roles, history, access list',matter_team),
 ('matter-notes','Matter · Internal notes','Matter workspace','Scoped notes, never client-visible',matter_notes),
 ('matter-updates','Matter · Client updates','Matter workspace','Approval before sending',matter_updates),
 ('matter-activity','Matter · Activity','Matter workspace','Append-only audit trail',matter_activity),
 ('matter-close','Complete and close matter','Matter workspace','Mark completed, outcome, closing checklist, knowledge',matter_close),
 ('ai-start','AI assistant','Intelligence','Choose matter, sources, generate',ai_start),
 ('knowledge','Archive','Intelligence','Permission-aware search of past work',knowledge),
 ('knowledge-record','Archive record','Intelligence','Archived matter, approved documents',knowledge_record),
 ('clients','Clients','Clients and CRM','CRM index, add client with duplicate check',clients),
 ('client','Client 360°','Clients and CRM','Matters, documents, interactions, obligations, notes',client),
 ('calendar','Calendar','Operations','Hearings, deadlines, meetings, compliance, leave',calendar),
 ('documents','Documents','Operations','Verification queue, versions, visibility',documents),
 ('compliance','Compliance and renewals','Operations','Register, reminders, escalation, evidence',compliance),
 ('reports','Reports','Operations','Catalogue, portfolio report, exports',reports),
 ('report-capacity','Report · Resource capacity','Operations','Workload, unassigned work, reassignments, timeliness',report_capacity),
 ('report-crm','Report · Client and CRM','Operations','Activity, service mix, follow-ups',report_crm),
 ('report-compliance','Report · Compliance','Operations','Due, overdue, completed, by owner',report_compliance),
 ('report-risk','Report · Risk and deadlines','Operations','Hearings, overdue tasks, missing documents',report_risk),
 ('report-knowledge','Report · Knowledge usage','Operations','Searches, reuse, feedback',report_knowledge),
 ('report-portal','Report · Client portal adoption','Operations','Users, logins, client actions',report_portal),
 ('report-sla','Report · Operational SLA','Operations','Intake to matter, turnaround, ageing',report_sla),
 ('team','Team and capacity','Team allocation','Workload, recommendation, rebalancing',team),
 ('team-assign','Assign team to matter','Team allocation','Recommendations, reason, confirm',team_assign),
 ('team-member','Lawyer capacity detail','Team allocation','Workload, matters, skills',team_member),
 ('team-member-mk','Lawyer profile · Mehnaz Karim','Team allocation','Workload, matters, experience, skills',lambda k='mk': team_member_for(k)),
 ('team-member-rh','Lawyer profile · Rafiq Hasan','Team allocation','Workload, matters, experience, skills',lambda k='rh': team_member_for(k)),
 ('team-member-ta','Lawyer profile · Tanvir Ahmed','Team allocation','Workload, matters, experience, skills',lambda k='ta': team_member_for(k)),
 ('team-member-ac','Lawyer profile · Arif Chowdhury','Team allocation','Workload, matters, experience, skills',lambda k='ac': team_member_for(k)),
 ('team-member-ls','Lawyer profile · Labiba Sultana','Team allocation','Workload, matters, experience, skills',lambda k='ls': team_member_for(k)),
 ('team-calendar','Team calendar','Team allocation','Availability before allocating',team_calendar),
 ('branding','Firm branding','Firm settings','White-label: name, logo, accent colour (live)',branding),
 ('users','Users and roles','Firm settings','Staff, scopes, MFA, permission matrix',users),
 ('settings-matters','Matter setup','Firm settings','Practice areas, types, status workflow',settings_matters),
 ('settings-templates','Checklists and templates','Firm settings','Versioned, approved templates',settings_templates),
 ('settings-alerts','Alert rules','Firm settings','Reminder offsets and escalation',settings_alerts),
 ('settings-capacity','Settings · Capacity','Firm settings','Workload weights and thresholds',settings_capacity),
 ('settings-security','Settings · Security and sign-in','Firm settings','MFA, SSO, sessions, passwords',settings_security),
 ('settings-notifications','Settings · Notifications and portal','Firm settings','Email templates, client preferences, client admins',settings_notifications),
 ('settings-integrations','Settings · Integrations','Firm settings','Connections and health',settings_integrations),
 ('settings-retention','Settings · Data retention','Firm settings','Retention periods, legal holds, deletion runs',settings_retention),
 ('settings-audit','Audit log','Firm settings','Filterable, append-only',settings_audit),
 ('settings-subscription','Subscription','Firm settings','Plan, usage, invoices, data export',settings_subscription),
 ('states','Screen states','Design system','Loading, empty, error, AI working, no access',states),
 ('denied','No access','Design system','Restricted record',denied),
 ('portal','Client journey overview','Client portal','Index of every portal step',portal),
 ('portal-invite','Portal · Accept invite','Client portal','',portal_invite),
 ('portal-signin','Portal · Sign in','Client portal','',portal_signin),
 ('portal-mfa','Portal · Two-step check','Client portal','',portal_mfa),
 ('portal-forgot','Portal · Reset password','Client portal','',portal_forgot),
 ('portal-home','Portal · Home','Client portal','',portal_home),
 ('portal-matters','Portal · My matters','Client portal','',portal_matters),
 ('portal-matter','Portal · Matter view','Client portal','',portal_matter),
 ('portal-actions','Portal · Your actions','Client portal','',portal_actions),
 ('portal-action','Portal · Next action','Client portal','',portal_action),
 ('portal-ack','Portal · Confirm you have read','Client portal','',portal_ack),
 ('portal-approve','Portal · Approve or ask for changes','Client portal','',portal_approve),
 ('portal-answer','Portal · Answer questions','Client portal','',portal_answer),
 ('portal-upload','Portal · Upload','Client portal','',portal_upload),
 ('portal-sent','Portal · Upload sent','Client portal','',portal_sent),
 ('portal-docs','Portal · Documents','Client portal','',portal_docs),
 ('portal-messages','Portal · Messages','Client portal','',portal_messages),
 ('portal-updates','Portal · Updates','Client portal','',portal_updates),
 ('portal-profile','Portal · Profile and support','Client portal','',portal_profile),
 ('portal-users','Portal · Colleagues','Client portal','',portal_users),
 ('portal-help','Portal · Help','Client portal','',portal_help),
 ('vendor-signin','Console sign-in','Miaki console','Miaki staff sign-in, SSO, MFA required',vendor_signin),
 ('platform','Overview','Miaki console','Firm health, support queue, revenue, platform status',platform),
 ('vendor-firms','Law firms','Miaki console','All firm accounts and lifecycle status',vendor_firms),
 ('vendor-firm','Firm account','Miaki console','Account, subscription, modules, support, lifecycle',vendor_firm),
 ('vendor-onboard','Onboard a firm','Miaki console','Create a separate portal for a new firm',vendor_onboard),
 ('vendor-plans','Plans and modules','Miaki console','Plan catalogue and add-ons',vendor_plans),
 ('vendor-billing','Billing','Miaki console','Invoices, payments, collection rules',vendor_billing),
 ('vendor-support','Support desk','Miaki console','Tickets, phone calls and chats in one queue',vendor_support),
 ('vendor-chat','Live chat','Miaki console','Real-time chat with firm staff',vendor_chat),
 ('vendor-status','Platform status','Miaki console','Components, incidents, maintenance, announcements',vendor_status),
 ('vendor-team','Miaki team','Miaki console','Console staff, roles, permissions',vendor_team),
 ('vendor-approvals','Approvals','Miaki console','Owner decisions: suspension, offboarding, roles, firm requests',vendor_approvals),
 ('vendor-audit','Audit log','Miaki console','Everything Miaki staff do in the console',vendor_audit),
]

import base64
_logo = base64.b64encode((HERE.parent / 'src' / 'assets' / 'miaki-logo.png').read_bytes()).decode()
LOGO_STYLE = '<style>.miaki-logo{background-image:url(data:image/png;base64,' + _logo + ')}</style>\n'  # vendor logo, inlined once per page
_hero = base64.b64encode((HERE.parent / 'src' / 'assets' / 'dashboard-hero.jpg').read_bytes()).decode()
HERO_STYLE = '<style>.hero-photo{background-image:url(data:image/jpeg;base64,' + _hero + ')}</style>\n'  # dashboard hero photo (default; a firm can upload its own in Branding). Only in pages that show the dashboard.
HEAD = '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Inter:opsz,wght@14..32,400..700&display=swap">
<link rel="stylesheet" href="{css}">
{logo}</head>
<body class="font-sans text-ink bg-canvas antialiased">
'''

groups = []
for i, t, g, d, _ in SCREENS:
    if not groups or groups[-1][0] != g: groups.append((g, []))
    groups[-1][1].append((i, t, d))
menu_items = ''.join(f'<li><p class="px-3 pt-3 pb-1 text-xs font-bold uppercase tracking-wider text-muted">{E(g)}</p><ul>' +
                     ''.join(f'<li><a href="#{i}" class="flex flex-col px-3 py-1.5 rounded-md hover:bg-raised"><span class="text-sm font-bold text-ink">{E(t)}</span>{f"<span class=\"text-xs text-muted\">{E(d)}</span>" if d else ""}</a></li>' for i, t, d in its) + '</ul></li>' for g, its in groups)
MENU = ('<button type="button" id="menu-btn" aria-expanded="false" aria-controls="menu" aria-label="All screens" title="All screens" class="fixed bottom-24 sm:bottom-5 right-4 sm:right-5 z-50 w-12 h-12 rounded-full bg-accent text-accent-on shadow-xl inline-flex items-center justify-center">'
        + ic('grid','w-5 h-5') + '</button>'
        '<div id="menu" hidden class="fixed bottom-40 sm:bottom-20 right-4 sm:right-5 z-50 w-[min(380px,calc(100vw-40px))] max-h-[75vh] overflow-y-auto rounded-lg bg-surface border border-line-strong shadow-2xl p-2">'
        '<div class="flex items-center gap-2 px-3 pt-2"><p class="flex-1 text-xs font-bold uppercase tracking-wider text-muted">Prototype screens</p>'
        '<button type="button" data-theme-toggle class="h-8 px-3 rounded-md bg-raised border border-line-strong text-xs font-bold text-ink">Theme: <span data-theme-label>Dark</span></button></div>'
        f'<ul>{menu_items}</ul>'
        '<p class="px-3 py-2 text-xs text-muted">Sample data throughout. The round button, this menu, the theme toggle and the “Prototype views” bar are not product UI.</p></div>'
        '<div id="toast" role="status" aria-live="polite" class="fixed left-1/2 -translate-x-1/2 bottom-6 z-[60] max-w-[calc(100vw-32px)] px-4 py-3 rounded-md bg-ink text-canvas text-sm font-bold shadow-2xl hidden"></div>')

SCRIPT = '''<script>
{
const ids = %s;
const btn = document.getElementById('menu-btn'), menu = document.getElementById('menu'), toastEl = document.getElementById('toast');
const show = () => {
  const id = ids.includes(location.hash.slice(1)) ? location.hash.slice(1) : 'dashboard';
  document.querySelectorAll('[data-screen]').forEach(s => { s.hidden = s.dataset.screen !== id; });
  document.querySelectorAll('dialog[open]').forEach(d => d.close());
  window.scrollTo(0, 0);
  menu.hidden = true; btn.setAttribute('aria-expanded', 'false');
  const h = document.querySelector(`[data-screen="${id}"] h1`); if (h) { h.setAttribute('tabindex', '-1'); h.focus({ preventScroll: true }); }
  document.title = (h ? h.textContent + ' · ' : '') + 'Legal Ops Platform UI';
};
btn.addEventListener('click', () => { menu.hidden = !menu.hidden; btn.setAttribute('aria-expanded', String(!menu.hidden)); });
document.addEventListener('keydown', e => {
  if (e.key === 'Escape' && !menu.hidden) { menu.hidden = true; btn.setAttribute('aria-expanded','false'); btn.focus(); }
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { const q = document.querySelector('[data-screen]:not([hidden]) form[data-search] input'); if (q) { e.preventDefault(); q.focus(); } }
});
addEventListener('hashchange', show);
// Toast
let tt; const toast = m => { toastEl.textContent = m; toastEl.classList.remove('hidden'); clearTimeout(tt); tt = setTimeout(() => toastEl.classList.add('hidden'), 3600); };
// Dialogs: native <dialog>; Escape closes; focus returns to the opener
let opener = null;
document.addEventListener('close', e => { if (e.target.tagName === 'DIALOG' && opener) { opener.focus(); opener = null; } }, true);
// Theme (prototype only)
const setTheme = t => { document.documentElement.dataset.theme = t; document.querySelectorAll('[data-theme-label]').forEach(n => n.textContent = t === 'light' ? 'Light' : 'Dark'); try { localStorage.setItem('lop-theme', t); } catch (e) {} };
try { setTheme(localStorage.getItem('lop-theme') || 'dark'); } catch (e) { setTheme('dark'); }
// Search
document.addEventListener('submit', e => { if (e.target.matches('[data-search]')) { e.preventDefault(); location.hash = 'search'; } });
// White-label branding: updates every screen live
const DEF = { name: 'Your Firm', tag: 'Legal Operations Platform', accent: '#E9B35E', motto: 'Legal excellence for a brighter Bangladesh.', values: 'People · Perspective · Progress' };
let brand = { ...DEF };
try { brand = { ...DEF, ...JSON.parse(localStorage.getItem('lop-brand') || '{}') }; } catch (e) {}
const apply = () => {
  document.documentElement.style.setProperty('--accent', brand.accent);
  document.querySelectorAll('[data-firm-name]').forEach(n => { n.textContent = brand.name || DEF.name; });
  document.querySelectorAll('[data-firm-tagline]').forEach(n => { n.textContent = brand.tag || ''; });
  document.querySelectorAll('[data-firm-motto]').forEach(n => { n.textContent = brand.motto || ''; });
  document.querySelectorAll('[data-firm-values]').forEach(n => { n.replaceChildren(...(brand.values || '').split('·').map(v => v.trim()).filter(Boolean).map(v => { const s = document.createElement('span'); s.className = 'block'; s.textContent = v; return s; })); });
  document.querySelectorAll('[data-accent]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.accent.toLowerCase() === brand.accent.toLowerCase())));
  const ni = document.getElementById('b-name'), ti = document.getElementById('b-tag');
  if (ni && document.activeElement !== ni) ni.value = brand.name;
  if (ti && document.activeElement !== ti) ti.value = brand.tag;
  [['b-motto','motto'],['b-values','values']].forEach(([id, k]) => { const el = document.getElementById(id); if (el && document.activeElement !== el) el.value = brand[k]; });
  try { localStorage.setItem('lop-brand', JSON.stringify(brand)); } catch (e) {}
};
document.addEventListener('input', e => {
  if (e.target.id === 'b-name') { brand.name = e.target.value; apply(); }
  if (e.target.id === 'b-tag') { brand.tag = e.target.value; apply(); }
  if (e.target.id === 'b-motto') { brand.motto = e.target.value; apply(); }
  if (e.target.id === 'b-values') { brand.values = e.target.value; apply(); }
});
document.addEventListener('change', e => {
  if (e.target.matches('input[type=checkbox][data-toast]')) toast(e.target.dataset.toast);
  // Capture panels: a radio or select with data-panel shows the matching [data-panel-of=name][data-panel-key=value] block
  if (e.target.matches('input[type=radio][data-panel], select[data-panel]')) document.querySelectorAll(`[data-panel-of="${e.target.name}"]`).forEach(p => { p.hidden = p.dataset.panelKey !== e.target.value; });
});
// Tabs (in-page): click + arrow keys
const selectTab = t => {
  const list = t.closest('[role=tablist]');
  list.querySelectorAll('[role=tab]').forEach(x => { const on = x === t; x.setAttribute('aria-selected', String(on)); x.tabIndex = on ? 0 : -1; document.getElementById(x.getAttribute('aria-controls')).hidden = !on; });
  t.focus();
};
document.addEventListener('keydown', e => {
  const t = e.target.closest && e.target.closest('[role=tab]'); if (!t || !['ArrowRight','ArrowLeft','Home','End'].includes(e.key)) return;
  const tabs = [...t.closest('[role=tablist]').querySelectorAll('[role=tab]')]; let i = tabs.indexOf(t);
  i = e.key === 'Home' ? 0 : e.key === 'End' ? tabs.length - 1 : (i + (e.key === 'ArrowRight' ? 1 : -1) + tabs.length) %% tabs.length;
  e.preventDefault(); selectTab(tabs[i]);
});
document.addEventListener('mousedown', e => { if (e.target.closest('[data-rt]')) e.preventDefault(); });
document.addEventListener('click', e => {
  if (e.target.closest('[data-theme-toggle]')) { setTheme(document.documentElement.dataset.theme === 'light' ? 'dark' : 'light'); return; }
  if (e.target.matches('dialog[data-drawer]')) { e.target.close(); return; }  // backdrop click closes the nav drawer
  const tab = e.target.closest('[role=tab]'); if (tab) { selectTab(tab); return; }
  const el = e.target.closest('[data-close],[data-dialog],[data-toast],[data-go]');
  if (el && !el.matches('input')) {
    if (el.hasAttribute('data-close')) { const d = el.closest('dialog'); if (d) { const o = opener; d.close(); opener = o; } }
    if (el.dataset.dialog) { const d = document.getElementById(el.dataset.dialog); if (d) { opener = opener || el; if (!d.open) d.showModal(); } }
    if (el.dataset.toast) toast(el.dataset.toast);
    if (el.dataset.go) location.hash = el.dataset.go;
    if (el.hasAttribute('data-close') && !el.dataset.dialog && opener && !el.dataset.go && !el.getAttribute('href')) { opener.focus(); opener = null; }
  }
  const rt = e.target.closest('[data-rt]'); if (rt) { document.execCommand(rt.dataset.rt, false, rt.dataset.rtArg || null); return; }
  const sw = e.target.closest('[data-accent]'); if (sw) { brand.accent = sw.dataset.accent; apply(); }
  if (e.target.closest('#b-reset')) { brand = { ...DEF }; apply(); }
  const sw2 = e.target.closest('[role=switch]'); if (sw2) { const on = sw2.getAttribute('aria-checked') !== 'true'; sw2.setAttribute('aria-checked', String(on)); const tr = sw2.querySelector('[data-track]') || sw2; tr.classList.toggle('bg-accent', on); tr.classList.toggle('bg-line-strong', !on); tr.firstElementChild.classList.toggle('translate-x-5', on); }
  const pill = e.target.closest('[aria-pressed]:not([data-accent])');
  if (pill && pill.parentElement) {
    if (pill.hasAttribute('data-play')) { const on = pill.getAttribute('aria-pressed') !== 'true'; pill.setAttribute('aria-pressed', String(on)); pill.setAttribute('aria-label', on ? 'Pause voice note' : 'Play voice note'); return; }
    pill.parentElement.querySelectorAll(':scope > [aria-pressed]').forEach(p => { const a = p === pill; p.setAttribute('aria-pressed', String(a)); if (p.className.includes('aria-pressed:')) return;
      p.classList.toggle('bg-accent-subtle', a); p.classList.toggle('text-accent-text', a); p.classList.toggle('font-bold', a); p.classList.toggle('text-muted', !a); });
  }
});
apply(); show();
// Required documents (intake review): remove with inline Undo, add from a dialog; Received / Missing / progress update live
const reqCount = box => { const items = [...box.querySelectorAll('[data-req-item]')], n = items.length, got = items.filter(i => i.dataset.received === '1').length;
  box.querySelector('[data-req-got]').textContent = got; box.querySelector('[data-req-miss]').textContent = n - got; box.querySelector('[data-req-of]').textContent = got + ' of ' + n;
  const bar = box.querySelector('[data-req-bar]'); bar.style.width = (n ? Math.round(got * 100 / n) : 0) + '%%'; bar.parentElement.setAttribute('aria-valuemax', n); bar.parentElement.setAttribute('aria-valuenow', got); };
document.addEventListener('click', e => {
  const rm = e.target.closest('[data-req-remove]');
  if (rm) { const li = rm.closest('[data-req-item]'), box = li.closest('[data-reqdocs]'), u = document.createElement('li');
    u.setAttribute('data-req-undo', ''); u.className = 'flex items-center gap-3 p-3 rounded-md border border-dashed border-line-strong';
    u.innerHTML = '<span class="flex-1 min-w-0 text-sm text-muted" role="status"></span><button type="button" class="inline-flex items-center min-h-[44px] md:min-h-[36px] px-3 rounded-md text-sm font-bold text-accent-text hover:bg-raised">Undo</button>';
    u.firstElementChild.textContent = 'Removed: ' + li.dataset.name; u._item = li; li.replaceWith(u); reqCount(box); u.querySelector('button').focus(); return; }
  const un = e.target.closest('[data-req-undo] button');
  if (un) { const u = un.closest('[data-req-undo]'), box = u.closest('[data-reqdocs]'); u.replaceWith(u._item); reqCount(box); u._item.querySelector('[data-req-remove]').focus(); return; }
  if (e.target.closest('[data-req-add]')) { const inp = document.getElementById('rq-doc-name'), err = document.getElementById('rq-doc-err'), v = inp.value.trim();
    if (!v) { inp.setAttribute('aria-invalid', 'true'); err.hidden = false; inp.focus(); return; }
    const box = document.querySelector('.screen:not([hidden]) [data-reqdocs]'); if (!box) return;
    const li = box.querySelector('template[data-req-tpl]').content.firstElementChild.cloneNode(true);
    li.dataset.name = v; li.querySelector('[data-req-name]').textContent = v; li.querySelector('[data-req-remove]').setAttribute('aria-label', 'Remove ' + v + ' from required documents');
    box.querySelector('[data-req-list]').appendChild(li); reqCount(box);
    inp.value = ''; inp.removeAttribute('aria-invalid'); err.hidden = true; opener = null; inp.closest('dialog').close();
    toast(v + ' added to required documents · marked Missing'); li.querySelector('[data-req-remove]').focus(); }
});
document.addEventListener('input', e => { if (e.target.id === 'rq-doc-name' && e.target.value.trim()) { e.target.removeAttribute('aria-invalid'); document.getElementById('rq-doc-err').hidden = true; } });
// Client form: repeatable contact persons (name + phone). The last row cannot be removed; labels name each row for screen readers.
const cpSync = box => { const rows = [...box.querySelectorAll('[data-cp-row]')];
  rows.forEach((r, i) => { const b = r.querySelector('[data-cp-remove]'); b.hidden = rows.length === 1; b.setAttribute('aria-label', 'Remove contact person ' + (i + 1)); }); };
document.querySelectorAll('[data-cp]').forEach(cpSync);
let cpSeq = 100;
document.addEventListener('click', e => {
  const add = e.target.closest('[data-cp-add]');
  if (add) { const box = add.closest('[data-cp]'), list = box.querySelector('[data-cp-list]'), w = document.createElement('div');
    w.innerHTML = box.querySelector('template[data-cp-tpl]').innerHTML.split('__N__').join(String(++cpSeq));
    const row = w.firstElementChild; list.appendChild(row); cpSync(box); row.querySelector('input').focus(); return; }
  const rm = e.target.closest('[data-cp-remove]');
  if (rm) { const row = rm.closest('[data-cp-row]'), box = row.closest('[data-cp]'), next = row.nextElementSibling || row.previousElementSibling;
    row.remove(); cpSync(box); (next ? next.querySelector('input') : box.querySelector('[data-cp-add]')).focus(); }
});
}
</script>
''' % json.dumps([s[0] for s in SCREENS])

os.makedirs(OUT / 'screens', exist_ok=True)
bodies = {i: b() for i, _, _, _, b in SCREENS}
DLG = all_dialogs()
with open(OUT / 'index.html', 'w') as f:
    f.write(HEAD.format(title='Legal Ops Platform UI', css='styles.css', logo=LOGO_STYLE + HERO_STYLE) + '\n'.join(bodies.values()) + DLG + MENU + SCRIPT + '</body>\n</html>\n')
for old in (OUT / 'screens').glob('*.html'):
    old.unlink()
for i, t, g, d, _ in SCREENS:
    html = bodies[i].replace(' hidden>', '>', 1)
    html = re.sub(r'<div data-proto .*?</a></div>', '', html, count=1, flags=re.S)
    with open(OUT / 'screens' / f'{i}.html', 'w') as f:
        f.write(HEAD.format(title=t, css='../styles.css', logo=LOGO_STYLE + (HERO_STYLE if i == 'dashboard' else '')) + f'<!-- {t} — {g}. {d}. Static Tailwind markup for React handoff. Dialogs are appended for reference. -->\n' + html + DLG + '\n</body>\n</html>\n')
print('Built', len(SCREENS), 'screens into', OUT)

# ---------------- docs/SCREENS.md: every screen and dialog documented ----------------
from html import unescape
from screen_docs import DOCS, ROLES
missing = [i for i, *_ in SCREENS if i not in DOCS]
extra = [k for k in DOCS if k not in {s[0] for s in SCREENS}]
if missing or extra:
    sys.exit(f'Documentation check failed. Add these screens to generator/screen_docs.py: {missing}. Unknown entries: {extra}')

txt = lambda h: re.sub(r'\s+', ' ', unescape(re.sub(r'<[^>]+>', ' ', h))).strip()
def uniq(xs):
    out = []
    for x in xs:
        if x and x not in out: out.append(x)
    return out
TITLE = {i: t for i, t, *_ in SCREENS}
dlg_html = dict(re.findall(r'<dialog id="([\w-]+)".*?</dialog>', DLG, re.S) and [(m.group(1), m.group(0)) for m in re.finditer(r'<dialog id="([\w-]+)".*?</dialog>', DLG, re.S)])
def outlinks(h): return uniq([x for x in re.findall(r'href="#([\w-]+)"', h) + re.findall(r'data-go="#([\w-]+)"', h)])
def dialogs_in(h): return uniq(re.findall(r'data-dialog="([\w-]+)"', h))
def toasts(h): return uniq([unescape(x) for x in re.findall(r'data-toast="([^"]+)"', h)])
def content(h):
    """Screen-specific markup only: drop the shared sidebar/top bar, the portal tab bar and the prototype bar."""
    m = re.search(r'<main[^>]*>(.*)</main>', h, re.S)
    h = m.group(1) if m else h
    h = re.sub(r'<nav aria-label="Portal".*?</nav>', '', h, flags=re.S)
    return re.sub(r'<div data-proto .*?</a></div>', '', h, flags=re.S)
bodies_all, bodies = bodies, {i: content(h) for i, h in bodies.items()}
inbound = {i: [] for i in TITLE}
for i, h in bodies.items():
    for t in outlinks(h):
        if t in inbound and t != i and i not in inbound[t]: inbound[t].append(i)
dlg_from = {d: [] for d in dlg_html}
for i, h in bodies.items():
    for d in dialogs_in(h):
        if d in dlg_from and i not in dlg_from[d]: dlg_from[d].append(i)
for d, h in dlg_html.items():  # dialogs opened from other dialogs
    for d2 in dialogs_in(h):
        if d2 in dlg_from and d2 != d and f'dialog:{d}' not in dlg_from[d2]: dlg_from[d2].append(f'dialog:{d}')
ref = lambda i: f'`{i}`' if i.startswith('dialog:') else f'[{TITLE[i]}](#{i})'

md = ['# Screen and dialog catalogue', '',
      '> Generated by `python3 generator/build.py` from the screen markup plus the notes in `generator/screen_docs.py`.',
      '> Do not edit by hand. The build fails if a screen has no entry in `screen_docs.py`.', '',
      f'{len(SCREENS)} screens and {len(dlg_html)} dialogs. Open any screen in the prototype at `dist/index.html#<id>`. '
      'Static markup for each screen is in `dist/screens/<id>.html`.', '',
      '**Intake rule (all screens):** there is no live connection to WhatsApp or any mailbox. Requests are captured by uploading '
      'WhatsApp screenshots or pasting the email text; the original is kept unchanged and AI-read text is editable (SRS FR-116 is still OPEN).', '',
      '## Shared navigation', '',
      '- **Firm workspace sidebar** (≥1024 px; a scrolling dark menu below): ' + ' · '.join(f'{l} → `#{t}`' for g, items in NAV for _, l, t in items) + ' · ' + ' · '.join(f'{l} → `#{t}`' for _, l, t in BOTTOM) + '.',
      '- **Top bar** on every workspace screen: breadcrumb, search (Enter → `#search`, ⌘K focuses), Notifications → `#notifications`, New intake → `#intake-start`, account menu (dialog `dlg-account`: profile, notifications, settings, help, sign out).',
      '- **Client portal navigation** (responsive): below 768 px a bottom tab bar (Home · Matters · Documents · Messages · Profile); from 768 px a sticky top bar with the same five links, notifications (→ `#portal-updates`) and profile. Signed-out screens have no navigation.',
      '- **Miaki console sidebar:** Overview → `#platform` · Law firms · Onboard a firm · Plans and modules · Billing · Support desk · Live chat · Platform status · Miaki team · Audit log. Separate sign-in (`#vendor-signin`); Miaki logo and red accent.',
      '- **Prototype only, not product UI:** round “All screens” button with the theme toggle and the “Prototype views” bar (hidden below 768 px on portal screens).',
      '- “Reached from” and “Leads to” below list only links inside each screen’s own content, not the shared navigation.', '',
      '## Roles', '', '| Short name | Who |', '|---|---|'] + [f'| {k} | {v} |' for k, v in ROLES.items()] + ['', '## Contents', '']
groups = []
for i, t, g, d, _ in SCREENS:
    if not groups or groups[-1][0] != g: groups.append((g, []))
    groups[-1][1].append(i)
for g, ids in groups:
    md.append(f'- **{g}:** ' + ' · '.join(f'[{TITLE[i]}](#{i})' for i in ids))
md += ['- **Dialogs:** [all dialogs](#dialogs)', '']
for g, ids in groups:
    md += [f'## {g}', '']
    for i in ids:
        h, D = bodies[i], DOCS[i]
        md += [f'<a id="{i}"></a>', f'### {TITLE[i]}', '',
               f'`#{i}` · **Users:** {D["users"]} · **Requirements:** {D["reqs"]}', '', D['purpose'], '']
        secs = uniq([txt(x) for x in re.findall(r'<h2[^>]*>(.*?)</h2>', h, re.S)])
        if secs: md += ['**Sections:** ' + ' · '.join(secs), '']
        if D['rules']: md += ['**Rules:**'] + [f'- {r}' for r in D['rules']] + ['']
        nav = [ref(x) for x in inbound[i]]
        if nav: md += ['**Reached from:** ' + ', '.join(nav), '']
        out = [ref(x) for x in outlinks(h) if x != i and x in TITLE]
        if out: md += ['**Leads to:** ' + ', '.join(out), '']
        dl_ = dialogs_in(h)
        if dl_: md += ['**Dialogs:** ' + ', '.join(f'[{txt(re.search(r"<h2[^>]*>(.*?)</h2>", dlg_html[x], re.S).group(1))}](#{x})' for x in dl_), '']
        ts = toasts(h)
        if ts: md += ['**Confirmations shown:** ' + ' · '.join(f'“{x}”' for x in ts), '']
md += ['<a id="dialogs"></a>', '## Dialogs', '', 'Native `<dialog>`: Escape closes it and focus returns to the control that opened it. Cancel never changes anything.', '']
for d, h in dlg_html.items():
    title = txt(re.search(r'<h2[^>]*>(.*?)</h2>', h, re.S).group(1))
    sub = re.search(r'</h2><p[^>]*>(.*?)</p>', h, re.S)
    labels = uniq([txt(x).replace(' AI suggested', '') for x in re.findall(r'<label for="[^"]+"[^>]*>(.*?)</label>', h, re.S)] + [txt(x) for x in re.findall(r'<legend[^>]*>(.*?)</legend>', h, re.S)])
    md += [f'<a id="{d}"></a>', f'### {title}', '', f'`{d}`' + (f' · {txt(sub.group(1))}' if sub else ''), '']
    if labels: md += ['**Fields:** ' + ' · '.join(labels), '']
    acts = uniq([txt(m) for m in re.findall(r'<(?:button|a)[^>]*data-toast="[^"]*"[^>]*>(.*?)</(?:button|a)>', h, re.S)])
    if acts: md += ['**Actions:** ' + ' · '.join(acts), '']
    ts = toasts(h)
    if ts: md += ['**Outcome:** ' + ' · '.join(f'“{x}”' for x in ts), '']
    go = [ref(x) for x in uniq(re.findall(r'data-go="#([\w-]+)"', h) + re.findall(r'href="#([\w-]+)"', h)) if x in TITLE]
    if go: md += ['**Continues to:** ' + ', '.join(go), '']
    if dlg_from[d]: md += ['**Opened from:** ' + ', '.join(ref(x) for x in dlg_from[d]), '']
bodies = bodies_all
(HERE.parent / 'docs' / 'SCREENS.md').write_text('\n'.join(md) + '\n')
print('Documented', len(SCREENS), 'screens and', len(dlg_html), 'dialogs in docs/SCREENS.md')

# ---------------- CSS + self-contained prototype (../Legal_Ops_UI_Prototype.html) ----------------
# Rebuild dist/styles.css so it covers any new classes, then inline it into dist/index.html to make the single-file prototype.
import subprocess
ROOT = HERE.parent
TW = ['-c', 'tailwind.config.js', '-i', 'src/input.css', '-o', 'dist/styles.css', '--minify']
local_tw = ROOT / 'node_modules' / '.bin' / 'tailwindcss'
cmd = [str(local_tw)] + TW if local_tw.exists() else ['npx', '-y', 'tailwindcss@3.4.17'] + TW
try:
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=300)
    css_ok = r.returncode == 0
    if not css_ok: print('WARNING: Tailwind failed, using the existing dist/styles.css.\n' + (r.stderr or r.stdout).strip()[-800:])
except (OSError, subprocess.TimeoutExpired) as e:
    css_ok = False
    print(f'WARNING: could not run Tailwind ({e}); using the existing dist/styles.css.')
if css_ok: print('Rebuilt dist/styles.css')
css_file = OUT / 'styles.css'
if css_file.exists():
    page = (OUT / 'index.html').read_text()
    link = '<link rel="stylesheet" href="styles.css">'
    assert page.count(link) == 1, 'index.html must link styles.css exactly once'
    (ROOT / 'Legal_Ops_UI_Prototype.html').write_text(page.replace(link, '<style>' + css_file.read_text().strip() + '</style>'))
    print('Wrote Legal_Ops_UI_Prototype.html (self-contained)')
else:
    print('WARNING: dist/styles.css missing; Legal_Ops_UI_Prototype.html not updated.')
