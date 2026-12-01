from kit import *

def dashboard():
    hero = (f'<section class="bg-surface border border-line rounded-xl p-6 md:p-8 flex flex-wrap items-center gap-6 justify-between">'
            '<div class="max-w-2xl"><p class="text-[13px] text-muted">Sunday, 29 November 2026</p>'
            '<h1 class="mt-1 font-serif text-[34px] leading-10 font-semibold text-ink">Good evening, Rahman</h1>'
            '<p class="mt-2 text-sm text-muted">9 matters need attention today. 3 hearings this week still have open preparation tasks.</p></div>'
            f'<div class="flex flex-wrap gap-2">{btn("Saved view: Firm-wide","secondary","md","filter")}{btn("Export","secondary","md","download")}</div></section>')
    kpis = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*k, href='#matters') for k in [
        ('gold','Active matters','128','+6 this month','briefcase'),('blue','Active clients','64','+3 this month','users'),
        ('sky','Hearings · next 7 days','14','3 not ready','calendar'),('red','Overdue tasks','23','8 overdue more than 7 days','alert'),
        ('gold','Awaiting client','17','5 past due date','clock'),('green','Compliance due · 30 days','21','4 overdue','shield')]) + '</div>'
    qa = ''.join(f'<a href="#ai" class="flex items-center gap-3 p-3 rounded-md bg-raised border border-line hover:border-line-strong"><span class="text-accent">{ic(i)}</span><span><span class="block text-sm font-bold text-ink">{l}</span><span class="block text-xs text-muted">{s}</span></span></a>'
                 for i, l, s in [('file','Summarise a matter','From documents and notes'),('search','Find relevant law','Acts, sections, precedents'),('edit','Draft a client request','Sent for lawyer approval'),('check','Missing checklist','What is still needed')])
    ai = (f'<section class="bg-surface border border-accent rounded-lg p-6 flex flex-col gap-4"><div class="flex flex-wrap items-center gap-2.5"><span class="text-accent">{ic("sparkles")}</span>'
          f'<span class="text-xs font-bold uppercase tracking-wider text-accent-text">AI legal assistant</span>{badge("Drafts need lawyer approval","ai")}</div>'
          '<h2 class="font-serif text-[26px] leading-8 font-semibold text-ink">Prepare your next step in minutes</h2>'
          '<p class="text-sm text-muted max-w-xl">Summaries, missing documents, legal references and draft client requests, grounded in your matter files. Nothing reaches a client without approval.</p>'
          f'<div class="grid gap-3 sm:grid-cols-2">{qa}</div></section>')
    hearings = ''.join(f'<li class="flex gap-3.5"><span class="flex flex-col items-center justify-center w-[52px] h-[56px] rounded-md bg-accent-subtle shrink-0"><span class="text-[11px] font-bold text-accent-text">{m}</span><span class="font-serif text-xl font-semibold text-ink leading-6">{d}</span></span>'
                       f'<span class="flex flex-col items-start gap-1"><span class="text-sm font-bold text-ink">{t}</span><span class="text-xs text-muted">{c}</span>{badge(st,tone)}</span></li>'
                       for m, d, t, c, st, tone in [('DEC','01','Rupsha Foods — interim application','Labour Court, Dhaka · 10:30','Prep 2 of 6','bad'),
                                                    ('DEC','02','Padma Textiles — loan recovery','Artha Rin Adalat · 11:00','Awaiting client documents','warn'),
                                                    ('DEC','03','Jamuna Holdings — title suit','District Court · 09:30','Ready','ok'),
                                                    ('DEC','08','Meghna Agro — share transfer','High Court Division · 10:30','Prep 4 of 7','warn')])
    hear = card('Hearings this week', f'<ul class="flex flex-col gap-4">{hearings}</ul>', 'Open calendar')
    rows = [[t2(t,i), badge(s,tn), person(a,n), '<span class="whitespace-nowrap">'+d+'</span>', meter(p)] for t,i,s,tn,a,n,d,p in [
        ('Shareholder dispute','Meghna Agro Industries','Preparation','info','NJ','N. Jahan','08 Dec',68),
        ('Loan recovery suit','Padma Textiles Ltd.','Awaiting client','warn','RH','R. Hasan','02 Dec',42),
        ('JV agreement review','Karnaphuli Shipping','Active','ok','TA','T. Ahmed','04 Dec',81),
        ('Employment claim','Rupsha Foods PLC','Unassigned','bad','—','No lead yet','01 Dec',25),
        ('Land title rectification','Jamuna Holdings','Hearing scheduled','accent','NJ','N. Jahan','03 Dec',74)]]
    hi = card('High-attention matters', table([('Matter',''),('Stage',''),('Lead',''),('Next date',''),('Readiness','')], rows, '640px'), 'View all matters', '#matters')
    tasks = ''.join(f'<li class="flex items-start gap-3"><input type="checkbox" class="mt-1 w-4 h-4 accent-[var(--accent)]" aria-label="Mark done: {t}"><span class="flex-1"><span class="block text-sm font-medium text-ink">{t}</span><span class="block text-xs text-muted">{c}</span></span>{badge(p,tn)}</li>'
                    for t, c, p, tn in [('Review draft written statement','Meghna Agro','High','bad'),('Call client about sanction letters','Padma Textiles','High','bad'),
                                        ('Prepare hearing notes','Jamuna Holdings','Medium','warn'),('Verify board resolution upload','Meghna Agro','Low','neutral')])
    tk = card('My tasks today', f'<ul class="flex flex-col gap-4">{tasks}</ul>', 'View all')
    caprows = ''.join(f'<li><div class="flex items-baseline gap-2 mb-1.5"><span class="text-sm font-bold text-ink">{n}</span><span class="text-xs text-muted flex-1">{r}</span><span class="text-xs font-bold tnum {fg}">{l}%</span></div>{bar(l,bg)}</li>'
                      for n, r, l, fg, bg in [('Nusrat Jahan','Senior Counsel',112,'text-bad','bg-bad'),('Rafiq Hasan','Senior Counsel',104,'text-bad','bg-bad'),
                                              ('Tanvir Ahmed','Counsel',86,'text-warn','bg-warn'),('Mehnaz Karim','Associate',71,'text-info','bg-info'),('Arif Chowdhury','Associate',48,'text-info','bg-info')])
    cap = card('Team capacity', f'<ul class="flex flex-col gap-4">{caprows}</ul><p class="mt-4 text-xs text-muted">Operational load from matters, tasks and hearings. Not a performance score.</p>', 'Open Team & Capacity', '#team')
    obl = ''.join(f'<li class="flex items-center gap-3 p-3 rounded-md bg-raised"><span class="text-accent">{ic("shield")}</span><span class="flex-1"><span class="block text-sm font-bold text-ink">{o}</span><span class="block text-xs text-muted">{c}</span></span>{badge(d,tn)}</li>'
                  for o, c, d, tn in [('Trade licence renewal','Meghna Agro Industries','Overdue 2 days','bad'),('RJSC annual return','Karnaphuli Shipping','Due in 6 days','warn'),
                                      ('Factory licence renewal','Padma Textiles','Due in 14 days','warn'),('IRC renewal','Rupsha Foods','Due in 27 days','neutral')])
    comp = card('Compliance and renewal alerts', f'<ul class="flex flex-col gap-2.5">{obl}</ul>', 'Open register', '#compliance')
    body = (hero + kpis +
            f'<div class="grid gap-6 xl:grid-cols-3"><div class="xl:col-span-2">{ai}</div>{hear}</div>'
            f'<div class="grid gap-6 xl:grid-cols-3"><div class="xl:col-span-2">{hi}</div>{tk}</div>'
            f'<div class="grid gap-6 lg:grid-cols-2">{cap}{comp}</div>'
            '<p class="text-xs text-muted">All names, matters and figures are sample data.</p>')
    return shell('dashboard', 'Dashboard', 'Dashboard', body)

