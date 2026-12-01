from kit import *

# ---------------- Calendar ----------------
# Event types: tone classes, icon and a text label (never colour alone).
EV = {'hearing':('bg-accent-subtle border-accent','text-accent-text','briefcase','Hearing'),'deadline':('bg-bad-bg border-bad','text-bad','clock','Filing deadline'),
      'meeting':('bg-info-bg border-info','text-info','users','Meeting'),'compliance':('bg-ok-bg border-ok','text-ok','shield','Compliance date'),
      'leave':('bg-raised border-line-strong','text-muted','calendar','Leave')}

# Sample week 30 Nov – 6 Dec 2026 (today = Tue 1 Dec). All times Asia/Dhaka.
CAL_DAYS = [('Mon','30 Nov'),('Tue','1 Dec'),('Wed','2 Dec'),('Thu','3 Dec'),('Fri','4 Dec'),('Sat','5 Dec'),('Sun','6 Dec')]
TODAY = '1 Dec'
CAL = [  # id, day, kind, start, end, title, linked (label, href), place, participants, client visibility, prep (done, total) or None
 dict(id='e1', day='30 Nov', kind='meeting', t='10:00', e='11:00', title='Quarterly review', link=('Client · Meghna Agro','#client'), place='Client office, Tejgaon',
      ppl=[('SR','Sadia Rahman'),('MK','Mahbub Kabir (client)')], vis='Client visible', prep=None),
 dict(id='e2', day='30 Nov', kind='compliance', t='All day', e='', title='RJSC return documents due', link=('Compliance · RJSC annual return','#compliance'), place='—',
      ppl=[('FA','Farhana Akter')], vis='Client visible', prep=None),
 dict(id='e3', day='1 Dec', kind='hearing', t='10:30', e='12:00', title='Interim application', link=('Matter · Employment claim · Rupsha Foods','#matter-hearings'), place='Labour Court, Dhaka · Court 3',
      ppl=[('NJ','Nusrat Jahan'),('MK','Mehnaz Karim')], vis='Client visible', prep=(2, 6)),
 dict(id='e4', day='1 Dec', kind='deadline', t='17:00', e='', title='Reply to show-cause notice', link=('Matter · VAT dispute · BRB Cables','#matter'), place='NBR (file online)',
      ppl=[('RH','Rafiq Hasan')], vis='Internal', prep=None),
 dict(id='e5', day='2 Dec', kind='hearing', t='11:00', e='12:30', title='Loan recovery', link=('Matter · Loan recovery suit · Padma Textiles','#matter-hearings'), place='Artha Rin Adalat, Dhaka',
      ppl=[('RH','Rafiq Hasan')], vis='Client visible', prep=(5, 5)),
 dict(id='e6', day='2 Dec', kind='meeting', t='15:00', e='16:30', title='Witness preparation', link=('Matter · Title suit · Jamuna Holdings','#matter'), place='Firm office · Room 2',
      ppl=[('NJ','Nusrat Jahan'),('TA','Tanvir Ahmed')], vis='Internal', prep=None),
 dict(id='e7', day='3 Dec', kind='hearing', t='09:30', e='11:00', title='Title suit', link=('Matter · Title suit · Jamuna Holdings','#matter-hearings'), place='District Court, Dhaka',
      ppl=[('NJ','Nusrat Jahan')], vis='Client visible', prep=(3, 7)),
 dict(id='e8', day='3 Dec', kind='deadline', t='12:00', e='', title='Board resolution due from client', link=('Matter · Shareholder dispute · Meghna Agro','#matter-tasks'), place='Client portal upload',
      ppl=[('MK','Mehnaz Karim')], vis='Client visible', prep=None),
 dict(id='e9', day='4 Dec', kind='meeting', t='11:00', e='11:45', title='JV term sheet call', link=('Client · Karnaphuli Shipping','#client'), place='Video call',
      ppl=[('TA','Tanvir Ahmed')], vis='Internal', prep=None),
 dict(id='e10', day='4 Dec', kind='leave', t='All day', e='', title='Tanvir Ahmed on leave', link=('Team calendar','#team-calendar'), place='—', ppl=[('TA','Tanvir Ahmed')], vis='Internal', prep=None),
 dict(id='e11', day='6 Dec', kind='compliance', t='All day', e='', title='Fire licence check', link=('Compliance · Fire licence · Padma Textiles','#compliance'), place='—',
      ppl=[('FA','Farhana Akter')], vis='Internal', prep=None),
]
RESTRICTED = {'2 Dec': ('14:00', '15:00')}  # someone's event on a matter the viewer cannot open

def _when(x):
    return 'All day' if x['t'] == 'All day' else (f'{x["t"]}–{x["e"]}' if x['e'] else f'Due {x["t"]}')

def cal_event(x, compact=True):
    """Selectable event: a hidden radio (name=cal-ev) drives the detail panel through data-panel (build.py)."""
    bg, fg, icn, lab = EV[x['kind']]
    vis = f'<span class="text-xs text-muted">{"Client sees it" if x["vis"] == "Client visible" else "Internal"}</span>'
    body = (f'<span class="flex items-center gap-1.5 text-xs font-bold {fg}">{ic(icn,"w-3.5 h-3.5")}{_when(x)}<span class="sr-only"> · {lab}</span></span>'
            f'<span class="block text-[13px] font-bold text-ink leading-snug">{E(x["title"])}</span><span class="block text-xs text-muted leading-snug">{E(x["link"][0].split(" · ",1)[-1])}</span>')
    if not compact:
        body = (f'<span class="w-28 shrink-0 flex items-center gap-1.5 text-xs font-bold {fg}">{ic(icn,"w-4 h-4")}{_when(x)}</span>'
                f'<span class="flex-1 min-w-[180px]"><span class="block text-sm font-bold text-ink">{E(x["title"])}</span><span class="block text-xs text-muted">{E(lab)} · {E(x["link"][0])}</span></span>{vis}')
    shape = 'block border-l-[3px] px-2.5 py-2' if compact else 'flex flex-wrap items-center gap-3 border-l-[3px] px-3 py-3 min-h-[44px]'
    return (f'<label class="{shape} rounded-md {bg} cursor-pointer hover:brightness-110 has-[:checked]:ring-2 has-[:checked]:ring-accent has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-ink">'
            f'<input type="radio" name="cal-ev" value="{x["id"]}" data-panel class="sr-only" {"checked" if x["id"] == "e3" and compact else ""} aria-label="{E(x["title"])}, {E(lab)}, {x["day"]} {_when(x)}">{body}</label>')

def busy_block(t, e):
    return (f'<div class="rounded-md border border-dashed border-line-strong px-2.5 py-2 text-xs text-muted" aria-label="Busy {t} to {e}, restricted matter">'
            f'<span class="flex items-center gap-1.5 font-bold">{ic("lock","w-3.5 h-3.5")}{t}–{e}</span><span class="block">Busy · restricted</span></div>')

