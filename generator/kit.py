"""Shared UI kit — Tailwind markup that maps 1:1 to React components (Button, Badge, Card, KpiCard, DataTable, AppShell)."""
from html import escape as E

IC = {
 'home':'M3 10.5L12 3l9 7.5V21h-6v-6H9v6H3z',
 'inbox':'M22 12h-6l-2 3h-4l-2-3H2 M5.45 5.11L2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z',
 'briefcase':'M3 7h18v13H3z M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2',
 'users':'M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2 M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8z M23 21v-2a4 4 0 0 0-3-3.87 M16 3.13a4 4 0 0 1 0 7.75',
 'calendar':'M3 5h18v16H3z M16 3v4 M8 3v4 M3 10h18',
 'file':'M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z M14 2v6h6',
 'shield':'M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z',
 'sparkles':'M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9z M19 17l.8 2.2L22 20l-2.2.8L19 23l-.8-2.2L16 20l2.2-.8z',
 'book':'M4 19.5A2.5 2.5 0 0 1 6.5 17H20V3H6.5A2.5 2.5 0 0 0 4 5.5z M4 19.5A2.5 2.5 0 0 0 6.5 22H20v-5',
 'chart':'M3 3v18h18 M7 15l4-4 3 3 5-6',
 'settings':'M4 21v-7 M4 10V3 M12 21v-9 M12 8V3 M20 21v-5 M20 12V3 M1 14h6 M9 8h6 M17 16h6',
 'bell':'M18 8a6 6 0 0 0-12 0c0 7-3 9-3 9h18s-3-2-3-9 M13.73 21a2 2 0 0 1-3.46 0',
 'search':'M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16z M21 21l-4.35-4.35',
 'message':'M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z',
 'upload':'M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4 M17 8l-5-5-5 5 M12 3v12',
 'download':'M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4 M7 10l5 5 5-5 M12 15V3',
 'user':'M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2 M12 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8z',
 'plus':'M12 5v14 M5 12h14','check':'M20 6L9 17l-5-5',
 'alert':'M12 9v4 M12 17h.01 M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z',
 'clock':'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20z M12 6v6l4 2',
 'mic':'M12 1a3 3 0 0 0-3 3v8a3 3 0 0 0 6 0V4a3 3 0 0 0-3-3z M19 10v2a7 7 0 0 1-14 0v-2 M12 19v4',
 'lock':'M5 11h14v10H5z M8 11V7a4 4 0 0 1 8 0v4',
 'chev-r':'M9 18l6-6-6-6','chev-l':'M15 18l-6-6 6-6','chev-d':'M6 9l6 6 6-6',
 'more':'M5 12h.01 M12 12h.01 M19 12h.01','filter':'M22 3H2l8 9.46V19l4 2v-8.54z',
 'scale':'M12 3v18 M7 21h10 M4 7h16 M7 7l-3 7a3 3 0 0 0 6 0z M17 7l-3 7a3 3 0 0 0 6 0z',
 'globe':'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20z M2 12h20 M12 2a15 15 0 0 1 0 20 M12 2a15 15 0 0 0 0 20',
 'palette':'M12 22a10 10 0 1 1 10-10c0 2.5-2 3-3.5 3H16a2 2 0 0 0-1.5 3.3A2 2 0 0 1 12 22z M7.5 10.5h.01 M12 7.5h.01 M16.5 10.5h.01',
 'help':'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20z M9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3 M12 17h.01',
 'trend':'M23 6l-9.5 9.5-5-5L1 18 M17 6h6v6','arrow-r':'M5 12h14 M12 5l7 7-7 7',
 'edit':'M12 20h9 M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z','refresh':'M23 4v6h-6 M20.49 15a9 9 0 1 1-2.12-9.36L23 10',
 'x':'M18 6L6 18 M6 6l12 12','menu':'M3 6h18 M3 12h18 M3 18h18','link':'M10 13a5 5 0 0 0 7.5.5l3-3a5 5 0 0 0-7-7l-1.7 1.7 M14 11a5 5 0 0 0-7.5-.5l-3 3a5 5 0 0 0 7 7l1.7-1.7',
 'phone':'M22 16.9v3a2 2 0 0 1-2.2 2 19.8 19.8 0 0 1-8.6-3.1 19.5 19.5 0 0 1-6-6A19.8 19.8 0 0 1 2.1 4.2 2 2 0 0 1 4.1 2h3a2 2 0 0 1 2 1.7c.1 1 .4 1.9.7 2.8a2 2 0 0 1-.5 2.1L8.1 9.9a16 16 0 0 0 6 6l1.3-1.3a2 2 0 0 1 2.1-.4c.9.3 1.8.6 2.8.7a2 2 0 0 1 1.7 2z',
 'building':'M4 21V3h12v18 M16 9h4v12 M8 7h4 M8 11h4 M8 15h4 M2 21h20','eye':'M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z',
 'grid':'M3 3h7v7H3z M14 3h7v7h-7z M14 14h7v7h-7z M3 14h7v7H3z','key':'M21 2l-2 2m-7.6 7.6a5.5 5.5 0 1 1-7.8 7.8 5.5 5.5 0 0 1 7.8-7.8zm0 0L15.5 7.5m0 0l3 3L22 7l-3-3m-3.5 3.5L19 4',
}