def matters():
    filt = ''.join(btn(l,'secondary','sm','chev-d') for l in ['Practice area','Lead lawyer','Client','Priority','Next date'])
    pr = {'High':'bad','Medium':'warn','Low':'neutral'}
    data = [('Shareholder dispute — share transfer','MTR-2026-0142 · Litigation','Meghna Agro Industries','Corporate','Preparation','info','High','NJ','N. Jahan','08 Dec',68),
            ('Loan recovery suit','MTR-2026-0157 · Litigation','Padma Textiles Ltd.','Banking','Awaiting client','warn','High','RH','R. Hasan','02 Dec',42),
            ('Joint venture agreement review','MTR-2026-0131 · Advisory','Karnaphuli Shipping','Commercial','Active','ok','Medium','TA','T. Ahmed','04 Dec',81),
            ('Employment termination claim','MTR-2026-0163 · Litigation','Rupsha Foods PLC','Employment','Assessment','neutral','High',None,None,'01 Dec',25),
            ('Land title rectification','MTR-2026-0118 · Litigation','Jamuna Holdings','Property','Hearing scheduled','accent','Medium','NJ','N. Jahan','03 Dec',74),
            ('Trade licence and RJSC compliance','MTR-2026-0109 · Compliance','Delta Technologies','Regulatory','Active','ok','Low','FA','F. Akter','12 Dec',90),
            ('Distribution agreement drafting','MTR-2026-0170 · Transaction','Rahim Agro Ltd.','Commercial','On hold','neutral','Low','MK','M. Karim','—',55),
            ('Tax appeal — VAT assessment','MTR-2026-0101 · Litigation','BRB Cables Ltd.','Tax','Active','ok','Medium','RH','R. Hasan','15 Dec',63)]
    rows = [[f'<a href="#matter" class="hover:underline">{t2(t,i)}</a>', E(c), E(p), badge(s,tn), badge(pp, pr[pp]),
             person(a,n) if a else '<span class="text-xs font-bold text-bad">Unassigned</span>', f'<span class="whitespace-nowrap tnum">{d}</span>', meter(r)]
            for t,i,c,p,s,tn,pp,a,n,d,r in data]
    tbl = (f'<section class="bg-surface border border-line rounded-lg p-4">' +
           table([('Matter',''),('Client',''),('Practice',''),('Stage',''),('Priority',''),('Lead',''),('Next date',''),('Readiness','')], rows, '1080px') +
           f'<div class="flex flex-wrap items-center gap-2 pt-4"><p class="flex-1 text-[13px] text-muted">Showing 1–8 of 128 matters</p>{btn("Previous","secondary","sm","chev-l")}{btn("Next","secondary","sm","chev-r")}</div></section>')
    body = (page_head('Matters','128 active, 358 closed and archived. Every active matter has one accountable owner.', btn('Export','secondary','md','download')+btn('New matter','primary','md','plus','#intake')) +
            pills(['All · 128','Active · 74','Awaiting client · 17','Hearing scheduled · 14','On hold · 6','Closed and archived']) +
            f'<div class="flex flex-wrap items-center gap-2"><div class="w-full sm:w-72">{field("Search matters","",ph="Matter, client or ID",icon="search",id_="q-matters")}</div><div class="flex flex-wrap gap-2 sm:mt-5">{filt}</div>'
            f'<div class="flex gap-2 sm:ml-auto sm:mt-5">{btn("Save view","ghost","sm","plus")}{btn("Board view","secondary","sm","grid")}</div></div>' + tbl)
    return shell('matters', 'Matters', 'Matters', body)

