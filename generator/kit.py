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
 'bold':'M6 4h8a4 4 0 0 1 0 8H6z M6 12h9a4 4 0 0 1 0 8H6z','italic':'M19 4h-9 M14 20H5 M15 4L9 20','underline':'M6 4v6a6 6 0 0 0 12 0V4 M4 20h16',
 'list':'M8 6h13 M8 12h13 M8 18h13 M3 6h.01 M3 12h.01 M3 18h.01','list-ol':'M10 6h11 M10 12h11 M10 18h11 M4 6h1v4 M4 10h2 M6 18H4c0-1 2-2 2-3s-1-1.5-2-1',
 'unformat':'M4 7V4h16v3 M5 20h6 M13 4L8 20 M15 15l5 5 M20 15l-5 5','image':'M3 3h18v18H3z M8.5 10a1.5 1.5 0 1 0 0-3 1.5 1.5 0 0 0 0 3z M21 15l-5-5L5 21',
 'ban':'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20z M4.9 4.9l14.2 14.2',
 'external':'M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6 M15 3h6v6 M10 14L21 3',
 'arrow-up':'M12 19V5 M5 12l7-7 7 7','arrow-down':'M12 5v14 M19 12l-7 7-7-7',
 'pin':'M20 10c0 6-8 12-8 12s-8-6-8-12a8 8 0 0 1 16 0z M12 13a3 3 0 1 0 0-6 3 3 0 0 0 0 6z',
 'heading':'M6 4v16 M18 4v16 M6 12h12','pilcrow':'M13 4v16 M17 4v16 M19 4H9.5a4.5 4.5 0 0 0 0 9H13',
 'trash':'M3 6h18 M8 6V4h8v2 M19 6l-1 14H6L5 6 M10 11v6 M14 11v6',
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
    return f'<span class="inline-flex items-center gap-1.5 h-fit rounded-full px-2 py-0.5 text-xs font-bold whitespace-nowrap {TONE[tone]}">{d}{E(label)}</span>'

BTN = {
 'primary':'bg-accent text-accent-on hover:bg-accent-hover',
 'secondary':'bg-raised text-ink border border-line-strong hover:bg-hover',
 'ghost':'text-accent-text hover:bg-accent-subtle',
 'danger':'bg-bad-bg text-bad hover:opacity-90'}

def act(dialog=None, toast=None, go=None, close=False):
    """Prototype behaviour attributes: open a <dialog>, show a status toast, go to a screen, close the open dialog."""
    a = ''
    if dialog: a += f' data-dialog="{dialog}" aria-haspopup="dialog"'
    if toast: a += f' data-toast="{E(toast)}"'
    if go: a += f' data-go="{go}"'
    if close: a += ' data-close'
    return a

def btn(label, v='primary', size='md', icon=None, href=None, extra='', attrs='', dialog=None, toast=None, go=None, close=False):
    attrs = attrs + act(dialog, toast, go, close)
    sz = 'h-10 px-4 text-sm' if size == 'md' else 'h-8 px-3 text-[13px]'
    i = ic(icon, 'w-4 h-4') if icon else ''
    cls = f'inline-flex items-center justify-center gap-2 rounded-md font-bold whitespace-nowrap transition-colors {sz} {BTN[v]} {extra}'
    if href:
        return f'<a href="{href}" class="{cls}" {attrs}>{i}{E(label)}</a>'
    return f'<button type="button" class="{cls}" {attrs}>{i}{E(label)}</button>'

def iconbtn(icon, label, dot=False, href=None, dialog=None, toast=None, size='w-10 h-10'):
    d = '<span class="absolute top-2 right-2 w-2 h-2 rounded-full bg-bad" aria-hidden="true"></span>' if dot else ''
    cls = f'relative inline-flex items-center justify-center {size} rounded-md bg-raised border border-line text-muted hover:text-ink shrink-0'
    if href:
        return f'<a href="{href}" aria-label="{E(label)}" class="{cls}">{ic(icon)}{d}</a>'
    return f'<button type="button" aria-label="{E(label)}" class="{cls}"{act(dialog, toast)}>{ic(icon)}{d}</button>'

def avatar(init, size='w-8 h-8 text-xs'):
    return f'<span class="inline-flex items-center justify-center rounded-full bg-accent-subtle text-accent-text font-bold shrink-0 {size}" aria-hidden="true">{E(init)}</span>'

def person(init, name, sub=None, href=None, new_tab=False):
    """Avatar + name (+ subline). With href the name becomes a link; new_tab opens it in another tab (icon + screen-reader note)."""
    s = f'<span class="block text-xs text-muted">{E(sub)}</span>' if sub else ''
    if href:
        tab = ' target="_blank" rel="noopener"' if new_tab else ''
        extra = (ic('external', 'w-3.5 h-3.5 text-muted') + '<span class="sr-only"> (opens profile in a new tab)</span>') if new_tab else ''
        nm = (f'<a href="{href}"{tab} class="inline-flex items-center gap-1 min-h-[24px] text-sm font-bold text-ink underline-offset-2 hover:underline hover:text-accent-text '
              f'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent rounded-sm">{E(name)}{extra}</a>')
    else:
        nm = f'<span class="block text-sm font-medium text-ink">{E(name)}</span>'
    return f'<span class="inline-flex items-center gap-2.5">{avatar(init)}<span>{nm}{s}</span></span>'

# Document visibility: one vocabulary everywhere (CLAUDE.md rule 6). Badge tones follow DESIGN_GUIDE §5.1.
VIS = [('Internal', 'neutral', 'Firm staff on the matter only. Never shown in the client portal.'),
       ('Client visible', 'info', 'Shown to the client in their portal. Never use for privileged or unapproved AI content.'),
       ('Restricted', 'bad', 'Only the people on this document’s access list (ethical wall), even within the matter team.')]
VIS_OPTS = [v for v, _, _ in VIS]

def vis_badge(v):
    return badge(v, dict((n, t) for n, t, _ in VIS)[v], False)

def vis_choice(name, current):
    """Radio cards for visibility. Each card toggles its [data-panel-of=name][data-panel-key=value] note (build.py script)."""
    return (f'<fieldset class="flex flex-col gap-2"><legend class="mb-1 text-xs font-bold text-muted">Who can see this document? *</legend>' + ''.join(
        f'<label class="flex items-start gap-3 p-3 min-h-[44px] rounded-md border border-line bg-raised cursor-pointer has-[:checked]:border-accent has-[:checked]:bg-accent-subtle has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-accent">'
        f'<input type="radio" name="{name}" value="{E(v)}" data-panel class="mt-1 w-4 h-4 accent-[var(--accent)]" {"checked" if v == current else ""}>'
        f'<span class="flex-1"><span class="flex flex-wrap items-center gap-2 text-sm font-bold text-ink">{E(v)}{" " + badge("Current","neutral",False) if v == current else ""}</span>'
        f'<span class="block text-xs text-muted">{E(d)}</span></span></label>' for v, _, d in VIS) + '</fieldset>')