def ic(name, cls='w-5 h-5', label=None):
    aria = f'role="img" aria-label="{E(label)}"' if label else 'aria-hidden="true"'
    return (f'<svg class="{cls} shrink-0" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" '
            f'stroke-linecap="round" stroke-linejoin="round" {aria}><path d="{IC[name]}"/></svg>')

TONE = {
 'ok':'bg-ok-bg text-ok','warn':'bg-warn-bg text-warn','bad':'bg-bad-bg text-bad','info':'bg-info-bg text-info',
 'ai':'bg-ai-bg text-ai','neutral':'bg-raised text-muted','accent':'bg-accent-subtle text-accent-text'}

def badge(label, tone='neutral', dot=True):
    d = '<span class="w-1.5 h-1.5 rounded-full bg-current" aria-hidden="true"></span>' if dot else ''
    return f'<span class="inline-flex items-center gap-1.5 rounded-full px-2 py-0.5 text-xs font-bold whitespace-nowrap {TONE[tone]}">{d}{E(label)}</span>'

BTN = {
 'primary':'bg-accent text-accent-on hover:bg-accent-hover',
 'secondary':'bg-raised text-ink border border-line-strong hover:bg-hover',
 'ghost':'text-accent-text hover:bg-accent-subtle',
 'danger':'bg-bad-bg text-bad hover:opacity-90'}

def btn(label, v='primary', size='md', icon=None, href=None, extra='', attrs=''):
    sz = 'h-10 px-4 text-sm' if size == 'md' else 'h-8 px-3 text-[13px]'
    i = ic(icon, 'w-4 h-4') if icon else ''
    cls = f'inline-flex items-center justify-center gap-2 rounded-md font-bold whitespace-nowrap transition-colors {sz} {BTN[v]} {extra}'
    if href:
        return f'<a href="{href}" class="{cls}" {attrs}>{i}{E(label)}</a>'
    return f'<button type="button" class="{cls}" {attrs}>{i}{E(label)}</button>'

def iconbtn(icon, label, dot=False):
    d = '<span class="absolute top-2 right-2 w-2 h-2 rounded-full bg-bad" aria-hidden="true"></span>' if dot else ''
    return (f'<button type="button" aria-label="{E(label)}" class="relative inline-flex items-center justify-center w-10 h-10 rounded-md '
            f'bg-raised border border-line text-muted hover:text-ink">{ic(icon)}{d}</button>')