def event_panel(x):
    bg, fg, icn, lab = EV[x['kind']]
    day = dict((d, w) for w, d in CAL_DAYS)[x['day']]
    people = ''.join(f'<li>{person(a, n)}</li>' for a, n in x['ppl'])
    prep = ''
    if x['prep']:
        d_, t_ = x['prep']; tone = 'ok' if d_ == t_ else 'warn'
        prep = f'<div class="flex items-center justify-between gap-2"><span class="text-xs font-bold text-muted">Preparation</span>{badge(f"{d_} of {t_} done", tone)}</div>{bar(int(d_*100/t_), "bg-ok" if d_==t_ else "bg-warn")}'
    hearing = x['kind'] == 'hearing'
    if x['kind'] == 'leave':
        acts = f'<p class="text-xs text-muted">Leave comes from the HR calendar and is read-only here.</p>{btn("Open team calendar","secondary","sm","arrow-r","#team-calendar")}'
    else:
        open_lbl = {'Matter':'Open matter','Client':'Open client','Compliance':'Open compliance item'}[x['link'][0].split(' · ')[0]]
        acts = (f'<div class="flex flex-wrap gap-2">{btn(open_lbl,"primary","sm","arrow-r",x["link"][1])}'
                + (btn("Reschedule","secondary","sm","calendar",dialog="dlg-reschedule") + btn("Record outcome","secondary","sm","edit",dialog="dlg-outcome") if hearing
                   else btn("Edit","secondary","sm","edit",dialog="dlg-event-edit") + btn("Cancel event","ghost","sm","x",dialog="dlg-event-cancel")) + '</div>')
    return (f'<section data-panel-of="cal-ev" data-panel-key="{x["id"]}" {"" if x["id"] == "e3" else "hidden"} aria-label="Selected event" class="bg-surface border border-line rounded-lg p-5 flex flex-col gap-4">'
            f'<div class="flex items-start gap-3"><span class="w-10 h-10 rounded-md border-l-[3px] {bg} {fg} inline-flex items-center justify-center shrink-0">{ic(icn)}</span>'
            f'<div class="flex-1 min-w-0"><p class="text-xs font-bold uppercase tracking-wider {fg}">{E(lab)}</p><h2 class="font-display text-xl leading-7 font-semibold text-ink">{E(x["title"])}</h2></div></div>'
            + dl([('When', f'{day} {x["day"]} · {_when(x)}'), ('Where', E(x['place'])), ('Linked to', f'<a href="{x["link"][1]}" class="font-bold text-accent-text hover:underline">{E(x["link"][0])}</a>'),
                  ('Client', vis_badge(x['vis']) + ('<span class="block mt-1 text-xs text-muted">Date, time and place show in the client portal.</span>' if x['vis'] == 'Client visible' else '')),
                  ('Reminders', 'T-7, T-3 and T-1 · participants' if hearing else '1 day before · participants')], '90px')
            + f'<div><p class="mb-2 text-xs font-bold text-muted">Participants</p><ul class="flex flex-col gap-2">{people}</ul></div>' + prep + acts + '</section>')

def calendar():
    by_day = {d: [x for x in CAL if x['day'] == d] for _, d in CAL_DAYS}
    def col(w, d):
        today = d == TODAY
        evs = ''.join(cal_event(x) for x in by_day[d])
        if d in RESTRICTED: evs += busy_block(*RESTRICTED[d])
        head = (f'<div class="pb-2 border-b-2 {"border-accent" if today else "border-line"}"><span class="block text-xs {"text-accent-text font-bold" if today else "text-muted"}">{w}{" · Today" if today else ""}</span>'
                f'<span class="block text-base font-bold {"text-accent-text" if today else "text-ink"}">{d}</span></div>')
        return f'<div class="flex flex-col gap-2 min-w-[140px] {"bg-raised rounded-md p-1.5 -m-1.5" if today else ""}">{head}{evs or "<p class=\"text-xs text-muted py-2\">Nothing scheduled</p>"}</div>'
    week = f'<div class="scroll"><div role="radiogroup" aria-label="Events this week" class="grid grid-cols-7 gap-3" style="min-width:1000px">' + ''.join(col(w, d) for w, d in CAL_DAYS) + '</div></div>'
    agenda = '<div role="radiogroup" aria-label="Events, agenda" class="flex flex-col gap-5">' + ''.join(
        f'<div><h3 class="mb-2 text-sm font-bold {"text-accent-text" if d == TODAY else "text-ink"}">{w} {d}{" · Today" if d == TODAY else ""}</h3><div class="flex flex-col gap-2">'
        + ''.join(cal_event(x, compact=False) for x in by_day[d]) + (busy_block(*RESTRICTED[d]) if d in RESTRICTED else '')
        + ('' if by_day[d] or d in RESTRICTED else '<p class="text-xs text-muted">Nothing scheduled</p>') + '</div></div>' for w, d in CAL_DAYS) + '</div>'
    legend = ''.join(f'<span class="inline-flex items-center gap-1.5 text-xs text-muted"><span class="{v[1]}">{ic(v[2],"w-3.5 h-3.5")}</span>{v[3]}</span>' for v in EV.values()) + \
             f'<span class="inline-flex items-center gap-1.5 text-xs text-muted">{ic("lock","w-3.5 h-3.5")}Busy · restricted</span>'
    nav = (f'<div class="flex flex-wrap items-center gap-2">{btn("Today","secondary","sm",None,toast="Showing this week")}'
           f'<button type="button" aria-label="Previous week" data-toast="Showing 23 – 29 Nov 2026" class="w-10 h-10 rounded-md border border-line inline-flex items-center justify-center text-muted hover:text-ink">{ic("chev-l","w-4 h-4")}</button>'
           f'<button type="button" aria-label="Next week" data-toast="Showing 7 – 13 Dec 2026" class="w-10 h-10 rounded-md border border-line inline-flex items-center justify-center text-muted hover:text-ink">{ic("chev-r","w-4 h-4")}</button>'
           f'<h2 class="font-display text-xl font-semibold text-ink mr-auto">30 Nov – 6 Dec 2026</h2><span class="text-xs text-muted">All times Asia/Dhaka (GMT+6)</span></div>')
    main = (f'<section class="bg-surface border border-line rounded-lg p-4 flex flex-col gap-4">{nav}'
            + tabpanels('cal-view', [('Week', week), ('Agenda', agenda)])
            + f'<div class="flex flex-wrap gap-x-4 gap-y-2 pt-3 border-t border-line">{legend}</div></section>')
    panels = ''.join(event_panel(x) for x in CAL)
    fl = (pills(['My calendar','Team'], 0) + filt('Event type',['All event types','Hearings','Filing deadlines','Meetings','Compliance dates','Leave'],'cal-type')
          + filt('People',['Everyone','Me','Corporate team','Banking team'],'cal-ppl') + filt('Court',['All courts','High Court Division','District Court','Labour Court'],'cal-court'))
    tip = card(None, '<p class="text-xs text-muted">Select an event to see its details here. Events on matters you cannot open show only as “Busy · restricted”, without a title.</p>', pad='p-4')
    body = (page_head('Calendar', 'Hearings, deadlines, meetings, compliance dates and leave in one place. Select an event to see who is involved and what is still to prepare.',
                      btn('Sync with Outlook / Google','secondary','md','refresh',dialog='dlg-sync') + btn('Add event','primary','md','plus',dialog='dlg-event')) +
            f'<div class="flex flex-wrap items-center gap-2">{fl}</div>' +
            f'<div class="grid gap-6 2xl:grid-cols-[1fr_360px] items-start">{main}<div class="flex flex-col gap-4">{panels}{tip}</div></div>')
    return shell('calendar', 'Calendar', 'Calendar', body)