def view_bar(name, items, default, extra=''):
    """Row of view buttons above a list. items: (key, icon, label, count). Each is a radio with data-panel; the list panels use
    data-panel-of=name / data-panel-key=key (build.py script switches them). extra: trailing html, e.g. a link."""
    lab = ('shrink-0 inline-flex items-center gap-2 min-h-[44px] px-4 rounded-md border border-line bg-surface text-sm whitespace-nowrap cursor-pointer text-muted hover:text-ink hover:border-line-strong '
           'has-[:checked]:border-accent has-[:checked]:bg-accent-subtle has-[:checked]:text-accent-text has-[:checked]:font-bold has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-accent')
    return (f'<fieldset class="min-w-0"><legend class="sr-only">Views</legend><div class="scroll relative"><div class="flex w-max min-w-full gap-2 pb-1">' + ''.join(
        f'<label class="{lab}"><input type="radio" name="{name}" value="{k}" data-panel class="sr-only" {"checked" if k == default else ""}>{ic(i,"w-4 h-4")}<span>{E(l)}</span>'
        f'<span class="min-w-[24px] px-1.5 py-0.5 rounded-sm bg-raised text-xs font-bold text-center tnum">{n}</span></label>' for k, i, l, n in items) + extra + '</div></div></fieldset>')

def layout_toggle(items, active, label='Layout'):
    """Segmented List | Board switch between two screens that show the same records. items: (label, icon, href).
    Links, not radios: each layout is its own route, so the current one carries aria-current."""
    a = ('inline-flex items-center gap-2 min-h-[36px] max-md:min-h-[44px] px-3 rounded text-sm whitespace-nowrap focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent ')
    return (f'<nav aria-label="{E(label)}" class="inline-flex w-max gap-1 p-1 rounded-md bg-raised border border-line">' + ''.join(
        f'<a href="{h}" class="{a}{"bg-accent text-accent-on font-bold" if l == active else "text-muted hover:text-ink font-medium"}" {"aria-current=page" if l == active else ""}>{ic(i,"w-4 h-4")}{E(l)}</a>'
        for l, i, h in items) + '</nav>')

MATTER_LAYOUTS = [('List', 'list', '#matters'), ('Board', 'grid', '#matters-board')]

def view_panel(name, key, default, html):
    return f'<div data-panel-of="{name}" data-panel-key="{key}" {"" if key == default else "hidden"}>{html}</div>'

def switch_row(label, sub, on=False):
    """Setting with an on/off switch (role=switch; build.py script toggles it)."""
    sid = 'sw-' + ''.join(ch for ch in label.lower() if ch.isalnum())[:24]
    return (f'<li class="flex items-center gap-4 py-3"><span class="flex-1"><span id="{sid}" class="block text-sm font-bold text-ink">{E(label)}</span><span class="block text-xs text-muted">{E(sub)}</span></span>'
            f'<button type="button" role="switch" aria-checked="{"true" if on else "false"}" aria-labelledby="{sid}" class="w-14 h-11 inline-flex items-center justify-center rounded-md focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent">'
            f'<span data-track class="w-11 h-6 rounded-full p-0.5 {"bg-accent" if on else "bg-line-strong"}"><span class="block w-5 h-5 rounded-full bg-white {"translate-x-5" if on else ""}"></span></span></button></li>')

def row_actions(name, edit_dialog, cancel_dialog):
    """Edit + Cancel icon buttons for a task row (labelled for screen readers, 40 px; table rows are desktop-first).
    Tasks are never hard-deleted (SRS FR-024): Cancel keeps the task with a Cancelled status."""
    b = lambda icon, label, dlg, tone: (f'<button type="button" aria-label="{E(label)}: {E(name)}" title="{E(label)}" data-dialog="{dlg}" aria-haspopup="dialog" '
                                        f'class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted {tone} hover:bg-raised focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent">{ic(icon,"w-4 h-4")}</button>')
    return '<span class="inline-flex items-center gap-1">' + b('edit', 'Edit task', edit_dialog, 'hover:text-ink') + b('ban', 'Cancel task', cancel_dialog, 'hover:text-ink') + '</span>'

def card(title, body, action=None, href=None, extra='', pad='p-5', dialog=None, toast=None):
    if action and (dialog or (toast and not href)):
        a = f'<button type="button" class="inline-flex items-center min-h-[32px] text-xs font-bold text-accent-text hover:underline whitespace-nowrap"{act(dialog, toast)}>{E(action)}</button>'
    elif action:
        assert href, f'card action "{action}" needs a target'
        a = f'<a href="{href}" class="inline-flex items-center min-h-[32px] text-xs font-bold text-accent-text hover:underline whitespace-nowrap"{act(toast=toast)}>{E(action)}</a>'
    else:
        a = ''
    h = f'<div class="flex items-center justify-between gap-3 mb-4"><h2 class="text-base font-bold text-ink">{E(title)}</h2>{a}</div>' if title else ''
    return f'<section class="bg-surface border border-line rounded-lg {pad} {extra}">{h}{body}</section>'

# ---- Dashboard look (tinted tiles; tint classes live in src/input.css) ----
TINT = {'gold':'accent','blue':'info','green':'ok','red':'bad','sky':'ai','amber':'warn','violet':'violet','rose':'rose'}
FOCUS = 'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent'