def avatar(init, size='w-8 h-8 text-xs'):
    return f'<span class="inline-flex items-center justify-center rounded-full bg-accent-subtle text-accent-text font-bold shrink-0 {size}" aria-hidden="true">{E(init)}</span>'

def person(init, name, sub=None):
    s = f'<span class="block text-xs text-muted">{E(sub)}</span>' if sub else ''
    return f'<span class="inline-flex items-center gap-2.5">{avatar(init)}<span><span class="block text-sm font-medium text-ink">{E(name)}</span>{s}</span></span>'

def card(title, body, action=None, href='#', extra='', pad='p-5'):
    a = f'<a href="{href}" class="text-xs font-bold text-accent-text hover:underline whitespace-nowrap">{E(action)}</a>' if action else ''
    h = f'<div class="flex items-center justify-between gap-3 mb-4"><h2 class="text-base font-bold text-ink">{E(title)}</h2>{a}</div>' if title else ''
    return f'<section class="bg-surface border border-line rounded-lg {pad} {extra}">{h}{body}</section>'

KT = {'gold':('bg-accent-subtle','text-accent'),'blue':('bg-info-bg','text-info'),'green':('bg-ok-bg','text-ok'),
      'red':('bg-bad-bg','text-bad'),'sky':('bg-ai-bg','text-ai')}

def kpi(tone, label, value, delta, icon, href='#'):
    bg, fg = KT[tone]
    return (f'<a href="{href}" class="block bg-surface border border-line rounded-lg p-4 hover:border-line-strong transition-colors">'
            f'<span class="flex items-center gap-3"><span class="inline-flex items-center justify-center w-9 h-9 rounded-md {bg} {fg}">{ic(icon)}</span>'
            f'<span class="text-[13px] text-muted leading-tight">{E(label)}</span></span>'
            f'<span class="block mt-2 text-[28px] leading-8 font-bold text-ink tnum">{E(value)}</span>'
            f'<span class="block mt-1 text-xs {fg}">{E(delta)}</span></a>')

def table(cols, rows, minw='720px'):
    """cols: list of (label, class). rows: list of lists of html strings (escaped by caller)."""
    th = ''.join(f'<th scope="col" class="px-4 py-2.5 text-left text-xs font-bold uppercase tracking-wide text-muted whitespace-nowrap {c}">{E(l)}</th>' for l, c in cols)
    tr = ''.join('<tr class="border-b border-line last:border-0 hover:bg-raised">' +
                 ''.join(f'<td class="px-4 py-3 text-sm text-muted align-middle {cols[i][1]}">{cell}</td>' for i, cell in enumerate(r)) + '</tr>' for r in rows)
    return (f'<div class="scroll"><table class="w-full border-collapse" style="min-width:{minw}">'
            f'<thead><tr class="bg-raised">{th}</tr></thead><tbody>{tr}</tbody></table></div>')

def t1(txt):  # primary cell text
    return f'<span class="font-medium text-ink">{E(txt)}</span>'

def t2(main, sub):
    return f'<span class="block font-medium text-ink">{E(main)}</span><span class="block text-xs text-muted">{E(sub)}</span>'

def meter(p, w='w-16'):
    c = 'bg-ok' if p >= 70 else 'bg-warn' if p >= 50 else 'bg-bad'
    return (f'<span class="inline-flex items-center gap-2"><span class="{w} h-1.5 rounded-full bg-raised overflow-hidden" role="meter" aria-valuenow="{p}" aria-valuemin="0" aria-valuemax="100" aria-label="Readiness">'
            f'<span class="block h-full {c}" style="width:{min(p,100)}%"></span></span><span class="text-xs font-bold text-ink tnum">{p}%</span></span>')

def bar(p, tone='bg-info'):
    return f'<span class="block h-2 rounded-full bg-raised overflow-hidden"><span class="block h-full {tone}" style="width:{min(p,100)}%"></span></span>'