# ---------------- Documents ----------------
DOC_STATUS = {'Scanning':'neutral','Quarantined':'bad','Received':'neutral','Under review':'ai','Revision required':'warn','Verified':'ok','Archived':'neutral'}
DOCS_LIB = [  # sample library; every file keeps its provenance (SRS DATA-007) and checksum (FR-111)
 dict(id='d1', name='Board_resolution_signed.pdf', orig='Board resolution - signed.pdf', matter='Shareholder dispute', client='Meghna Agro', type='Board resolution', ver='v1', status='Received',
      vis='Client visible', by='Mahbub Kabir (client)', src='Client portal', rec='Today 09:12', size='2.1 MB · 4 pages', sha='9f2c…41ad', note='All four directors have signed. The original is with our company secretary.',
      ev=None, hist=[('v1 uploaded by client','Today 09:12 · client portal')]),
 dict(id='d2', name='Sanction_letters_2024.pdf', orig='IMG_2231-2236 (6 photos).pdf', matter='Loan recovery suit', client='Padma Textiles', type='Evidence', ver='v1', status='Received',
      vis='Internal', by='Farid Hossain', src='WhatsApp screenshot (via intake)', rec='Yesterday 16:40', size='3.4 MB · 6 pages', sha='1b07…e9c2', note=None,
      ev=('Documentary evidence','High · proves the loan terms'), hist=[('v1 added from intake INT-2026-0379','Yesterday 16:40 · F. Hossain')]),
 dict(id='d3', name='Scan_0412.pdf', orig='Scan_0412.pdf', matter='Employment claim', client='Rupsha Foods', type='Evidence', ver='v1', status='Scanning',
      vis='Internal', by='Mehnaz Karim', src='Staff upload', rec='Today 10:02', size='8.7 MB', sha='pending', note=None, ev=('Documentary evidence','Not set'), hist=[('v1 uploaded','Today 10:02 · M. Karim')]),
 dict(id='d4', name='Invoice_bundle.zip', orig='Invoice_bundle.zip', matter='Distribution agreement dispute', client='Rahim Agro', type='Correspondence', ver='v1', status='Quarantined',
      vis='Internal', by='Client contact', src='Client portal', rec='28 Nov 18:20', size='12.0 MB', sha='77de…0a13', note=None, ev=None, hist=[('v1 blocked by malware scan','28 Nov 18:21 · system')]),
 dict(id='d5', name='Rental_agreement.pdf', orig='rent agreement v2.pdf', matter='Trade licence renewal', client='Meghna Agro', type='Supporting document', ver='v2', status='Revision required',
      vis='Client visible', by='Mahbub Kabir (client)', src='Client portal', rec='28 Nov 11:05', size='1.2 MB · 3 pages', sha='c4a9…5f70', note=None, ev=None,
      hist=[('v2 uploaded by client','28 Nov · replaces v1'),('v1 marked “Revision required”','27 Nov · signature page missing · F. Akter'),('v1 uploaded by client','25 Nov')]),
 dict(id='d6', name='Payroll_register_Q3.xlsx', orig='Payroll Q3 2026.xlsx', matter='Employment claim', client='Rupsha Foods', type='Evidence', ver='v1', status='Under review',
      vis='Internal', by='Farid Hossain', src='Email (pasted)', rec='27 Nov 14:30', size='240 KB', sha='3e11…b8d4', note=None, ev=('Financial record','Medium · supports wage calculation'), hist=[('v1 attached from pasted email','27 Nov · F. Hossain')]),
 dict(id='d7', name='Witness_statement_2.pdf', orig='WS-2 final.pdf', matter='Land title rectification', client='Jamuna Holdings', type='Witness statement', ver='v1', status='Verified',
      vis='Restricted', by='Nusrat Jahan', src='Staff upload', rec='26 Nov 17:45', size='560 KB · 9 pages', sha='a0f3…62c9', note=None, ev=('Witness statement','High · key witness'), hist=[('v1 verified','26 Nov · N. Jahan'),('v1 uploaded','26 Nov · N. Jahan')]),
 dict(id='d8', name='Old_draft_plaint.docx', orig='Plaint draft (old).docx', matter='Land title rectification', client='Jamuna Holdings', type='Court document', ver='v1', status='Archived',
      vis='Internal', by='Tanvir Ahmed', src='Staff upload', rec='02 Nov 12:10', size='96 KB', sha='5d2b…19fe', note=None, ev=None, hist=[('Archived · uploaded by mistake (duplicate)','20 Nov · T. Ahmed'),('v1 uploaded','02 Nov · T. Ahmed')]),
]
REQUESTED = [('Signed board resolution (March 2026)','Shareholder dispute · Meghna Agro','Mahbub Kabir','03 Dec','Requested','warn'),
             ('Register of members extract','Shareholder dispute · Meghna Agro','Mahbub Kabir','03 Dec','Requested','warn'),
             ('Bank statements 2023–2024','Loan recovery suit · Padma Textiles','Shafiq Hossain','25 Nov','Overdue','bad')]

def doc_row(d):
    icn = 'lock' if d['vis'] == 'Restricted' else 'alert' if d['status'] == 'Quarantined' else 'file'
    name = (f'<button type="button" data-dialog="dlg-doc-{d["id"]}" aria-haspopup="dialog" class="flex items-start gap-2 text-left rounded-sm focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent group">'
            f'<span class="mt-0.5 text-muted">{ic(icn,"w-4 h-4")}</span><span><span class="block text-sm font-medium text-ink group-hover:underline">{E(d["name"])}</span>'
            f'<span class="block text-xs text-muted">{E(d["size"])}</span></span></button>')
    return [name, f'<a href="#matter-docs" class="hover:underline">{t2(d["matter"], d["client"])}</a>', E(d['type']), d['ver'], badge(d['status'], DOC_STATUS[d['status']]),
            vis_badge(d['vis']), t2(d['src'], d['by']), f'<span class="whitespace-nowrap tnum">{E(d["rec"])}</span>']

DOC_COLS = [('Document',''),('Matter',''),('Type',''),('Ver.',''),('Status',''),('Visibility',''),('Source',''),('Received','')]