def stepper(steps):
    out = []
    for i, (label, state, note) in enumerate(steps):
        if state == 'done':
            dot = f'<span class="w-7 h-7 rounded-full bg-accent text-accent-on inline-flex items-center justify-center shrink-0">{ic("check","w-4 h-4")}</span>'
        elif state == 'now':
            dot = f'<span class="w-7 h-7 rounded-full bg-accent-subtle border border-accent text-accent-text text-xs font-bold inline-flex items-center justify-center shrink-0">{i+1}</span>'
        else:
            dot = f'<span class="w-7 h-7 rounded-full bg-raised border border-line-strong text-muted text-xs font-bold inline-flex items-center justify-center shrink-0">{i+1}</span>'
        n = f'<span class="block text-xs text-accent-text">{note}</span>' if note else ''
        line = f'<span class="hidden md:block flex-1 h-0.5 {"bg-accent" if state=="done" else "bg-line-strong"}"></span>' if i < len(steps)-1 else ''
        out.append(f'<li class="flex items-center gap-2.5 flex-1 min-w-[140px]" {"aria-current=step" if state=="now" else ""}>{dot}<span><span class="block text-sm {"font-bold text-ink" if state else "text-muted"}">{label}</span>{n}</span>{line}</li>')
    return f'<ol class="bg-surface border border-line rounded-lg px-5 py-4 flex flex-wrap gap-3">{"".join(out)}</ol>'