def page_head(title, sub, actions=''):
    s = f'<p class="mt-1 text-sm text-muted max-w-3xl">{E(sub)}</p>' if sub else ''
    return (f'<div class="flex flex-wrap items-end justify-between gap-4"><div><h1 class="font-serif text-[30px] leading-9 font-semibold text-ink">{E(title)}</h1>{s}</div>'
            f'<div class="flex flex-wrap gap-2">{actions}</div></div>')

def tabs(items, active=0):
    out = ''.join(f'<a href="#" class="pb-3 -mb-px border-b-2 text-sm whitespace-nowrap {"border-accent text-accent-text font-bold" if i==active else "border-transparent text-muted hover:text-ink font-medium"}" {"aria-current=page" if i==active else ""}>{E(t)}</a>' for i, t in enumerate(items))
    return f'<nav aria-label="Sections" class="scroll"><div class="flex gap-7 border-b border-line">{out}</div></nav>'

def pills(items, active=0):
    out = ''.join(f'<button type="button" class="h-8 px-3 rounded-sm text-sm whitespace-nowrap {"bg-accent-subtle text-accent-text font-bold" if i==active else "text-muted hover:text-ink font-medium"}" aria-pressed="{"true" if i==active else "false"}">{E(t)}</button>' for i, t in enumerate(items))
    return f'<div class="scroll"><div class="inline-flex gap-1 p-1 rounded-md bg-surface border border-line">{out}</div></div>'

def field(label, value='', ph='', icon=None, kind='input', hint=None, id_=None, opts=None, ai=False):
    fid = id_ or 'f-' + ''.join(ch for ch in label.lower() if ch.isalnum())
    aib = ' ' + badge('AI suggested', 'ai', dot=False) if ai else ''
    h = f'<span class="text-xs text-muted">{E(hint)}</span>' if hint else ''
    if kind == 'select':
        ctl = f'<select id="{fid}" class="h-10 w-full rounded-md bg-raised border border-line px-3 text-sm text-ink">' + ''.join(f'<option>{E(o)}</option>' for o in opts) + '</select>'
    elif kind == 'textarea':
        ctl = f'<textarea id="{fid}" rows="4" class="w-full rounded-md bg-raised border border-line px-3 py-2 text-sm text-ink leading-6">{E(value)}</textarea>'
    else:
        pre = f'<span class="absolute left-3 top-1/2 -translate-y-1/2 text-muted">{ic(icon,"w-4 h-4")}</span>' if icon else ''
        ctl = f'<span class="relative block">{pre}<input id="{fid}" value="{E(value)}" placeholder="{E(ph)}" class="h-10 w-full rounded-md bg-raised border border-line {"pl-9" if icon else "pl-3"} pr-3 text-sm text-ink placeholder:text-muted"></span>'
    return f'<div class="flex flex-col gap-1.5"><label for="{fid}" class="text-xs font-bold text-muted flex items-center gap-2">{E(label)}{aib}</label>{ctl}{h}</div>'

NAV = [('Workspace',[('home','Dashboard','dashboard'),('inbox','Intake','intake'),('briefcase','Matters','matters'),('users','Clients','client'),('calendar','Calendar','calendar'),('file','Documents','documents')]),
       ('Intelligence',[('sparkles','AI Assistant','ai'),('book','Knowledge','knowledge')]),
       ('Operations',[('shield','Compliance','compliance'),('user','Team & Capacity','team'),('chart','Reports','reports')])]
BOTTOM = [('settings','Settings','branding'),('help','Help & Support',None)]

def _navlink(icon, label, target, active):
    on = label == active
    cls = 'bg-side-active text-side-active-ink font-bold' if on else 'text-side-ink hover:bg-white/5 font-medium'
    href = f'#{target}' if target else '#'
    soon = ''
    return f'<a href="{href}" class="flex items-center gap-3 h-10 px-3 rounded-md text-sm {cls}" {"aria-current=page" if on else ""}>{ic(icon)}<span>{E(label)}</span>{soon}</a>'