def doc_dialog(d):
    """Document details popup (opened from the document name in any list)."""
    st = d['status']
    scan = {'Scanning': note('Scanning for malware. Preview and download open when the scan finishes, usually within a minute.', 'info', 'clock'),
            'Quarantined': note('Blocked: this file failed the malware scan. Nobody can open or download it. Ask the sender for a clean copy; the blocked file is kept for the audit.', 'warn', 'alert')}.get(st, '')
    prev = '' if st in ('Scanning','Quarantined') else f'<button type="button" data-dialog="dlg-preview" aria-haspopup="dialog" class="h-48 w-full rounded-md bg-raised border border-line flex flex-col items-center justify-center gap-2 text-muted hover:border-line-strong">{ic("eye","w-7 h-7")}<span class="text-xs">Open preview</span></button>'
    sec = lambda t, h: f'<div><p class="mb-2 text-xs font-bold uppercase tracking-wider text-muted">{t}</p>{h}</div>'
    prov = dl([('Original name', E(d['orig'])), ('Source', E(d['src'])), ('Uploaded by', E(d['by'])), ('Received', E(d['rec'])), ('Size', E(d['size'])), ('Checksum', f'<span class="tnum">SHA-256 {E(d["sha"])}</span>')], '110px')
    ev = sec('Evidence', dl([('Evidence type', E(d['ev'][0])), ('Relevance', E(d['ev'][1]))], '110px') + f'<div class="mt-2">{btn("Edit evidence details","ghost","sm","edit",dialog="dlg-evidence")}</div>') if d['ev'] else ''
    hist = '<ol class="flex flex-col gap-2.5">' + ''.join(f'<li class="flex gap-3"><span class="mt-1.5 w-2 h-2 rounded-full bg-line-strong shrink-0"></span><span><span class="block text-[13px] text-ink">{E(t)}</span><span class="block text-xs text-muted">{E(w)}</span></span></li>' for t, w in d['hist']) + '</ol>'
    restricted = f'<p class="text-xs text-muted inline-flex items-start gap-1.5">{ic("lock","w-3.5 h-3.5 mt-0.5")}You see this because you are on its access list. Others see neither its name nor its content.</p>' if d['vis'] == 'Restricted' else ''
    noteh = f'<p class="text-[13px] text-muted">Client note: “{E(d["note"])}”</p>' if d['note'] else ''
    visrow = '' if st == 'Archived' else f'<div class="flex flex-wrap items-center gap-2 p-3 rounded-md bg-raised"><span class="text-xs font-bold text-muted mr-auto">Visibility</span>{vis_badge(d["vis"])}{btn("Change","secondary","sm","lock",dialog="dlg-visibility")}</div>'
    if st == 'Archived':
        acts = btn('Restore','primary','md','refresh',toast='Document restored · back in the matter’s documents',close=True)
    elif st == 'Quarantined':
        acts = btn('Archive','ghost','md','x',dialog='dlg-doc-archive') + btn('Ask for a clean copy','primary','md','message',dialog='dlg-request')
    elif st == 'Scanning':
        acts = btn('Archive','ghost','md','x',dialog='dlg-doc-archive') + btn('Download','secondary','md','download',attrs='disabled aria-disabled="true"',extra='opacity-60 cursor-not-allowed')
    else:
        acts = btn('Archive','ghost','md','x',dialog='dlg-doc-archive') + btn('Download','secondary','md','download',toast='Download started · recorded in the audit log')
        if st in ('Received','Under review'):
            acts += btn('Request revision','secondary','md','refresh',dialog='dlg-revision') + btn('Verify','primary','md','check',toast='Verified · client sees “Verified” in the portal',close=True)
    body = (f'<div class="flex flex-wrap items-center gap-2">{badge(st, DOC_STATUS[st])}{vis_badge(d["vis"])}<span class="text-xs text-muted">{E(d["type"])} · {d["ver"]}</span></div>' + scan +
            f'<div class="grid gap-5 md:grid-cols-2"><div class="flex flex-col gap-4">{prev}{noteh}{sec("History", hist)}</div>'
            f'<div class="flex flex-col gap-4">{sec("Source", prov)}{ev}{visrow}{restricted}</div></div>'
            '<p class="text-xs text-muted">Verifying, sharing, downloading and archiving are recorded in the audit log.</p>')
    return modal(f'dlg-doc-{d["id"]}', d['name'], body, acts, sub=f'{d["matter"]} · {d["client"]}', wide=True, dismiss='Close')

def doc_dialogs():
    return ''.join(doc_dialog(d) for d in DOCS_LIB)

def documents():
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*x, href='#documents') for x in [
        ('gold','Awaiting verification','9','Client uploads, oldest 3 days','upload'),('blue','Requested from clients','14','5 past due','clock'),
        ('green','Verified this week','37','By 6 reviewers','check'),('red','Blocked by scan','1','Quarantined, nobody can open it','alert')]) + '</div>'
    views = [('await','upload','Awaiting verification','9', [d for d in DOCS_LIB if d['status'] in ('Scanning','Quarantined','Received','Under review','Revision required')]),
             ('all','file','All documents','2,418', [d for d in DOCS_LIB if d['status'] != 'Archived']),
             ('req','clock','Requested from clients','14', None),
             ('restr','lock','Restricted','22', [d for d in DOCS_LIB if d['vis'] == 'Restricted']),
             ('arch','x','Archived','31', [d for d in DOCS_LIB if d['status'] == 'Archived'])]
    nav = view_bar('doc-view', [(key, i, l, n) for key, i, l, n, _ in views], 'await',
                   f'<a href="#settings-templates" class="shrink-0 inline-flex items-center gap-2 min-h-[44px] px-4 rounded-md border border-line bg-surface text-sm whitespace-nowrap text-muted hover:text-ink hover:border-line-strong">{ic("book","w-4 h-4")}<span>Templates</span>{ic("arrow-r","w-3.5 h-3.5")}</a>')
    filters = (f'<div class="flex flex-wrap items-end gap-2 mb-4"><div class="w-full sm:w-64">{field("Search documents","",ph="Name, original name, matter or client",icon="search",id_="q-docs")}</div>'
               + filt('Matter',['All matters','Shareholder dispute','Loan recovery suit','Employment claim'],'dc-m') + filt('Client',['All clients','Meghna Agro','Padma Textiles','Rupsha Foods'],'dc-c')
               + filt('Type',['All types','Evidence','Court document','Witness statement','Correspondence'],'dc-t') + filt('Status',['All statuses'] + list(DOC_STATUS),'dc-s')
               + filt('Visibility',['All visibility'] + VIS_OPTS,'dc-v') + filt('Source',['All sources','Client portal','Staff upload','Email (pasted)','WhatsApp screenshot'],'dc-src') + '</div>')
    def view_panel(key, title, docs):
        if docs is None:
            body = table([('Requested document',''),('Matter',''),('Asked from',''),('Due',''),('Status',''),('','w-24')],
                         [[t1(n), E(m), E(w), f'<span class="tnum">{d}</span>', badge(s, t), btn('Remind','ghost','sm','bell',toast=f'Reminder sent to {w}')] for n, m, w, d, s, t in REQUESTED], '760px')
        else:
            body = table(DOC_COLS, [doc_row(d) for d in docs], '1100px')
            if key == 'restr': body += f'<p class="mt-3 text-xs text-muted inline-flex items-center gap-1.5">{ic("lock","w-3.5 h-3.5")}Only restricted documents whose access list includes you are listed. Others are not shown or counted.</p>'
            if key == 'arch': body += '<p class="mt-3 text-xs text-muted">Archived documents are kept and searchable for the audit, hidden from matter lists and the client portal, and can be restored.</p>'
        return f'<div data-panel-of="doc-view" data-panel-key="{key}" {"" if key == "await" else "hidden"}><h2 class="mb-3 text-base font-bold text-ink">{title}</h2>{body}</div>'
    tbl = (f'<section class="bg-surface border border-line rounded-lg p-4 min-w-0">{filters}' + ''.join(view_panel(key, l, docs) for key, _, l, _, docs in views)
           + '<p class="mt-3 text-xs text-muted">Select a document name to open its details.</p></section>')
    body = (page_head('Documents','Every document across matters, with its source, versions, verification and visibility. Client uploads stay “Received” until someone at the firm verifies them.',
                      btn('Request from client','secondary','md','message',dialog='dlg-request') + btn('Upload','primary','md','upload',dialog='dlg-upload')) + k +
            nav + tbl)
    return shell('documents', 'Documents', 'Documents', body)