def matter():
    head = (f'<div class="flex flex-wrap items-end justify-between gap-4"><div class="flex flex-col gap-2"><div class="flex flex-wrap gap-2">{badge("MTR-2026-0142")}{badge("Litigation · Corporate","info")}{badge("High priority","bad")}{badge("Confidential","accent")}</div>'
            '<h1 class="font-serif text-[32px] leading-10 font-semibold text-ink">Shareholder dispute — share transfer validity</h1><div class="flex flex-wrap gap-x-5 gap-y-1 text-[13px] text-muted">' +
            ''.join(f'<span class="inline-flex items-center gap-1.5">{ic(i,"w-4 h-4")}{t}</span>' for i, t in [('building','Meghna Agro Industries Ltd.'),('scale','High Court Division, Company Bench'),('user','Lead: Nusrat Jahan'),('clock','Opened 12 Oct 2026')]) +
            f'</div></div><div class="flex flex-wrap gap-2">{btn("AI assessment","secondary","md","sparkles","#ai")}{btn("Change status","secondary","md","refresh")}{btn("Send client update","primary","md","message")}</div></div>')
    st = stepper([('Intake','done',''),('Assessment','done',''),('Preparation','now','Current · since 26 Nov'),('Active','',''),('Completed','',''),('Closed','','')])
    rb = ''.join(f'<div class="grid grid-cols-[140px_1fr_44px] items-center gap-3"><span class="text-[13px] text-muted">{k}</span>{bar(v,"bg-ok" if v>=70 else "bg-warn" if v>=50 else "bg-bad")}<span class="text-xs font-bold text-ink text-right tnum">{v}%</span></div>'
                 for k, v in [('Facts captured',90),('Required documents',55),('Evidence verified',60),('Deadlines set',100),('Client information',40)])
    ready = (f'<section class="bg-surface border border-line rounded-lg p-6 grid gap-6 md:grid-cols-[200px_1fr]"><div><p class="text-xs font-bold uppercase tracking-wider text-muted">Readiness</p>'
             '<p class="font-serif text-[40px] leading-[48px] font-semibold text-ink tnum">68%</p><p class="text-xs text-muted">Operational completeness, not a likelihood of success. The firm sets the weights.</p></div>'
             f'<div class="flex flex-col gap-3">{rb}</div></section>')
    tasks = card('Tasks', table([('Task',''),('Owner',''),('Due',''),('Status',''),('Client sees','')], [
        [t1('Draft written statement'), person('MK','M. Karim'), '02 Dec', badge('In progress','info'), 'No'],
        [t1('Review share transfer deed'), person('NJ','N. Jahan'), '30 Nov', badge('Under review','ai'), 'No'],
        [t1('Obtain register of members extract'), person('FH','F. Hossain'), '28 Nov', badge('Overdue','bad'), 'No'],
        [t1('Collect signed board resolution'), 'Client', '03 Dec', badge('Awaiting client','warn'), 'Yes']], '640px'), 'Add task')
    doc = lambda i, n: f'<span class="inline-flex items-center gap-2 text-ink font-medium">{ic(i,"w-4 h-4")}{n}</span>'
    docs = card('Documents and evidence', table([('Document',''),('Version',''),('Source',''),('Status',''),('Visibility','')], [
        [doc('file','Share transfer deed.pdf'),'v2','WhatsApp import',badge('Received'),badge('Internal')],
        [doc('file','Memorandum & Articles.pdf'),'v1','Client portal',badge('Verified','ok'),badge('Client visible','info')],
        [doc('file','Legal opinion draft.docx'),'v3','Internal',badge('Under review','ai'),badge('Internal')],
        [doc('lock','Witness statement.pdf'),'v1','Internal',badge('Verified','ok'),badge('Restricted','bad')]], '640px'), 'Upload')
    nxt = ('<section class="bg-accent-subtle border border-accent rounded-lg p-5 flex flex-col gap-2"><p class="text-xs font-bold uppercase tracking-wider text-accent-text">Next hearing</p>'
           f'<p class="font-serif text-xl font-semibold text-ink">08 Dec 2026 · 10:30</p><p class="text-[13px] text-muted">High Court Division, Company Bench</p><span>{badge("Preparation checklist 4 of 7","warn")}</span></section>')
    act = card('Client actions', f'<div class="p-4 rounded-md bg-raised flex flex-col gap-2"><span>{badge("Awaiting client · due 03 Dec","warn")}</span><p class="text-sm font-bold text-ink">Upload signed board resolution</p><p class="text-xs text-muted">Requested 26 Nov · viewed by client yesterday</p><span>{btn("Send reminder","secondary","sm","bell")}</span></div>', 'New request')
    team = card('Matter team', '<ul class="flex flex-col gap-3">' + ''.join(f'<li>{person(a,n,r)}</li>' for a,n,r in [('NJ','Nusrat Jahan','Lead counsel · since 12 Oct'),('MK','Mehnaz Karim','Associate · since 14 Oct'),('LS','Labiba Sultana','Researcher · since 20 Nov'),('FH','Farid Hossain','Matter coordinator')]) + '</ul>', 'Manage')
    feed = card('Recent activity', '<ol class="flex flex-col gap-3.5">' + ''.join(f'<li class="flex gap-3"><span class="mt-1.5 w-2 h-2 rounded-full bg-accent shrink-0"></span><span><span class="block text-[13px] text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></span></li>'
                for t, w in [('AI assessment approved by Nusrat Jahan','Today, 09:40'),('Client viewed request: board resolution','Yesterday, 18:12'),('Status changed Assessment → Preparation','26 Nov · reason: assessment complete'),('Hearing added: 08 Dec, Company Bench','25 Nov · Farid Hossain')]) + '</ol>', 'Audit trail')
    body = (head + st + tabs(['Overview','Tasks · 12','Documents & evidence · 18','Hearings · 3','AI assessment','Team','Internal notes','Client updates','Activity']) +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{ready}{tasks}{docs}</div><div class="flex flex-col gap-6">{nxt}{act}{team}{feed}</div></div>')
    return shell('matter', 'Matters', 'Matters &nbsp;/&nbsp; MTR-2026-0142', body)

def ai():
    src = lambda s: f'<a href="#" class="inline-flex items-center px-1.5 rounded bg-info-bg text-info text-xs font-bold no-underline" aria-label="Source {s}">{s}</a>'
    head = page_head('AI legal assessment', 'Shareholder dispute — share transfer validity · MTR-2026-0142 · Version 3, generated today at 09:12',
                     badge('Draft · needs lawyer review','warn') + btn('Regenerate','secondary','md','refresh') + btn('Reject','secondary','md','x') + btn('Approve assessment','primary','md','check'))
    note = (f'<div role="note" class="flex gap-3 items-start p-4 rounded-md bg-warn-bg text-warn text-sm">{ic("alert")}<span>AI-assisted draft, built only from documents you are allowed to open. It is not legal advice and the client cannot see it. Check every source before you rely on it.</span></div>')
    summary = card('Matter summary', f'<p class="text-[15px] leading-7 text-ink">The client challenges the transfer of 12,000 shares recorded after the March 2026 board meeting, stating it was approved without a valid board resolution {src("S1")}. The transfer deed is signed by the transferor but the execution date is unclear {src("S2")}. The Articles restrict transfers to non-members without board consent {src("S3")}.</p>'
                   f'<div class="mt-4 flex flex-wrap gap-2">{badge("Issue: validity of share transfer","ai",False)}{badge("Issue: board authority","ai",False)}{badge("Issue: rectification of register","ai",False)}{badge("Practice: Corporate litigation","neutral",False)}{badge("Urgency: high, hearing in 9 days","bad",False)}</div>', 'Edit summary')
    refs = card('Suggested legal references', '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="p-3 rounded-md bg-raised flex flex-wrap gap-3 items-start"><span class="flex-1 min-w-[200px]"><span class="block text-sm font-bold text-ink">{r}</span><span class="block text-[13px] text-muted">{w}</span></span>{badge(s,tn,False)}</li>'
        for r, w, s, tn in [('Companies Act, 1994 — provisions on transfer of shares (section to verify)','Governs how a transfer is registered and when the company may refuse it.','Firm reference list','info'),
                            ('Companies Act, 1994 — rectification of the register of members (section to verify)','Relevant if the client asks the court to reverse the recorded transfer.','Firm reference list','info'),
                            ('Articles of Association — transfer restriction clause','Board consent is required for a transfer to a non-member.','Matter document S3','neutral')]) +
        '</ul><p class="mt-3 text-xs text-muted">Suggestions for research only. A lawyer confirms the current, applicable provision.</p>', 'For verification')
    nxt = card('Prepare next step', f'<div class="grid gap-4 md:grid-cols-[220px_1fr]">{field("Draft type","",kind="select",opts=["Client information request","Matter brief","Hearing note","Internal summary"],id_="ai-type")}'
               f'{field("Draft","Dear Mr. Kabir,\n\nTo prepare for the hearing on 8 December, please share: (1) the signed board resolution of March 2026, (2) a certified extract of the register of members, and (3) the 2025 trade licence. You can upload them in your client portal.",kind="textarea",id_="ai-draft")}</div>'
               f'<div class="mt-4 flex flex-wrap items-center gap-2 justify-end"><p class="flex-1 text-xs text-muted min-w-[220px]">Client-facing drafts are sent only after an authorised lawyer approves them.</p>{btn("Save draft","secondary")}{btn("Send for approval","primary","md","arrow-r")}</div>')
    miss = card('Missing information', '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="flex gap-2.5 items-start"><span class="{c}">{ic(i,"w-4 h-4")}</span><span><span class="block text-sm font-medium text-ink">{t}</span><span class="block text-xs text-muted">{s}</span></span></li>'
        for t, s, i, c in [('Signed board resolution (March 2026)','Requested from client · due 03 Dec','clock','text-warn'),('Register of members extract','Not received','alert','text-bad'),
                           ('Transfer deed execution date','Unclear in source S2','alert','text-warn'),('Memorandum & Articles','Verified','check','text-ok')]) +
        f'</ul><div class="mt-4">{btn("Add to client request","secondary","sm","plus")}</div>')
    risk = card('Risk and urgency signals', f'<div class="flex flex-col items-start gap-2">{badge("Hearing in 9 days, evidence incomplete","bad")}{badge("Deed execution date unclear","warn")}{badge("Two different transfer dates (S2, S4)","warn")}</div>')
    srcs = card('Sources used', '<ul class="flex flex-col gap-2">' + ''.join(f'<li class="flex items-center gap-2 text-[13px] text-ink">{src(s)}{n}</li>' for s, n in [('S1','WhatsApp message, 12 Oct (client)'),('S2','Share transfer deed.pdf, v2'),('S3','Memorandum & Articles.pdf'),('S4','Voice note transcript, 12 Oct')]) +
                '</ul><p class="mt-3 text-xs text-muted">Model and version are recorded for audit. Client data is not used to train models.</p>')
    sim = card('Similar past matters', '<ul class="flex flex-col gap-3">' + ''.join(f'<li><a href="#" class="text-sm font-bold text-accent-text hover:underline">{t}</a><span class="block text-xs text-muted">{s}</span></li>'
               for t, s in [('MTR-2024-0087 · Share transfer dispute','Matches issue tags, Company Bench, transfer restriction'),('Opinion: transfers without board consent','Knowledge library · 2025 · Corporate')]) + '</ul><p class="mt-3 text-xs text-muted">Match strength is a search signal, not a legal outcome.</p>')
    body = (head + note + f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{summary}{refs}{nxt}</div><div class="flex flex-col gap-6">{miss}{risk}{srcs}{sim}</div></div>')
    return shell('ai', 'AI Assistant', 'Matters &nbsp;/&nbsp; MTR-2026-0142 &nbsp;/&nbsp; AI assessment', body)

def intake():
    st = stepper([('Start','done',''),('Details','now','AI suggestions to confirm'),('Supporting data','',''),('Review and create','','')])
    dup = (f'<div role="note" class="flex gap-3 items-start p-4 rounded-md bg-warn-bg text-warn text-sm">{ic("alert")}<span>Possible duplicate: an open intake from the same client arrived on 10 Oct (INT-2026-0381). <a href="#" class="underline font-bold">Compare</a> before converting. Records are never merged automatically.</span></div>')
    source = card('Original source', (
        f'<div class="p-4 rounded-md bg-raised border border-line"><div class="flex flex-wrap justify-between gap-2 text-xs mb-2">{badge("WhatsApp import","ok")}<span class="text-muted">+880 17XX-XXXXXX · 12 Oct, 10:58</span></div>'
        '<p class="text-sm leading-6 text-ink">Assalamu alaikum. Our company shares were transferred to Mr. Hasan without proper board approval. We have the deed and the Articles. A hearing notice may come soon. Please advise urgently.</p></div>'
        '<p class="mt-5 mb-2 text-xs font-bold uppercase tracking-wider text-muted">Attachments (2)</p><ul class="flex flex-col gap-2">' +
        ''.join(f'<li class="flex items-center gap-2 text-sm text-ink">{ic("file","w-4 h-4")}{n}<span class="text-xs text-muted">{s}</span></li>' for n, s in [('Share transfer deed.pdf','1.2 MB · scanned'),('Memorandum & Articles.pdf','3.4 MB')]) +
        f'</ul><div class="mt-5 flex items-center justify-between"><p class="text-xs font-bold uppercase tracking-wider text-muted">Voice note · 2:14</p>{badge("Transcribed · editable","ai",False)}</div>'
        f'<div class="mt-2 flex items-center gap-3 p-2.5 rounded-md border border-line"><button type="button" aria-label="Play voice note" class="w-9 h-9 rounded-md bg-raised inline-flex items-center justify-center text-ink">{ic("mic","w-4 h-4")}</button><span class="flex-1 h-6 rounded opacity-60" style="background:repeating-linear-gradient(90deg,var(--muted) 0 2px,transparent 2px 6px)"></span><span class="text-xs text-muted tnum">2:14</span></div>'
        '<div class="mt-3">' + field('Transcript','The transfer happened after the March board meeting. Only two directors signed. The managing director was abroad. We want the register corrected and the transfer cancelled.',kind='textarea',id_='in-transcript') + '</div>'), 'Kept with the matter', '#')
    req = ''.join(f'<li class="flex items-center gap-2 text-[13px]"><span class="{c}">{ic(i,"w-4 h-4")}</span><span class="flex-1 text-ink">{f}</span><span class="text-xs text-muted">{s}</span></li>'
                  for f, s, i, c in [('Client','Confirmed','check','text-ok'),('Title and matter type','Confirmed','check','text-ok'),('Practice area','AI suggested','sparkles','text-ai'),('Status','Set to Intake','check','text-ok'),('Confidentiality','AI suggested','sparkles','text-ai'),('Accountable owner','Needs confirmation','alert','text-bad')])
    details = card('Matter details', (
        '<div class="flex flex-col gap-4">' + field('Client','',kind='select',opts=['Meghna Agro Industries Ltd. (CL-0412) · 92% match','Create a new client'],ai=True,id_='in-client') +
        field('Matter title','Shareholder dispute — share transfer validity',id_='in-title') +
        '<div class="grid gap-4 sm:grid-cols-2">' + field('Matter type','',kind='select',opts=['Litigation','Advisory','Compliance','Transaction'],ai=True,id_='in-type') +
        field('Practice area','',kind='select',opts=['Corporate','Banking','Employment','Property'],ai=True,id_='in-practice') +
        field('Urgency','',kind='select',opts=['High','Normal','Low'],ai=True,id_='in-urgency') +
        field('Confidentiality','',kind='select',opts=['Confidential','Standard','Restricted (ethical wall)'],ai=True,id_='in-conf') +
        field('Court or forum','High Court Division, Company Bench',id_='in-forum') +
        field('Accountable owner','',kind='select',opts=['Nusrat Jahan (suggested)','Rafiq Hasan','Assign later'],id_='in-owner') + '</div>' +
        f'<div class="p-4 rounded-md bg-raised"><p class="mb-3 text-xs font-bold uppercase tracking-wider text-muted">Mandatory for litigation</p><ul class="flex flex-col gap-2">{req}</ul></div>'
        f'<div class="flex flex-wrap justify-end gap-2">{btn("Save draft","secondary")}{btn("Reject intake","danger")}{btn("Convert to matter","primary","md","arrow-r","#matter")}</div></div>'), None)
    body = page_head('Review intake', 'INT-2026-0388 · received 12 Oct 2026, 11:04 · captured by Farid Hossain', '') + st + dup + f'<div class="grid gap-6 xl:grid-cols-2 items-start">{source}{details}</div>'
    return shell('intake', 'Intake', 'Intake &nbsp;/&nbsp; INT-2026-0388', body)