def brand_block():
    return ('<div class="flex items-center gap-3 px-1"><span class="inline-flex items-center justify-center w-10 h-10 rounded-md border border-accent text-accent bg-side-active" data-firm-logo>'
            + ic('scale') + '</span><span><span class="block font-serif text-xl leading-6 font-semibold text-white" data-firm-name>Your Firm</span>'
            '<span class="block text-xs text-side-muted" data-firm-tagline>Legal Operations Platform</span></span></div>')

def sidebar(active):
    groups = ''.join(f'<div><p class="px-3 mb-1 text-xs font-bold uppercase tracking-wider text-side-muted">{g}</p><div class="flex flex-col gap-0.5">' +
                     ''.join(_navlink(i, l, t, active) for i, l, t in items) + '</div></div>' for g, items in NAV)
    bottom = ''.join(_navlink(i, l, t, active) for i, l, t in BOTTOM)
    return (f'<aside class="hidden lg:flex flex-col gap-6 w-[248px] shrink-0 bg-side border-r border-side-line px-4 py-5 sticky top-0 h-screen overflow-y-auto">'
            f'{brand_block()}<nav aria-label="Main" class="flex flex-col gap-5">{groups}</nav><div class="mt-auto flex flex-col gap-0.5">{bottom}</div></aside>')

def mobilenav(active):
    links = ''.join(f'<a href="#{t}" class="px-3 h-9 inline-flex items-center rounded-md text-sm whitespace-nowrap {"bg-side-active text-side-active-ink font-bold" if l==active else "text-side-ink"}">{E(l)}</a>'
                    for g, items in NAV for i, l, t in items if t) + f'<a href="#branding" class="px-3 h-9 inline-flex items-center rounded-md text-sm text-side-ink whitespace-nowrap">Settings</a>'
    return (f'<div class="lg:hidden bg-side border-b border-side-line"><div class="flex items-center gap-3 px-4 py-3">{brand_block()}</div>'
            f'<nav aria-label="Main" class="scroll px-3 pb-3"><div class="flex gap-1">{links}</div></nav></div>')

def topbar(crumb, user=('RK','Rahman Kabir','Managing Partner')):
    return ('<header class="flex flex-wrap items-center gap-3 md:gap-4 px-4 md:px-8 py-4 border-b border-line bg-canvas">'
            f'<p class="text-sm text-muted flex-1 min-w-[140px]">{crumb}</p>'
            '<label class="relative w-full sm:w-80 order-last sm:order-none"><span class="sr-only">Search</span>'
            f'<span class="absolute left-3 top-1/2 -translate-y-1/2 text-muted">{ic("search","w-4 h-4")}</span>'
            '<input type="search" placeholder="Search clients, matters, documents…" class="h-10 w-full rounded-md bg-surface border border-line pl-9 pr-12 text-sm text-ink placeholder:text-muted">'
            '<kbd class="absolute right-3 top-1/2 -translate-y-1/2 text-[11px] text-muted border border-line rounded px-1.5">⌘K</kbd></label>'
            + iconbtn('bell','Notifications, 3 unread',True) + btn('New intake','primary','md','plus','#intake') +
            f'<span class="hidden md:inline-flex">{person(user[0],user[1],user[2])}</span></header>')

def shell(sid, active, crumb, content, user=None):
    tb = topbar(crumb, user) if user else topbar(crumb)
    return (f'<section class="screen" id="screen-{sid}" data-screen="{sid}" hidden><div class="lg:flex min-h-screen">{sidebar(active)}'
            f'<div class="flex-1 min-w-0 flex flex-col">{mobilenav(active)}{tb}<main class="flex-1 px-4 md:px-8 pt-6 pb-24 flex flex-col gap-6 max-w-[1320px] w-full">{content}</main></div></div></section>')