def kn_review():
    rows = [[t2(t, k), E(f), person(a, n), f'<span class="tnum whitespace-nowrap">{d}</span>', badge(c, 'neutral', False),
             f'<span class="inline-flex gap-2">{btn("Return","ghost","sm","x",dialog="dlg-kn-reject")}{btn("Review","primary","sm","check",dialog="dlg-kn-approve")}</span>'] for t, k, f, a, n, d, c in [
        ('Opinion: pre-emption rights on share transfers','Legal opinion','MTR-2026-0098 · Supply agreement renewal','TA','T. Ahmed','Today','Firm-wide (proposed)'),
        ('Hearing note: interim relief, Company Bench','Hearing note','MTR-2026-0142 · Shareholder dispute','NJ','N. Jahan','Yesterday','Practice group (proposed)'),
        ('Written arguments (final): loan recovery','Pleading','MTR-2025-0211 · Loan recovery suit','RH','R. Hasan','27 Nov','Restricted (proposed)')]]
    return (note('Only approved items become searchable. Reviewers check tags, confidentiality and that client details are hidden. Who reviews is set by the firm (to be confirmed).', 'info', 'book') +
            card('Waiting for review', table([('Item',''),('From matter',''),('Submitted by',''),('Date',''),('Confidentiality',''),('','w-48')], rows, '980px'), pad='p-4') +
            card(None, '<p class="text-xs text-muted">Approved items keep the retention period of their matter. When a matter’s access or retention changes, its items are re-indexed or removed from search automatically.</p>', pad='p-4'))

def knowledge():
    search = ('<section class="bg-surface border border-line rounded-xl p-6 flex flex-col gap-4">'
              '<h2 class="font-display text-[26px] leading-8 font-semibold text-ink">Find past work before you start from zero</h2>'
              f'<label class="relative block"><span class="sr-only">Search firm knowledge</span><span class="absolute left-4 top-1/2 -translate-y-1/2 text-muted">{ic("search")}</span>'
              '<input type="search" value="share transfer without board consent, private company" class="h-14 w-full rounded-lg bg-raised border border-line-strong pl-12 pr-4 text-base text-ink"></label>'
              '<div class="flex flex-wrap gap-2">' + filt('Practice',['Practice: Corporate','Practice: Any','Banking','Employment']) + filt('Court',['Court: Any','High Court Division','District Court'],'kn-court') + filt('Outcome',['Outcome: Any','Won','Settled','Lost','Withdrawn']) + filt('Year',['Year: 2019–2026','Last 2 years','Any year']) + filt('Type',['Type: All','Matters','Opinions','Hearing notes','Templates']) + filt('Issue',['Issue: Any','Share transfer','Board authority','Loan default','Wrongful termination'],'kn-iss') + filt('Industry',['Industry: Any','Agro-processing','Textiles','Banking','Shipping'],'kn-ind') + filt('Confidentiality',['Confidentiality: Any I may see','Firm-wide','Practice group','Restricted (my access only)'],'kn-conf') + '</div>'
              f'<p class="text-xs text-muted inline-flex items-center gap-1.5">{ic("lock","w-3.5 h-3.5")}Results only include work you are allowed to see. Restricted matters never appear, not even their titles.</p></section>')
    res = [('MTR-2024-0087 · Share transfer dispute','Matter · Corporate · High Court Division · Settled · 2024',['Same issue: transfer without consent','Same court','Articles restriction'],'Strong match','ok','N. Jahan'),
           ('Opinion: transfers to non-members without board consent','Legal opinion · Corporate · 2025',['Same legal question','Cites the transfer provisions'],'Strong match','ok','S. Rahman'),
           ('Hearing note: rectification of register','Hearing note · High Court Division · 2023',['Same remedy sought'],'Partial match','info','R. Hasan'),
           ('Template: notice to company re invalid transfer','Template · v3 · approved',['Reusable drafting'],'Template','accent','Knowledge team')]
    items = ''.join(f'<li class="p-4 rounded-lg bg-surface border {"border-accent" if i==0 else "border-line"} flex flex-col gap-2"><div class="flex flex-wrap items-start gap-2"><button type="button" data-toast="Preview updated" class="flex-1 min-w-[220px] min-h-[24px] text-left text-[15px] font-bold text-ink hover:underline">{t}</button>{badge(m,tn)}</div>'
                    f'<p class="text-xs text-muted">{meta} · {owner}</p><div class="flex flex-wrap gap-1.5">' + ''.join(badge(w,'neutral',False) for w in why) + '</div></li>'
                    for i, (t, meta, why, m, tn, owner) in enumerate(res))
    results = f'<section class="flex flex-col gap-3"><div class="flex items-center justify-between"><h2 class="text-base font-bold text-ink">12 results</h2>{pills(["All","Matters","Opinions","Hearing notes","Templates"])}</div><ul class="flex flex-col gap-3">{items}</ul></section>'
    prev = (f'<section class="bg-surface border border-line rounded-lg p-5 flex flex-col gap-4"><p class="text-xs font-bold uppercase tracking-wider text-muted">Preview</p>'
            '<h2 class="font-display text-xl font-semibold text-ink">MTR-2024-0087 · Share transfer dispute</h2>'
            '<dl class="grid grid-cols-[100px_1fr] gap-y-1.5 text-[13px]"><dt class="text-muted">Outcome</dt><dd class="text-ink">Settled; register rectified</dd><dt class="text-muted">Lead</dt><dd class="text-ink">Nusrat Jahan</dd><dt class="text-muted">Closed</dt><dd class="text-ink">14 Aug 2024</dd></dl>'
            '<div><p class="mb-1 text-xs font-bold uppercase tracking-wider text-muted">Why it matches</p><p class="text-sm text-ink leading-6">Both disputes concern shares moved to a non-member after a board meeting without a valid resolution, and both rely on the transfer restriction in the Articles.</p></div>'
            '<div><p class="mb-1 text-xs font-bold uppercase tracking-wider text-muted">Permitted excerpt</p><p class="text-sm text-muted leading-6 border-l-2 border-line-strong pl-3">“The board’s consent is a precondition to registering a transfer to a non-member; a transfer recorded without it is liable to be rectified…”</p></div>'
            f'<div class="flex flex-wrap gap-2">{btn("Link to current matter","primary","sm","link",dialog="dlg-link")}{btn("Open full record","secondary","sm","arrow-r","#knowledge-record")}</div>'
            '<p class="text-xs text-muted">Match strength is a search signal, not a legal outcome. Opening and linking are recorded for knowledge reports.</p></section>')
    body = (page_head('Knowledge','Approved past matters, opinions, research, hearing notes and templates, searchable by everyone who is allowed to see them.', btn('Template library','secondary','md','book','#settings-templates') + btn('Submit to knowledge','primary','md','plus',dialog='dlg-knowledge')) +
            tabpanels('kn', [('Search', search + f'<div class="grid gap-6 xl:grid-cols-[1fr_380px] items-start">{results}{prev}</div>'), ('Review submissions · 3', kn_review())]))
    return shell('knowledge', 'Knowledge', 'Knowledge', body)

