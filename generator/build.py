import os, json, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
OUT = HERE.parent / 'dist'
from kit import *
from screens_a import dashboard, matters, matter, ai, intake
from screens_b import compliance, client, team, branding, users
from screens_c import portal, platform
from screens_d import calendar, documents, knowledge, reports

SCREENS = [  # id, title, group, description, builder
 ('dashboard','Management dashboard','Firm workspace','KPIs, hearings, AI shortcuts, high-attention matters, capacity, compliance',dashboard),
 ('intake','Intake review','Firm workspace','Omnichannel request → AI-suggested fields → convert to matter',intake),
 ('matters','Matters portfolio','Firm workspace','Search, filters, saved views, readiness',matters),
 ('matter','Matter workspace','Firm workspace','Stage, readiness, tasks, documents, hearing, team, activity',matter),
 ('calendar','Calendar','Firm workspace','Week view of hearings, deadlines, meetings, compliance and leave',calendar),
 ('documents','Documents','Firm workspace','Library, verification queue, versions, visibility',documents),
 ('ai','AI legal assessment','Firm workspace','Grounded summary, references, missing items, approval gate',ai),
 ('client','Client 360°','Firm workspace','Relationship, matters, contacts, interactions, obligations',client),
 ('knowledge','Knowledge','Firm workspace','Permission-aware search of past work with match reasons',knowledge),
 ('compliance','Compliance and renewals','Firm workspace','Register, reminders, escalation, evidence',compliance),
 ('team','Team and capacity','Firm workspace','Workload, AI team recommendation, rebalancing',team),
 ('reports','Reports','Firm workspace','Report catalogue, portfolio report, exports',reports),
 ('branding','Firm branding','Firm settings','White-label: name, logo, accent colour (live)',branding),
 ('users','Users and roles','Firm settings','Staff, scopes, MFA, role permission matrix',users),
 ('portal','Client portal','Client','Mobile web: home, matter view, upload',portal),
 ('platform','Platform console','Product owner','Multi-firm onboarding and modules (Phase 3)',platform),
]