def stat_tile(tone, label, value, delta, icon, href, trend=None, delta_tone=None):
    """Large KPI tile with a tinted gradient. trend: 'up' | 'down' | None (arrow before the delta).
    delta_tone: ok | warn | bad colours the delta words (never colour alone: the words say what it means)."""
    arrow = ic('arrow-up' if trend == 'up' else 'arrow-down', 'w-3.5 h-3.5') if trend else ''
    bars = ('<span class="flex items-end gap-0.5 h-6 tint-text opacity-50" aria-hidden="true">' +
            ''.join(f'<span class="w-1 {h} rounded-sm bg-current"></span>' for h in ('h-2', 'h-3', 'h-4', 'h-6')) + '</span>')
    return (f'<a href="{href}" class="tile tint-{TINT[tone]} flex flex-col p-4 sm:p-5 rounded-xl border transition-colors {FOCUS}">'
            f'<span class="flex items-start justify-between gap-3"><span class="tint-chip inline-flex items-center justify-center w-10 h-10 rounded-lg">{ic(icon)}</span>{bars}</span>'
            f'<span class="mt-4 font-display {"text-2xl leading-8" if len(str(value)) > 6 else "text-[28px] leading-9 sm:text-[34px] sm:leading-10"} font-semibold text-ink tnum">{E(value)}</span>'
            f'<span class="text-sm font-medium text-ink">{E(label)}</span>'
            f'<span class="mt-1 inline-flex items-center gap-1 text-xs {DT.get(delta_tone, "text-" + str(delta_tone))}">{arrow}{E(delta)}</span></a>')

DT = {None: 'text-muted', 'tint': 'tint-text'}
KPI_GRID = 'grid gap-3 sm:gap-4 grid-cols-2 lg:grid-cols-[repeat(auto-fit,minmax(190px,1fr))]'

def kpi(tone, label, value, delta, icon, href='#'):
    """KPI on any screen = stat_tile with the delta in the tile's tone. Put kpis in a KPI_GRID wrapper."""
    return stat_tile(tone, label, value, delta, icon, href, None, 'tint')

def panel(title, body, action=None, href=None, sub=None, pad='p-4', dialog=None):
    """Section with its heading outside the card (dashboard style): title + optional subline + 'View all →' link."""
    s = f'<span class="text-xs text-muted">{E(sub)}</span>' if sub else ''
    a = ''
    if action:
        cls = f'inline-flex items-center gap-1.5 min-h-[44px] md:min-h-[32px] text-sm font-bold text-accent-text hover:underline whitespace-nowrap rounded-sm {FOCUS}'
        a = (f'<button type="button" class="{cls}"{act(dialog)}>{E(action)}{ic("arrow-r","w-4 h-4")}</button>' if dialog else
             f'<a href="{href}" class="{cls}">{E(action)}{ic("arrow-r","w-4 h-4")}</a>')
    h = f'<div class="flex flex-wrap items-center gap-x-3 gap-y-1"><h2 class="font-display text-xl leading-7 font-semibold text-ink">{E(title)}</h2>{s}<span class="ml-auto">{a}</span></div>'
    inner = f'<div class="bg-surface border border-line rounded-xl {pad}">{body}</div>' if pad else body
    return f'<section class="flex flex-col gap-3 min-w-0">{h}{inner}</section>'

def action_tile(tone, icon, label, sub=None, href=None, dialog=None, arrow=True):
    """Tinted shortcut tile (AI shortcuts, quick actions). A link, or a button that opens a dialog."""
    s = f'<span class="block text-xs text-muted">{E(sub)}</span>' if sub else ''
    inner = (f'<span class="tint-chip inline-flex items-center justify-center w-11 h-11 rounded-lg shrink-0">{ic(icon)}</span>'
             f'<span class="flex-1 min-w-0"><span class="block text-sm font-bold text-ink">{E(label)}</span>{s}</span>'
             + (f'<span class="text-muted">{ic("arrow-r","w-4 h-4")}</span>' if arrow else ''))
    cls = f'tile tint-{TINT[tone]} flex items-center gap-3 w-full p-4 min-h-[72px] rounded-xl border text-left transition-colors {FOCUS}'
    if dialog:
        return f'<button type="button" class="{cls}"{act(dialog)}>{inner}</button>'
    return f'<a href="{href}" class="{cls}">{inner}</a>'

def matter_card(client, mtype, mid, stage, tone, hearing, lead, href='#matter'):
    """Recent matter card (concept walkthrough): status badge, client, matter type, ID, client, next hearing, lead counsel + open."""
    meta = ''.join(f'<li class="flex items-start gap-2.5">{ic(i,"w-4 h-4 mt-0.5")}<span>{t}</span></li>' for i, t in [
        ('briefcase', f'<span class="tnum">{E(mid)}</span>'), ('users', E(client)),
        ('calendar', f'Next hearing<span class="block text-ink tnum">{E(hearing)}</span>')])
    return (f'<article class="flex flex-col gap-4 p-5 rounded-xl bg-surface border border-line hover:border-line-strong transition-colors">'
            f'<span class="self-end">{badge(stage, tone, False)}</span>'
            f'<div class="-mt-2"><h3 class="text-[15px] leading-6 font-bold text-ink"><a href="{href}" class="inline-flex items-center min-h-[44px] -my-2.5 hover:underline rounded-sm {FOCUS}">{E(client)}</a></h3>'
            f'<p class="text-[13px] text-muted">{E(mtype)}</p></div>'
            f'<ul class="flex flex-col gap-2.5 text-[13px] text-muted">{meta}</ul>'
            f'<div class="mt-auto flex items-center gap-3 pt-4 border-t border-line">{person(lead[0], lead[1], "Lead Counsel")}'
            f'<a href="{href}" aria-label="Open matter: {E(mtype)}, {E(client)}" class="ml-auto inline-flex items-center justify-center w-10 h-10 rounded-full border border-line-strong text-muted hover:text-ink hover:bg-raised {FOCUS}">{ic("chev-r","w-4 h-4")}</a></div></article>')