# ---------------- Reports ----------------
def hbar(label, val, maxv, tone='bg-accent', suffix='', href=None):
    """Horizontal bar row. With href the whole row is a link to the records behind the number (SRS FR-093)."""
    inner = (f'<span class="text-[13px] text-muted">{label}</span><span class="h-6 rounded bg-raised overflow-hidden"><span class="block h-full rounded {tone}" style="width:{round(val/maxv*100)}%"></span></span>'
             f'<span class="text-sm font-bold text-ink text-right tnum">{val}{suffix}</span>')
    grid = 'grid grid-cols-[140px_1fr_56px] items-center gap-3'
    if href:
        return (f'<li><a href="{href}" aria-label="{E(label)}: {val}{suffix}, open the records" class="{grid} rounded-md -mx-1 px-1 py-0.5 hover:bg-raised focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent">{inner}</a></li>')
    return f'<li class="{grid}">{inner}</li>'

def hbars(items, maxv, href, suffix='', tone='bg-accent'):
    """items: (label, value[, tone]). Every row links to its records."""
    return '<ul class="flex flex-col gap-2">' + ''.join(hbar(x[0], x[1], maxv, x[2] if len(x) > 2 else tone, suffix, href) for x in items) + '</ul>'

def colchart(items, maxv, href, aria, suffix='', hi=None):
    """Column chart; every column is a link to its records."""
    return (f'<div class="flex items-end gap-3 h-[190px]" role="list" aria-label="{E(aria)}">' + ''.join(
        f'<a href="{href}" role="listitem" aria-label="{m}: {v}{suffix}, open the records" class="flex flex-col items-center justify-end gap-1.5 flex-1 h-full rounded-md hover:bg-raised focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent">'
        f'<span class="text-xs font-bold text-ink tnum">{v}{suffix}</span><span class="w-full max-w-[44px] rounded-t {"bg-accent" if m == hi else "bg-info"}" style="height:{round(v/maxv*140)}px"></span><span class="text-xs text-muted">{m}</span></a>' for m, v in items) + '</div>')

REPORTS = [('reports','briefcase','Matter portfolio','Status, practice, ageing'),('report-crm','users','Client and CRM','Activity, service mix'),
           ('report-capacity','user','Resource capacity','Workload, unassigned work'),('report-compliance','shield','Compliance','Due, overdue, completed'),
           ('report-risk','alert','Risk and deadlines','Hearings, overdue tasks'),('report-knowledge','book','Knowledge usage','Searches, reuse'),
           ('report-portal','phone','Client portal adoption','Logins, uploads'),('report-sla','clock','Operational SLA','Intake to matter, turnaround'),
           ('settings-audit','key','Audit and security','Access changes, sharing')]

def report_nav(active):
    items = ''.join(f'<a href="#{k}" {"aria-current=page" if k == active else ""} class="flex items-start gap-3 p-3 rounded-md {"bg-accent-subtle" if k == active else "hover:bg-raised"}">'
                    f'<span class="{"text-accent" if k == active else "text-muted"} mt-0.5">{ic(i,"w-4 h-4")}</span><span><span class="block text-sm font-bold {"text-accent-text" if k == active else "text-ink"}">{t}</span>'
                    f'<span class="block text-xs text-muted">{d}</span></span></a>' for k, i, t, d in REPORTS)
    billing = (f'<div class="flex items-start gap-3 p-3 rounded-md opacity-70" aria-disabled="true"><span class="text-muted mt-0.5">{ic("file","w-4 h-4")}</span><span><span class="block text-sm font-bold text-ink">Billing reference</span>'
               f'<span class="block text-xs text-muted">Phase 2 · available if billing is enabled</span></span></div>')
    return f'<nav aria-label="Reports" class="bg-surface border border-line rounded-lg p-2 flex flex-col gap-0.5">{items}{billing}</nav>'

def report_page(sid, title, sub, filters, kpis, cards, foot):
    """Shared report layout: catalogue on the left; title, filters, KPI cards and chart cards on the right."""
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(160px,1fr))]">' + ''.join(kpi(*x) for x in kpis) + '</div>'
    body = (page_head('Reports', 'Standard reports with filters, saved views and exports. Every number opens the records behind it, and exports follow the same permissions as the screens.',
                      btn('Save view','secondary','md','plus',dialog='dlg-saveview') + btn('KPI definitions','secondary','md','help',dialog='dlg-kpi') + btn('Export','primary','md','download',dialog='dlg-export')) +
            f'<div class="grid gap-6 xl:grid-cols-[260px_1fr] items-start">{report_nav(sid)}<div class="flex flex-col gap-6 min-w-0">'
            f'<div class="flex flex-wrap items-center gap-2"><div class="mr-auto"><h2 class="font-display text-[22px] font-semibold text-ink">{E(title)}</h2><p class="text-xs text-muted">{E(sub)}</p></div>{filters}</div>'
            f'{k}<div class="grid gap-6 2xl:grid-cols-2">{"".join(cards)}</div><p class="text-xs text-muted">{foot}</p></div></div>')
    return shell(sid, 'Reports', f'<a href="#reports" class="hover:text-ink hover:underline">Reports</a> &nbsp;/&nbsp; {E(title)}', body)

def PERIOD(fid):
    return filt('Period',['This month','Last month','This quarter','Year to date'],fid)

def reports():
    stage = card('Active matters by stage', hbars([('Intake',9,'bg-line-strong'),('Assessment',14,'bg-info'),('Preparation',31,'bg-info'),('Active',38,'bg-ok'),('Awaiting client',17,'bg-warn'),('Hearing scheduled',14,'bg-accent'),('On hold',5,'bg-line-strong')], 40, '#matters'), 'Open list', '#matters')
    prac = card('By practice area', hbars([('Corporate',36),('Banking',22),('Regulatory',21),('Commercial',18),('Employment',13),('Property',11),('Tax',7)], 40, '#matters'), 'Open list', '#matters')
    sla = card('Days from request to matter', colchart([('Jun',1.9),('Jul',2.4),('Aug',2.1),('Sep',1.8),('Oct',1.7),('Nov',1.6)], 2.5, '#intake-queue', 'Median days from request to matter by month', hi='Nov') +
               '<p class="mt-3 text-xs text-muted">Median per month. Select a month to see its intakes.</p>')
    ageing = card('Ageing — oldest active matters', table([('Matter',''),('Client',''),('Stage',''),('Age','')], [
        [f'<a href="#matter" class="hover:underline">{t1(m)}</a>', E(c), badge(*st), f'<span class="tnum">{d}</span>'] for m, c, st, d in [
        ('Land acquisition advisory','Rahim Agro Ltd.',('On hold',),'412 days'),('Tax appeal — VAT assessment','BRB Cables Ltd.',('Active','ok'),'301 days'),('Recovery of dues','Delta Technologies',('Awaiting client','warn'),'244 days')]], '480px'), 'All 11', '#matters')
    return report_page('reports', 'Matter portfolio · November 2026', 'REP-02 · status, practice, priority, owner, ageing',
        PERIOD('rp-per') + filt('Practice area',['All practice areas','Corporate','Banking'],'r-prac') + filt('Lead',['All leads','N. Jahan','R. Hasan'],'r-lead'),
        [('gold','Active matters','128','+6 vs October','briefcase','#matters'),('blue','Opened this month','22','Intake to matter: 1.6 days','inbox','#matters'),
         ('green','Closed this month','15','All with outcome recorded','check','#matters'),('red','Older than 180 days','11','Review recommended','clock','#matters')],
        [stage, prac, sla, ageing], 'Workload and timing figures are operational measures, not lawyer quality scores.')