HEAD = '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=EB+Garamond:wght@500;600&family=Lato:wght@400;700;900&display=swap">
<link rel="stylesheet" href="{css}">
</head>
<body class="font-sans text-ink bg-canvas antialiased">
'''

menu_items = ''.join(f'<li><a href="#{i}" class="flex flex-col px-3 py-2 rounded-md hover:bg-raised"><span class="text-sm font-bold text-ink">{E(t)}</span><span class="text-xs text-muted">{E(g)} · {E(d)}</span></a></li>' for i,t,g,d,_ in SCREENS)
MENU = ('<button type="button" id="menu-btn" aria-expanded="false" aria-controls="menu" aria-label="All screens" title="All screens" class="fixed bottom-5 right-5 z-50 w-12 h-12 rounded-full bg-accent text-accent-on shadow-xl inline-flex items-center justify-center">'
        + ic('grid','w-5 h-5') + '</button>'
        '<div id="menu" hidden class="fixed bottom-20 right-5 z-50 w-[min(360px,calc(100vw-40px))] max-h-[70vh] overflow-y-auto rounded-lg bg-surface border border-line-strong shadow-2xl p-2">'
        '<p class="px-3 pt-2 pb-1 text-xs font-bold uppercase tracking-wider text-muted">Prototype screens</p><ul>' + menu_items + '</ul>'
        '<p class="px-3 py-2 text-xs text-muted">Sample data throughout. Built with Tailwind tokens for React handoff.</p></div>')

SCRIPT = '''<script>
{
const ids = %s;
const show = () => {
  const id = ids.includes(location.hash.slice(1)) ? location.hash.slice(1) : 'dashboard';
  document.querySelectorAll('[data-screen]').forEach(s => { s.hidden = s.dataset.screen !== id; });
  window.scrollTo(0, 0);
  menu.hidden = true; btn.setAttribute('aria-expanded', 'false');
};
const btn = document.getElementById('menu-btn'), menu = document.getElementById('menu');
btn.addEventListener('click', () => { menu.hidden = !menu.hidden; btn.setAttribute('aria-expanded', String(!menu.hidden)); });
document.addEventListener('keydown', e => { if (e.key === 'Escape' && !menu.hidden) { menu.hidden = true; btn.setAttribute('aria-expanded','false'); btn.focus(); } });
addEventListener('hashchange', show);
// White-label branding: updates every screen live
const DEF = { name: 'Your Firm', tag: 'Legal Operations Platform', accent: '#E9B35E' };
let brand = { ...DEF };
try { brand = { ...DEF, ...JSON.parse(localStorage.getItem('lop-brand') || '{}') }; } catch (e) {}
const apply = () => {
  document.documentElement.style.setProperty('--accent', brand.accent);
  document.querySelectorAll('[data-firm-name]').forEach(n => { n.textContent = brand.name || DEF.name; });
  document.querySelectorAll('[data-firm-tagline]').forEach(n => { n.textContent = brand.tag || ''; });
  document.querySelectorAll('[data-accent]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.accent.toLowerCase() === brand.accent.toLowerCase())));
  const ni = document.getElementById('b-name'), ti = document.getElementById('b-tag');
  if (ni && document.activeElement !== ni) ni.value = brand.name;
  if (ti && document.activeElement !== ti) ti.value = brand.tag;
  try { localStorage.setItem('lop-brand', JSON.stringify(brand)); } catch (e) {}
};
document.addEventListener('input', e => {
  if (e.target.id === 'b-name') { brand.name = e.target.value; apply(); }
  if (e.target.id === 'b-tag') { brand.tag = e.target.value; apply(); }
});
document.addEventListener('click', e => {
  const sw = e.target.closest('[data-accent]'); if (sw) { brand.accent = sw.dataset.accent; apply(); }
  if (e.target.closest('#b-reset')) { brand = { ...DEF }; apply(); }
  const sw2 = e.target.closest('[role=switch]'); if (sw2) { const on = sw2.getAttribute('aria-checked') !== 'true'; sw2.setAttribute('aria-checked', String(on)); sw2.classList.toggle('bg-accent', on); sw2.classList.toggle('bg-line-strong', !on); sw2.firstElementChild.classList.toggle('translate-x-5', on); }
  const pill = e.target.closest('[aria-pressed]:not([data-accent])'); if (pill && pill.parentElement) { pill.parentElement.querySelectorAll('[aria-pressed]').forEach(p => { const a = p === pill; p.setAttribute('aria-pressed', String(a)); p.className = p.className.replace(a ? /text-muted hover:text-ink font-medium/ : /bg-accent-subtle text-accent-text font-bold/, a ? 'bg-accent-subtle text-accent-text font-bold' : 'text-muted hover:text-ink font-medium'); }); }
});
apply(); show();
}
</script>
''' % json.dumps([s[0] for s in SCREENS])

os.makedirs(OUT / 'screens', exist_ok=True)
bodies = {i: b() for i,_,_,_,b in SCREENS}
with open(OUT / 'index.html','w') as f:
    f.write(HEAD.format(title='Legal Ops Platform UI', css='styles.css') + '\n'.join(bodies.values()) + MENU + SCRIPT + '</body>\n</html>\n')
for i,t,g,d,_ in SCREENS:
    html = bodies[i].replace(' hidden>', '>', 1)
    import re
    html = re.sub(r'<div data-proto .*?</a></div>', '', html, count=1, flags=re.S)
    with open(OUT / 'screens' / f'{i}.html','w') as f:
        f.write(HEAD.format(title=t, css='../styles.css') + f'<!-- {t} — {g}. {d}. Static Tailwind markup for React handoff. -->\n' + html + '\n</body>\n</html>\n')
print('Built', len(SCREENS), 'screens into', OUT)