def table(cols, rows, minw='720px'):
    """cols: list of (label, class). rows: list of lists of html strings (escaped by caller)."""
    th = ''.join(f'<th scope="col" class="px-4 py-2.5 text-left text-xs font-bold uppercase tracking-wide text-muted whitespace-nowrap {c}">{E(l)}</th>' for l, c in cols)
    tr = ''.join('<tr class="border-b border-line last:border-0 hover:bg-raised has-[[data-panel]:checked]:bg-accent-subtle">' +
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
    return (f'<div class="flex flex-wrap items-end justify-between gap-4"><div><h1 class="font-display text-[30px] leading-9 font-semibold text-ink">{E(title)}</h1>{s}</div>'
            f'<div class="flex flex-wrap items-center gap-2">{actions}</div></div>')

def tabs(items, active=0):
    """items: list of (label, href). Linked tabs = separate screens (deep links)."""
    out = ''.join(f'<a href="{h}" class="shrink-0 pb-3 -mb-px border-b-2 text-sm whitespace-nowrap {"border-accent text-accent-text font-bold" if i==active else "border-transparent text-muted hover:text-ink font-medium"}" {"aria-current=page" if i==active else ""}>{E(t)}</a>' for i, (t, h) in enumerate(items))
    return f'<nav aria-label="Sections" class="scroll"><div class="flex w-max min-w-full gap-7 border-b border-line">{out}</div></nav>'

def pills(items, active=0, touch=False):
    """touch=True: 44 px tall on phones (client portal), 32 px from md up."""
    h = 'h-11 md:h-8' if touch else 'h-8'
    out = ''.join(f'<button type="button" class="{h} px-3 rounded-sm text-sm whitespace-nowrap {"bg-accent-subtle text-accent-text font-bold" if i==active else "text-muted hover:text-ink font-medium"}" aria-pressed="{"true" if i==active else "false"}">{E(t)}</button>' for i, t in enumerate(items))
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
    return f'<div class="flex flex-col gap-1.5"><label for="{fid}" class="text-xs font-bold text-muted flex flex-wrap items-center gap-x-2 gap-y-1">{E(label)}{aib}</label>{ctl}{h}</div>'

def checks(legend, opts, checked=(), name=None, locked=(), hint=None, cols=2):
    """Labelled checkbox group (fieldset + legend). locked: always-on options, shown checked and disabled."""
    nm = name or 'ck-' + ''.join(ch for ch in legend.lower() if ch.isalnum())
    h = f'<p class="text-xs text-muted">{E(hint)}</p>' if hint else ''
    box = lambda o: (f'<label class="inline-flex items-center gap-2 min-h-[44px] sm:min-h-[36px] text-sm {"text-muted" if o in locked else "text-ink"}">'
                     f'<input type="checkbox" name="{nm}" value="{E(o)}" class="w-4 h-4 accent-[var(--accent)]" {"checked" if o in checked or o in locked else ""} {"disabled" if o in locked else ""}>'
                     f'{E(o)}{" <span class=\"text-xs\">(always)</span>" if o in locked else ""}</label>')
    return (f'<fieldset class="flex flex-col gap-1.5 min-w-0"><legend class="text-xs font-bold text-muted mb-1.5">{E(legend)}</legend>'
            f'<div class="grid gap-x-4 {"sm:grid-cols-2" if cols == 2 else "sm:grid-cols-3"}">' + ''.join(box(o) for o in opts) + f'</div>{h}</fieldset>')

def chip_checks(legend, opts, checked=(), name=None, hint=None):
    """Multi-select toggle chips (fieldset of checkboxes). Wraps on small screens; 44 px targets on touch, 36 px from md."""
    nm = name or 'cc-' + ''.join(ch for ch in legend.lower() if ch.isalnum())
    h = f'<p class="text-xs text-muted">{E(hint)}</p>' if hint else ''
    chip = lambda o: (f'<label class="inline-flex items-center gap-1.5 min-h-[44px] md:min-h-[36px] px-3.5 rounded-full border border-line bg-raised text-sm font-medium text-ink cursor-pointer select-none transition-colors '
                      f'hover:bg-hover has-[:checked]:bg-accent-subtle has-[:checked]:border-accent has-[:checked]:text-accent-text has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-accent">'
                      f'<input type="checkbox" name="{nm}" value="{E(o)}" class="peer sr-only" {"checked" if o in checked else ""}>'
                      f'<span class="hidden peer-checked:inline-flex" aria-hidden="true">{ic("check","w-3.5 h-3.5")}</span>{E(o)}</label>')
    return (f'<fieldset class="flex flex-col gap-1.5 min-w-0"><legend class="text-xs font-bold text-muted mb-1.5">{E(legend)}</legend>'
            f'<div class="flex flex-wrap gap-2">' + ''.join(chip(o) for o in opts) + f'</div>{h}</fieldset>')

def expand_card(head, body, open_=False, label='Show matter summary'):
    """Card that expands in place (<details>). head: always-visible row; body: revealed content. Keyboard and screen-reader native."""
    return (f'<details class="group bg-surface border border-line rounded-lg"{" open" if open_ else ""}>'
            f'<summary class="list-none [&::-webkit-details-marker]:hidden cursor-pointer rounded-lg p-5 {FOCUS}">'
            f'<div class="flex flex-wrap items-center gap-4">{head}'
            f'<span class="inline-flex items-center gap-1 min-h-[44px] md:min-h-[32px] text-xs font-bold text-accent-text whitespace-nowrap">'
            f'<span class="group-open:hidden">{E(label)}</span><span class="hidden group-open:inline">Hide summary</span>'
            f'<span class="transition-transform group-open:rotate-180">{ic("chev-d","w-4 h-4")}</span></span></div></summary>'
            f'<div class="px-5 pb-5 pt-4 border-t border-line">{body}</div></details>')

# Matter setup master data (sample). Shared by Settings → Matter setup and its practice-area dialogs.
MATTER_TYPE_LIB = ['Litigation', 'Advisory', 'Transaction', 'Recovery suit', 'Compliance', 'Licensing']
MANDATORY_FIELDS = ['Owner', 'Forum / court', 'Confidentiality', 'Claim amount', 'Authority', 'Due date', 'Jurisdiction', 'Opposing party']
ALWAYS_MANDATORY = ('Owner', 'Confidentiality')   # BRD: accountable owner; FAQ Q39 (confirmed): confidentiality always mandatory
CORE_REQUIRED = 'Client, matter title, matter type, practice area and priority'   # always required on every matter

def required_fields(area):
    """Mandatory fields for a practice area: the always-on ones first, then the area's own (Settings → Matter setup)."""
    m = next(m for _, a, _, m in PRACTICE_AREAS if a == area)
    return list(ALWAYS_MANDATORY) + [f for f in MANDATORY_FIELDS if f in m and f not in ALWAYS_MANDATORY]
PRACTICE_AREAS = [  # slug, name, matter types, mandatory fields
    ('corporate', 'Corporate', ['Litigation', 'Advisory', 'Transaction'], ['Owner', 'Forum / court', 'Confidentiality']),
    ('banking', 'Banking', ['Recovery suit', 'Advisory'], ['Owner', 'Forum / court', 'Claim amount']),
    ('employment', 'Employment', ['Litigation', 'Advisory'], ['Owner', 'Forum / court']),
    ('commercial', 'Commercial', ['Advisory', 'Transaction', 'Litigation'], ['Owner', 'Confidentiality']),
    ('property', 'Property', ['Litigation', 'Transaction'], ['Owner', 'Forum / court', 'Jurisdiction']),
    ('regulatory', 'Regulatory', ['Compliance', 'Licensing'], ['Owner', 'Authority', 'Due date']),
    ('tax', 'Tax', ['Litigation', 'Advisory'], ['Owner', 'Authority', 'Due date'])]
PRACTICE_NAMES = [a for _, a, _, _ in PRACTICE_AREAS]
MATTER_TYPES = [t for t in MATTER_TYPE_LIB if any(t in ts for _, _, ts, _ in PRACTICE_AREAS)]   # what New intake offers

def areas_for(mtype, first=None):
    """Practice areas that offer this matter type (Settings → Matter setup); `first` is put at the top (the selected one)."""
    xs = [a for _, a, ts, _ in PRACTICE_AREAS if mtype in ts]
    return ([first] if first in xs else []) + [a for a in xs if a != first]

def put_first(x, xs):
    """xs with x moved to the top, so it is the selected option of a <select>."""
    return [x] + [y for y in xs if y != x]

# Sample contact persons of Meghna Agro (client profile + Edit client form)
CLIENT_PEOPLE = [('Mahbub Kabir','+880 1711 000 412'),('Nusrat Rahman','+880 1819 220 145')]

NAV = [('Workspace',[('home','Dashboard','dashboard'),('inbox','Intake','intake-queue'),('briefcase','Matters','matters'),('check','Tasks','tasks'),('users','Clients','clients'),('calendar','Calendar','calendar'),('file','Documents','documents'),('book','Archive','knowledge')]),
       ('Operations',[('shield','Compliance','compliance'),('user','Team & Capacity','team'),('chart','Reports','reports')])]
BOTTOM = [('settings','Settings','branding'),('help','Help & Support','help')]

def _navlink(icon, label, target, active):
    on = label == active
    cls = 'bg-side-active text-side-active-ink font-bold' if on else 'text-side-ink hover:bg-white/5 font-medium'
    return f'<a href="#{target}" class="flex items-center gap-3 h-10 px-3 rounded-md text-sm {cls}" {"aria-current=page" if on else ""}>{ic(icon)}<span>{E(label)}</span></a>'

def brand_block():
    return ('<div class="flex items-center gap-3 px-1"><span class="inline-flex items-center justify-center w-10 h-10 rounded-md border border-accent text-accent bg-side-active" data-firm-logo>'
            + ic('scale') + '</span><span><span class="block font-display text-xl leading-6 font-semibold text-white" data-firm-name>Your Firm</span>'
            '<span class="block text-xs text-side-muted" data-firm-tagline>Legal Operations Platform</span></span></div>')

def sidebar(active):
    groups = ''.join(f'<div><p class="px-3 mb-1 text-xs font-bold uppercase tracking-wider text-side-muted">{g}</p><div class="flex flex-col gap-0.5">' +
                     ''.join(_navlink(i, l, t, active) for i, l, t in items) + '</div></div>' for g, items in NAV)
    bottom = ''.join(_navlink(i, l, t, active) for i, l, t in BOTTOM)
    return (f'<aside class="hidden lg:flex flex-col gap-6 w-[248px] shrink-0 bg-side border-r border-side-line px-4 py-5 sticky top-0 h-screen overflow-y-auto">'
            f'{brand_block()}<nav aria-label="Main" class="flex flex-col gap-5">{groups}</nav><div class="mt-auto flex flex-col gap-0.5">{bottom}</div></aside>')

def nav_drawer(id_, brand, nav, footer='', label='Main'):
    """Below 1024 px: a top bar with a hamburger that opens the navigation as a left drawer (native <dialog>:
    focus is trapped, Escape and the backdrop close it, focus returns to the hamburger). nav/footer: link html."""
    return (f'<div class="lg:hidden sticky top-0 z-30 flex items-center gap-3 px-4 h-16 bg-side border-b border-side-line">'
            f'<button type="button" class="inline-flex items-center justify-center w-11 h-11 -ml-1.5 rounded-md text-side-ink hover:bg-white/5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent" '
            f'aria-label="Open menu" aria-controls="{id_}" data-dialog="{id_}" aria-haspopup="dialog">{ic("menu","w-6 h-6")}</button>{brand}</div>'
            f'<dialog id="{id_}" data-drawer aria-label="{E(label)} menu" class="drawer lg:hidden m-0 p-0 h-dvh max-h-none w-[min(320px,85vw)] max-w-none bg-side text-side-ink border-r border-side-line shadow-2xl backdrop:bg-black/60">'
            f'<div class="flex flex-col gap-6 h-full px-4 py-4 overflow-y-auto"><div class="flex items-center gap-2">{brand}'
            f'<button type="button" data-close autofocus aria-label="Close menu" class="ml-auto inline-flex items-center justify-center w-11 h-11 shrink-0 rounded-md text-side-ink hover:bg-white/5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent">{ic("x")}</button></div>'
            f'<nav aria-label="{E(label)}" class="flex flex-col gap-5">{nav}</nav>'
            + (f'<div class="mt-auto flex flex-col gap-0.5 pt-4 border-t border-side-line">{footer}</div>' if footer else '') + '</div></dialog>')

def drawer_links(html):
    """Drawer links: 44 px tall, and they close the drawer (also when the link is the current page)."""
    return html.replace('flex items-center gap-3 h-10 px-3', 'flex items-center gap-3 h-11 px-3').replace('<a href=', '<a data-close href=')

def mobilenav(sid, active):
    groups = ''.join(f'<div><p class="px-3 mb-1 text-xs font-bold uppercase tracking-wider text-side-muted">{g}</p><div class="flex flex-col gap-0.5">' +
                     ''.join(_navlink(i, l, t, active) for i, l, t in items) + '</div></div>' for g, items in NAV)
    bottom = ''.join(_navlink(i, l, t, active) for i, l, t in BOTTOM)
    return nav_drawer(f'nav-{sid}', brand_block(), drawer_links(groups), drawer_links(bottom))

def topbar(crumb, user=('RK','Rahman Kabir','Managing Partner')):
    return ('<header class="flex flex-wrap items-center gap-3 md:gap-4 px-4 md:px-8 py-4 border-b border-line bg-canvas">'
            f'<p class="text-sm text-muted flex-1 min-w-[140px]">{crumb}</p>'
            '<form role="search" data-search class="relative w-full sm:w-80 order-last sm:order-none"><label><span class="sr-only">Search clients, matters, documents</span>'
            f'<span class="absolute left-3 top-1/2 -translate-y-1/2 text-muted">{ic("search","w-4 h-4")}</span>'
            '<input type="search" name="q" placeholder="Search clients, matters, documents…" class="h-10 w-full rounded-md bg-surface border border-line pl-9 pr-12 text-sm text-ink placeholder:text-muted"></label>'
            '<kbd class="absolute right-3 top-1/2 -translate-y-1/2 text-xs text-muted border border-line rounded px-1.5" aria-hidden="true">⌘K</kbd></form>'
            + iconbtn('bell','Notifications, 3 unread',True,href='#notifications') + btn('New intake','primary','md','plus','#intake-start') +
            f'<button type="button" class="hidden md:inline-flex rounded-md px-1 hover:bg-surface" aria-label="Account menu: {E(user[1])}"{act("dlg-account")}>{person(user[0],user[1],user[2])}</button></header>')

def shell(sid, active, crumb, content, user=None):
    tb = topbar(crumb, user) if user else topbar(crumb)
    return (f'<section class="screen" id="screen-{sid}" data-screen="{sid}" hidden><div class="lg:flex min-h-screen">{sidebar(active)}'
            f'<div class="flex-1 min-w-0 flex flex-col">{mobilenav(sid, active)}{tb}<main class="flex-1 px-4 md:px-8 pt-6 pb-24 flex flex-col gap-6 max-w-[1320px] w-full">{content}</main></div></div></section>')

# ---------- Added: flow-completion helpers ----------
def stepper(steps):
    """steps: list of (label, state, note, href, sub). state: done | now | ''. Done steps with an href link back.
    note: accent text on the current step, a muted description on the others.
    sub: optional badge html shown on the current step (a temporary status such as On hold inside Active)."""
    out = []
    for i, st in enumerate(steps):
        label, state, note = st[:3]; href = st[3] if len(st) > 3 else None; sub = st[4] if len(st) > 4 else ''
        if state == 'done':
            dot = f'<span class="w-7 h-7 rounded-full bg-accent text-accent-on inline-flex items-center justify-center shrink-0">{ic("check","w-4 h-4")}</span>'
        elif state == 'now':
            dot = f'<span class="w-7 h-7 rounded-full bg-accent-subtle border border-accent text-accent-text text-xs font-bold inline-flex items-center justify-center shrink-0">{i+1}</span>'
        else:
            dot = f'<span class="w-7 h-7 rounded-full bg-raised border border-line-strong text-muted text-xs font-bold inline-flex items-center justify-center shrink-0">{i+1}</span>'
        n = f'<span class="block text-xs {"text-accent-text" if state == "now" else "text-muted"}">{note}</span>' if note else ''
        if sub and state == 'now':
            n += f'<span class="mt-1 block">{sub}</span>'
        lab = f'<span class="block text-sm {"font-bold text-ink" if state else "text-muted"}">{label}</span>'
        if href and state == 'done':
            lab = f'<a href="{href}" class="flex items-center min-h-[24px] text-sm font-bold text-ink hover:underline">{label}<span class="sr-only"> (completed, go back)</span></a>'
        line = f'<span class="hidden md:block flex-1 h-0.5 {"bg-accent" if state=="done" else "bg-line-strong"}" aria-hidden="true"></span>' if i < len(steps)-1 else ''
        out.append(f'<li class="flex items-center gap-2.5 flex-1 min-w-[140px]" {"aria-current=step" if state=="now" else ""}>{dot}<span>{lab}{n}</span>{line}</li>')
    return f'<ol class="bg-surface border border-line rounded-lg px-5 py-4 flex flex-wrap gap-3">{"".join(out)}</ol>'

def filt(label, opts, id_=None):
    """Filter chip = a real, labelled <select> (no inert dropdown buttons)."""
    fid = id_ or 'flt-' + ''.join(ch for ch in label.lower() if ch.isalnum())
    o = ''.join(f'<option>{E(x)}</option>' for x in opts)
    return (f'<label class="relative inline-flex items-center"><span class="sr-only">{E(label)}</span>'
            f'<select id="{fid}" class="h-8 pl-3 pr-8 rounded-md bg-raised border border-line-strong text-[13px] font-bold text-ink appearance-none cursor-pointer hover:bg-hover">{o}</select>'
            f'<span class="pointer-events-none absolute right-2 text-muted">{ic("chev-d","w-4 h-4")}</span></label>')

def tabpanels(name, items, active=0):
    """In-page tabs (role=tablist). items: list of (label, html)."""
    tl = ''.join(f'<button type="button" role="tab" id="tab-{name}-{i}" aria-controls="tp-{name}-{i}" aria-selected="{"true" if i==active else "false"}" tabindex="{0 if i==active else -1}" data-tab '
                 f'class="shrink-0 pb-3 -mb-px border-b-2 text-sm whitespace-nowrap aria-selected:border-accent aria-selected:text-accent-text aria-selected:font-bold border-transparent text-muted hover:text-ink font-medium">{E(t)}</button>' for i, (t, _) in enumerate(items))
    ps = ''.join(f'<div role="tabpanel" id="tp-{name}-{i}" aria-labelledby="tab-{name}-{i}" {"" if i==active else "hidden"} class="flex flex-col gap-6">{h}</div>' for i, (_, h) in enumerate(items))
    return f'<div class="flex flex-col gap-6"><div class="scroll"><div role="tablist" aria-label="Sections" class="flex w-max min-w-full gap-7 border-b border-line">{tl}</div></div>{ps}</div>'

def modal(id_, title, body, actions='', sub=None, wide=False, dismiss='Cancel'):
    """Native <dialog>: Escape closes, focus returns to the opener (handled in build.py script)."""
    s_ = f'<p class="mt-1 text-[13px] text-muted">{E(sub)}</p>' if sub else ''
    w = 'w-[min(760px,calc(100vw-32px))]' if wide else 'w-[min(560px,calc(100vw-32px))]'
    return (f'<dialog id="{id_}" aria-labelledby="{id_}-t" class="{w} max-h-[calc(100dvh-32px)] p-0 rounded-lg bg-surface text-ink border border-line-strong shadow-2xl backdrop:bg-black/60">'
            f'<div class="flex items-start gap-3 px-5 pt-5"><div class="flex-1"><h2 id="{id_}-t" class="font-display text-[22px] leading-7 font-semibold text-ink">{E(title)}</h2>{s_}</div>'
            f'<button type="button" data-close aria-label="Close" class="w-10 h-10 -mr-2 -mt-1 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("x","w-4 h-4")}</button></div>'
            f'<div class="px-5 py-4 flex flex-col gap-4">{body}</div>'
            f'<div class="flex flex-wrap justify-end gap-2 px-5 pb-5">{btn(dismiss,"secondary",close=True)}{actions}</div></dialog>')

def note(text, tone='warn', icon='alert'):
    return f'<div role="note" class="flex gap-3 items-start p-4 rounded-md bg-{tone}-bg text-{tone} text-sm">{ic(icon)}<span>{text}</span></div>'

def overline(t):
    return f'<p class="text-xs font-bold uppercase tracking-wider text-muted">{E(t)}</p>'

def dl(pairs, w='110px'):
    return f'<dl class="grid grid-cols-[{w}_1fr] gap-y-1.5 text-[13px]">' + ''.join(f'<dt class="text-muted">{E(k)}</dt><dd class="text-ink">{v}</dd>' for k, v in pairs) + '</dl>'

def timeline(items):
    """items: (text, when, dot-class)"""
    return '<ol class="flex flex-col gap-3">' + ''.join(f'<li class="flex gap-3"><span class="mt-1.5 w-2 h-2 rounded-full {c} shrink-0" aria-hidden="true"></span><span><span class="block text-[13px] text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></span></li>' for t, w, c in items) + '</ol>'

def checkrow(text, sub=None, done=False, right=''):
    s_ = f'<span class="block text-xs text-muted">{E(sub)}</span>' if sub else ''
    return (f'<li class="flex items-start gap-3"><input type="checkbox" {"checked" if done else ""} class="mt-0.5 w-4 h-4 accent-[var(--accent)]" aria-label="{E(text)}">'
            f'<span class="flex-1"><span class="block text-sm text-ink">{E(text)}</span>{s_}</span>{right}</li>')

def dropzone(label='Choose files or drag them here', hint='PDF, DOCX, XLSX, JPG, PNG, M4A · up to 50 MB each', id_='f-drop'):
    return (f'<label for="{id_}" class="flex flex-col items-center justify-center gap-2 py-8 px-4 rounded-lg border-2 border-dashed border-line-strong bg-raised text-center cursor-pointer hover:border-accent">'
            f'<span class="text-accent">{ic("upload","w-7 h-7")}</span><span class="text-sm font-bold text-ink">{E(label)}</span><span class="text-xs text-muted">{E(hint)}</span>'
            f'<input type="file" multiple class="sr-only" id="{id_}"></label>')

def richtext(label, id_, html='', hint=None, ph='', minh='min-h-[240px]', show_label=True):
    """Rich-text box: toolbar (bold, italic, underline, lists, clear formatting) + contenteditable area. React: a Tiptap/Lexical editor."""
    tools = [('formatBlock','Heading','heading','h3'),('formatBlock','Normal text','pilcrow','p'),None,('bold','Bold','bold'),('italic','Italic','italic'),('underline','Underline','underline'),None,
             ('insertUnorderedList','Bulleted list','list'),('insertOrderedList','Numbered list','list-ol'),None,('removeFormat','Clear formatting','unformat')]
    tb = ''.join('<span class="hidden sm:block w-px h-6 bg-line mx-1" aria-hidden="true"></span>' if t is None else
                 f'<button type="button" data-rt="{t[0]}"{f' data-rt-arg="{t[3]}"' if len(t) > 3 else ''} aria-label="{t[1]}" title="{t[1]}" class="w-11 h-11 md:w-9 md:h-9 inline-flex items-center justify-center rounded-md text-muted hover:bg-hover hover:text-ink">{ic(t[2],"w-4 h-4")}</button>'
                 for t in tools)
    h = f'<span id="{id_}-hint" class="text-xs text-muted">{E(hint)}</span>' if hint else ''
    return (f'<div class="flex flex-col gap-1.5"><span id="{id_}-label" class="{"text-xs font-bold text-muted" if show_label else "sr-only"}">{E(label)}</span>'
            f'<div class="rounded-md bg-raised border border-line focus-within:border-accent">'
            f'<div role="toolbar" aria-label="{E(label)} formatting" aria-controls="{id_}" class="flex flex-wrap items-center sm:gap-0.5 p-1 border-b border-line">{tb}</div>'
            f'<div id="{id_}" contenteditable="true" role="textbox" aria-multiline="true" aria-labelledby="{id_}-label"{f" aria-describedby={chr(34)}{id_}-hint{chr(34)}" if hint else ""} data-placeholder="{E(ph)}" '
            f'class="{minh} {"max-h-[440px]" if minh == "min-h-[240px]" else "max-h-[75vh]"} overflow-y-auto px-3 py-2 text-sm leading-6 text-ink focus:outline-none empty:before:content-[attr(data-placeholder)] empty:before:text-muted '
            f'[&_ul]:list-disc [&_ul]:pl-5 [&_ol]:list-decimal [&_ol]:pl-5 [&_p+p]:mt-2 [&_h3]:mt-5 [&_h3]:mb-1.5 [&_h3:first-child]:mt-0 [&_h3]:text-[15px] [&_h3]:font-bold [&_h3]:text-ink [&_ul+h3]:mt-5">{html}</div></div>{h}</div>')

# ---- Screen states (DESIGN_GUIDE 5.2) ----
def state_empty(title, text, action=''):
    return (f'<div class="flex flex-col items-center text-center gap-3 py-12 px-6 rounded-lg border border-dashed border-line-strong">'
            f'<span class="w-12 h-12 rounded-full bg-raised inline-flex items-center justify-center text-muted">{ic("inbox")}</span>'
            f'<p class="text-base font-bold text-ink">{E(title)}</p><p class="text-sm text-muted max-w-sm">{E(text)}</p>{action}</div>')

def state_error(title, text, actions=''):
    return (f'<div role="alert" class="flex flex-col sm:flex-row gap-4 items-start p-5 rounded-lg bg-bad-bg border border-bad">'
            f'<span class="text-bad">{ic("alert")}</span><div class="flex-1"><p class="text-sm font-bold text-ink">{E(title)}</p><p class="mt-1 text-sm text-muted">{E(text)}</p>'
            f'<div class="mt-3 flex flex-wrap gap-2">{actions}</div></div></div>')

def state_loading(rows=4):
    r = ''.join('<div class="flex items-center gap-4"><span class="w-8 h-8 rounded-full bg-raised"></span><span class="flex-1 h-3 rounded bg-raised"></span><span class="w-20 h-3 rounded bg-raised"></span><span class="w-16 h-5 rounded-full bg-raised"></span></div>' for _ in range(rows))
    return f'<div class="flex flex-col gap-4 motion-safe:animate-pulse" aria-busy="true" aria-label="Loading"><span class="sr-only">Loading…</span>{r}</div>'

def state_denied(back='#dashboard'):
    return (f'<div class="flex flex-col items-center text-center gap-3 py-12 px-6">'
            f'<span class="w-12 h-12 rounded-full bg-raised inline-flex items-center justify-center text-muted">{ic("lock")}</span>'
            '<p class="text-base font-bold text-ink">You don’t have access to this record</p>'
            '<p class="text-sm text-muted max-w-sm">It may be restricted or outside your assigned matters. Ask the matter lead or a firm administrator if you need access.</p>'
            f'<div class="flex flex-wrap justify-center gap-2">{btn("Go back","secondary","md","chev-l",back)}{btn("Request access","primary","md","key",dialog="dlg-access")}</div></div>')

def state_working(title, text, href=None):
    v = btn('View result','secondary','sm','arrow-r',href) if href else ''
    return (f'<div role="status" class="flex flex-wrap items-center gap-4 p-4 rounded-lg bg-ai-bg border border-ai">'
            f'<span class="w-9 h-9 rounded-full border-2 border-ai border-t-transparent motion-safe:animate-spin shrink-0" aria-hidden="true"></span>'
            f'<span class="flex-1 min-w-[200px]"><span class="block text-sm font-bold text-ink">{E(title)}</span><span class="block text-xs text-muted">{E(text)}</span></span>{v}</div>')

# ---- Settings side nav (shared by all settings screens) ----
# Settings are grouped: a group row (Firm / Work / System) and the active group's pages underneath.
SETTINGS_GROUPS = [
    ('Firm', 'building', 'Who you are and who can sign in', [('Firm branding','branding'),('Users and roles','users'),('Security and sign-in','settings-security')]),
    ('Work', 'briefcase', 'How matters and deadlines run', [('Matter setup','settings-matters'),('Checklists and templates','settings-templates'),('Alert rules','settings-alerts'),('Capacity','settings-capacity')]),
    ('System', 'settings', 'Connections, records and billing', [('Notifications and portal','settings-notifications'),('Integrations','settings-integrations'),('Data retention','settings-retention'),('Audit log','settings-audit'),('Subscription','settings-subscription')]),
]
SETTINGS = [p for *_, pages in SETTINGS_GROUPS for p in pages]

def settings_group(active):
    return next(g for g in SETTINGS_GROUPS if any(t == active for _, t in g[3]))

def settings_nav(active):
    """Two-level settings navigation: group buttons, then the active group's pages as tabs. Items never shrink; rows scroll on narrow screens."""
    grp = settings_group(active)
    groups = ('<nav aria-label="Settings groups" class="scroll"><div class="flex w-max gap-2">' + ''.join(
        f'<a href="#{pages[0][1]}" {"aria-current=true" if g == grp[0] else ""} class="shrink-0 inline-flex items-center gap-2 min-h-[44px] px-4 rounded-md border text-sm whitespace-nowrap focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent '
        f'{"border-accent bg-accent-subtle text-accent-text font-bold" if g == grp[0] else "border-line bg-surface text-muted hover:text-ink hover:border-line-strong"}">{ic(i,"w-4 h-4")}<span>{g}</span>'
        f'<span class="hidden md:inline text-xs font-normal {"text-accent-text" if g == grp[0] else "text-muted"}">· {E(d)}</span></a>' for g, i, d, pages in SETTINGS_GROUPS) + '</div></nav>')
    pages = (f'<nav aria-label="{grp[0]} settings" class="scroll"><div class="flex w-max min-w-full gap-6 border-b border-line">' + ''.join(
        f'<a href="#{t}" class="shrink-0 pb-3 -mb-px min-h-[44px] inline-flex items-end border-b-2 text-sm whitespace-nowrap focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent rounded-t-sm '
        f'{"border-accent text-accent-text font-bold" if t==active else "border-transparent text-muted hover:text-ink font-medium"}" {"aria-current=page" if t==active else ""}>{E(l)}</a>' for l, t in grp[3]) + '</div></nav>')
    return f'<div class="flex flex-col gap-3">{groups}{pages}</div>'

def settings_page(sid, title, sub, content, crumb, actions=''):
    body = page_head('Settings', 'Only firm administrators can change these settings, and every change is audited.') + \
           f'{settings_nav(sid)}<div class="flex flex-col gap-6 min-w-0">' + \
           f'<div class="flex flex-wrap items-end justify-between gap-3"><div><h2 class="font-display text-[22px] leading-7 font-semibold text-ink">{E(title)}</h2><p class="mt-1 text-sm text-muted">{E(sub)}</p></div><div class="flex flex-wrap gap-2">{actions}</div></div>{content}</div>'
    return shell(sid, 'Settings', f'Settings &nbsp;/&nbsp; {settings_group(sid)[0]} &nbsp;/&nbsp; {crumb}', body)

def linkcard(icon, title, text, href=None, dialog=None, tone='text-accent'):
    inner = (f'<span class="{tone}">{ic(icon)}</span><span class="flex-1"><span class="block text-sm font-bold text-ink">{E(title)}</span><span class="block text-xs text-muted">{E(text)}</span></span>'
             f'<span class="text-muted">{ic("arrow-r","w-4 h-4")}</span>')
    cls = 'flex items-start gap-3 p-4 rounded-lg bg-surface border border-line hover:border-line-strong text-left w-full'
    if dialog:
        return f'<button type="button" class="{cls}"{act(dialog)}>{inner}</button>'
    return f'<a href="{href}" class="{cls}">{inner}</a>'

# ---------- Vendor (platform operator) ----------
VENDOR = 'Miaki'                       # the platform vendor; appears only in the vendor console and in firm-side support/subscription
VENDOR_PHONE = '+880 96XX-XXXXXX'      # sample support hotline
SLA = [('P1 · Critical','Platform down or data at risk','1 hour · 24/7 by phone','bad'),('P2 · High','A module is unusable for many users','4 business hours','warn'),
       ('P3 · Normal','Something is wrong for some users','1 business day','info'),('P4 · Low','Question or request','3 business days','neutral')]

def miaki_logo(cls='w-[116px] h-9'):
    """Miaki wordmark (white text + red mark). Only on dark surfaces. Image is inlined once per page by build.py."""
    return f'<span role="img" aria-label="{VENDOR}" class="miaki-logo inline-block shrink-0 {cls}"></span>'

def no_firm_data(text=None):
    return note(text or f'{VENDOR} cannot see this firm’s matters, clients, documents or messages. Only account, billing, usage totals and support conversations are shown.', 'info', 'lock')