def report_crm():
    mix = card('Service mix · active matters by practice', hbars([('Corporate',36),('Banking',22),('Regulatory',21),('Commercial',18),('Employment',13)], 40, '#matters'), 'Open list', '#matters')
    act = card('Client interactions by month', colchart([('Jul',58),('Aug',64),('Sep',71),('Oct',69),('Nov',82)], 90, '#clients', 'Interactions logged per month', hi='Nov'))
    top = card('Clients by activity · last 90 days', table([('Client',''),('Matters',''),('Interactions',''),('Open obligations',''),('Last update','')], [
        [f'<a href="#client" class="hover:underline">{t1(c)}</a>', f'<span class="tnum">{m}</span>', f'<span class="tnum">{i}</span>', f'<span class="tnum">{o}</span>', E(u)] for c, m, i, o, u in [
        ('Meghna Agro Industries','3','24','5','Client update sent 27 Nov'),('Padma Textiles Ltd.','2','17','3','Request answered 25 Nov'),('Rupsha Foods PLC','1','12','1','Hearing note 30 Nov'),('Karnaphuli Shipping','1','9','2','Meeting 20 Nov')]], '640px'), 'All clients', '#clients')
    follow = card('Relationship follow-ups', hbars([('Follow-up due',4,'bg-warn'),('Service opportunities',6,'bg-info'),('Dormant clients',3,'bg-line-strong')], 8, '#clients'), 'Clients', '#clients')
    return report_page('report-crm', 'Client and CRM', 'REP-03 · matters, interactions, contacts, service mix, obligations, recent updates',
        PERIOD('rc-per') + filt('Relationship partner',['All partners','S. Rahman','R. Kabir'],'rc-own') + filt('Industry',['All industries','Agro-processing','Textiles','Shipping'],'rc-ind'),
        [('gold','Active clients','64','+3 this quarter','users','#clients'),('blue','Interactions this month','82','Calls, meetings, portal','message','#clients'),
         ('green','Updates sent','37','All lawyer-approved','check','#matters'),('red','Follow-ups due','4','Relationship partners notified','clock','#clients')],
        [mix, act, top, follow], 'Only clients and matters you may open are counted.')

def report_compliance():
    stat = card('Obligations by status', hbars([('Due in 30 days',21,'bg-warn'),('Overdue',4,'bg-bad'),('Awaiting client',6,'bg-warn'),('In progress',9,'bg-info'),('Completed this month',12,'bg-ok')], 25, '#compliance'), 'Register', '#compliance')
    typ = card('Open obligations by type', hbars([('Trade licence',11),('RJSC annual return',7),('Factory licence',4),('IRC',3),('Fire licence',2)], 12, '#compliance'), 'Register', '#compliance')
    trend = card('Completed on time', colchart([('Jul',88),('Aug',91),('Sep',85),('Oct',93),('Nov',90)], 100, '#compliance', 'Percent of obligations completed by the due date, per month', '%', 'Nov'))
    own = card('Open obligations by owner', table([('Owner',''),('Open',''),('Overdue',''),('Awaiting client','')], [
        [t1(n), f'<span class="tnum">{o}</span>', f'<span class="tnum">{d}</span>', f'<span class="tnum">{w}</span>'] for n, o, d, w in [('Arif Chowdhury','8','1','2'),('Farhana Akter','14','3','3'),('Tanvir Ahmed','5','0','1')]], '480px') +
        '<p class="mt-3 text-xs text-muted">Listed alphabetically. Operational load, not a performance score.</p>')
    return report_page('report-compliance', 'Compliance', 'REP-05 · due soon, overdue, awaiting client, completed by owner, client, type and risk',
        PERIOD('rco-per') + filt('Risk',['Any risk','High','Medium','Low'],'rco-risk') + filt('Client',['All clients','Meghna Agro','Padma Textiles'],'rco-cl'),
        [('gold','Due in 30 days','21','Reminders running','clock','#compliance'),('red','Overdue','4','Escalated','alert','#compliance'),
         ('blue','Awaiting client','6','Documents requested','users','#compliance'),('green','Completed this month','12','All with evidence','check','#compliance')],
        [stat, typ, trend, own], 'Completion always needs evidence; counts come from the compliance register.')

def report_risk():
    hear = card('Hearings in the next 14 days', table([('Date',''),('Matter',''),('Court',''),('Preparation','')], [
        [f'<span class="tnum whitespace-nowrap">{d}</span>', f'<a href="#matter-hearings" class="hover:underline">{t1(m)}</a>', E(c), badge(p, t)] for d, m, c, p, t in [
        ('01 Dec','Interim application · Rupsha Foods','Labour Court','2 of 6 done','bad'),('03 Dec','Title suit · Jamuna Holdings','District Court','3 of 7 done','warn'),
        ('08 Dec','Interim relief · Meghna Agro','High Court Division','4 of 7 done','warn'),('11 Dec','Loan recovery · Padma Textiles','Artha Rin Adalat','5 of 5 done','ok')]], '620px'), 'Calendar', '#calendar')
    over = card('Overdue tasks by practice', hbars([('Corporate',7,'bg-bad'),('Banking',4,'bg-bad'),('Employment',3,'bg-bad'),('Regulatory',1,'bg-bad')], 8, '#tasks'), 'Tasks', '#tasks')
    miss = card('Missing documents', hbars([('Requested, not due',9,'bg-warn'),('Past due from client',5,'bg-bad'),('Revision required',3,'bg-warn')], 10, '#documents'), 'Documents', '#documents')
    comp = card('Compliance at risk', hbars([('Overdue',4,'bg-bad'),('High risk due ≤ 14 days',5,'bg-warn')], 6, '#compliance'), 'Register', '#compliance')
    return report_page('report-risk', 'Risk and deadlines', 'FR-089 · hearings, overdue tasks, missing documents and compliance',
        filt('Window',['Next 14 days','Next 7 days','Next 30 days'],'rr-win') + filt('Practice area',['All practice areas','Corporate','Banking','Employment'],'rr-prac'),
        [('red','Hearings under-prepared','2','Less than half ready','briefcase','#calendar'),('red','Overdue tasks','15','Escalated to leads','clock','#tasks'),
         ('gold','Documents past due','5','From clients','file','#documents'),('red','Compliance overdue','4','Escalated','shield','#compliance')],
        [hear, over, miss, comp], 'Signals for planning. Each number opens the items behind it.')

def report_knowledge():
    srch = card('Searches by month', colchart([('Jul',210),('Aug',244),('Sep',268),('Oct',301),('Nov',336)], 360, '#knowledge', 'Knowledge searches per month', hi='Nov'))
    reuse = card('Most reused items · last 90 days', table([('Item',''),('Type',''),('Reused',''),('Opened','')], [
        [f'<a href="#knowledge-record" class="hover:underline">{t1(i)}</a>', E(t), f'<span class="tnum">{r}</span>', f'<span class="tnum">{o}</span>'] for i, t, r, o in [
        ('Notice to company re invalid transfer','Template','14','31'),('MTR-2024-0087 · Share transfer dispute','Matter','6','22'),('Opinion: transfers without board consent','Opinion','5','18')]], '560px'), 'Knowledge', '#knowledge')
    tags = card('Searches by practice', hbars([('Corporate',128),('Banking',84),('Employment',61),('Regulatory',38)], 140, '#knowledge'), 'Knowledge', '#knowledge')
    fb = card('Review and feedback', hbars([('Submitted',18,'bg-info'),('Approved',14,'bg-ok'),('Returned',3,'bg-warn'),('Marked “not useful”',6,'bg-line-strong')], 20, '#knowledge'), 'Review queue', '#knowledge')
    return report_page('report-knowledge', 'Knowledge usage', 'REP-06 · searches, reused items, similarity opens, tags and feedback',
        PERIOD('rk-per') + filt('Type',['All types','Matters','Opinions','Templates'],'rk-type'),
        [('blue','Searches this month','336','+12% vs October','search','#knowledge'),('green','Items reused','41','Linked to current matters','link','#knowledge'),
         ('gold','Similar-matter opens','97','From AI and search','eye','#knowledge'),('sky','Waiting for review','3','Submissions','book','#knowledge')],
        [srch, reuse, tags, fb], 'Similarity is a search signal, never a legal outcome. Restricted items are not counted.')

def report_portal():
    users = card('Portal users', hbars([('Invited',46,'bg-line-strong'),('Signed in at least once',39,'bg-info'),('Active this month',31,'bg-ok')], 50, '#users'), 'Client portal users', '#users')
    logins = card('Logins by month', colchart([('Jul',112),('Aug',131),('Sep',140),('Oct',158),('Nov',171)], 190, '#users', 'Client portal logins per month', hi='Nov'))
    acts = card('Client actions this month', hbars([('Uploads',48,'bg-info'),('Responses',27,'bg-info'),('Acknowledgements',19,'bg-ok'),('Overdue',6,'bg-bad')], 50, '#matter-updates'), 'Client updates', '#matter-updates')
    cl = card('By client', table([('Client',''),('Users',''),('Active',''),('Uploads',''),('Last login','')], [
        [f'<a href="#client" class="hover:underline">{t1(c)}</a>', f'<span class="tnum">{u}</span>', f'<span class="tnum">{a}</span>', f'<span class="tnum">{up}</span>', E(l)] for c, u, a, up, l in [
        ('Meghna Agro Industries','3','3','14','Today'),('Padma Textiles Ltd.','4','2','9','Yesterday'),('Rupsha Foods PLC','2','1','5','3 days ago')]], '560px'), 'Clients', '#clients')
    return report_page('report-portal', 'Client portal adoption', 'REP-07 · invited and active users, logins, actions, uploads, acknowledgements',
        PERIOD('rpo-per') + filt('Client',['All clients','Meghna Agro','Padma Textiles'],'rpo-cl'),
        [('blue','Active users','31','Of 46 invited','users','#users'),('green','Uploads this month','48','All scanned','upload','#documents'),
         ('gold','Actions completed','46','Responses and acknowledgements','check','#matter-updates'),('red','Invites not accepted','7','Older than 7 days','clock','#users')],
        [users, logins, acts, cl], 'Counts only; message content is never part of this report.')

def report_capacity():
    ppl = [('Arif Chowdhury',48),('Labiba Sultana',35),('Mehnaz Karim',71),('Nusrat Jahan',112),('Rafiq Hasan',104),('Tanvir Ahmed',86)]
    util = card('Workload by person · this week', hbars([(n, v, 'bg-bad' if v > 100 else 'bg-warn' if v >= 80 else 'bg-info') for n, v in ppl], 120, '#team', '%') +
                '<p class="mt-3 text-xs text-muted">Listed alphabetically, never ranked. Workload uses the firm’s weights (Settings → Capacity).</p>', 'Team and capacity', '#team')
    trend = card('Average workload by month', colchart([('Jul',69),('Aug',72),('Sep',75),('Oct',81),('Nov',78)], 100, '#team', 'Average workload by month', '%', 'Nov'))
    un = card('Unassigned work', table([('Matter',''),('Client',''),('Waiting',''),('','w-28')], [
        [t1('Employment termination claim'), 'Rupsha Foods', '2 days', btn('Assign','primary','sm','user','#team-assign')], [t1('Distribution agreement drafting'), 'Rahim Agro', 'New today', btn('Assign','primary','sm','user','#team-assign')]], '560px'))
    tim = card('Timeliness by practice · last 30 days', table([('Practice',''),('Tasks done on time',''),('Hearings fully prepared',''),('Reassignments','')], [
        [t1(p), f'<span class="tnum">{a}</span>', f'<span class="tnum">{b}</span>', f'<span class="tnum">{c}</span>'] for p, a, b, c in [('Banking','88%','6 of 6','1'),('Corporate','81%','9 of 10','3'),('Employment','92%','3 of 3','1'),('Regulatory','95%','—','0')]], '620px'))
    return report_page('report-capacity', 'Resource capacity', 'REP-04 · workload, unassigned work, reassignments, timeliness',
        filt('Period',['This week','This month','This quarter'],'rcap-per') + filt('Practice area',['All practice areas','Corporate','Banking'],'rcap-prac'),
        [('blue','Average workload','78%','Across 18 lawyers','users','#team'),('red','Over capacity','2 people','Above 100% this week','alert','#team'),
         ('gold','Unassigned matters','2','Oldest 2 days','briefcase','#team-assign'),('green','Reassignments','5','This month, all with reasons','refresh','#team')],
        [util, trend, un, tim], 'Operational planning only, never a performance rating (SRS FR-057).')

def report_sla():
    i2m = card('Days from request to matter', colchart([('Jul',2.4),('Aug',2.1),('Sep',1.8),('Oct',1.7),('Nov',1.6)], 2.5, '#intake-queue', 'Median days from request to matter per month', hi='Nov'))
    miss = card('Missing-information turnaround (days)', colchart([('Jul',6.2),('Aug',5.8),('Sep',5.1),('Oct',4.6),('Nov',4.9)], 7, '#documents', 'Median days for clients to provide requested information per month', hi='Nov'))
    age = card('Open requests by age', hbars([('Under 3 days',22,'bg-ok'),('3–7 days',11,'bg-info'),('8–14 days',5,'bg-warn'),('Over 14 days',3,'bg-bad')], 25, '#matter-updates'), 'Client updates', '#matter-updates')
    tasks = card('Overdue tasks by team', hbars([('Corporate',7,'bg-bad'),('Banking',4,'bg-bad'),('Employment',3,'bg-bad'),('Operations',2,'bg-bad')], 8, '#tasks'), 'Tasks', '#tasks')
    return report_page('report-sla', 'Operational SLA', 'REP-08 · intake-to-matter time, missing-info turnaround, overdue tasks, response ageing',
        PERIOD('rs-per') + filt('Practice area',['All practice areas','Corporate','Banking'],'rs-prac'),
        [('green','Intake to matter','1.6 days','Median, November','inbox','#intake-queue'),('blue','Missing-info turnaround','4.9 days','Median, client side','clock','#documents'),
         ('red','Overdue tasks','16','Across teams','alert','#tasks'),('gold','Requests over 14 days','3','Waiting for client','message','#matter-updates')],
        [i2m, miss, age, tasks], 'Team-level operational measures, not individual performance scores (SRS FR-057).')
