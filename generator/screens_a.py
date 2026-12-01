from kit import *

def dashboard():
    hero = (f'<section class="bg-surface border border-line rounded-xl p-6 md:p-8 flex flex-wrap items-center gap-6 justify-between">'
            '<div class="max-w-2xl"><p class="text-[13px] text-muted">Sunday, 29 November 2026</p>'
            '<h1 class="mt-1 font-serif text-[34px] leading-10 font-semibold text-ink">Good evening, Rahman</h1>'
            '<p class="mt-2 text-sm text-muted">9 matters need attention today. 3 hearings this week still have open preparation tasks.</p></div>'
            f'<div class="flex flex-wrap gap-2 items-center">{filt("Dashboard view",["View: Management","View: Lead counsel","View: Associate","View: Legal operations"],"dash-view")}{btn("Export","secondary","md","download",dialog="dlg-export")}</div></section>')
    kpis = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*k[:5], href=k[5]) for k in [
        ('gold','Active matters','128','+6 this month','briefcase','#matters'),('blue','Active clients','64','+3 this month','users','#clients'),
        ('sky','Hearings · next 7 days','14','3 not ready','calendar','#calendar'),('red','Overdue tasks','23','8 overdue more than 7 days','alert','#tasks'),
        ('gold','Awaiting client','17','5 past due date','clock','#matters'),('green','Compliance due · 30 days','21','4 overdue','shield','#compliance')]) + '</div>'
    qa = ''.join(f'<a href="{h}" class="flex items-center gap-3 p-3 rounded-md bg-raised border border-line hover:border-line-strong"><span class="text-accent">{ic(i)}</span><span><span class="block text-sm font-bold text-ink">{l}</span><span class="block text-xs text-muted">{s}</span></span></a>'
                 for i, l, s, h in [('file','Summarise a matter','From documents and notes','#ai-start'),('search','Find relevant law','Acts, sections, precedents','#knowledge'),('edit','Draft a client request','Sent for lawyer approval','#ai'),('check','Missing checklist','What is still needed','#matter-docs')])
    ai = (f'<section class="h-full bg-surface border border-accent rounded-lg p-6 flex flex-col gap-4"><div class="flex flex-wrap items-center gap-2.5"><span class="text-accent">{ic("sparkles")}</span>'
          f'<span class="text-xs font-bold uppercase tracking-wider text-accent-text">AI legal assistant</span>{badge("Drafts need lawyer approval","ai")}</div>'
          '<h2 class="font-serif text-[26px] leading-8 font-semibold text-ink">Prepare your next step in minutes</h2>'
          '<p class="text-sm text-muted max-w-xl">Summaries, missing documents, legal references and draft client requests, grounded in your matter files. Nothing reaches a client without approval.</p>'
          f'<div class="mt-auto grid gap-3 sm:grid-cols-2">{qa}</div></section>')
    hearings = ''.join(f'<li><a href="#matter-hearings" class="flex gap-3.5 rounded-md hover:bg-raised -m-1.5 p-1.5"><span class="flex flex-col items-center justify-center w-[52px] h-[56px] rounded-md bg-accent-subtle shrink-0"><span class="text-xs font-bold text-accent-text">{m}</span><span class="font-serif text-xl font-semibold text-ink leading-6">{d}</span></span>'
                       f'<span class="flex flex-col items-start gap-1"><span class="text-sm font-bold text-ink">{t}</span><span class="text-xs text-muted">{c}</span>{badge(st,tone)}</span></a></li>'
                       for m, d, t, c, st, tone in [('DEC','01','Rupsha Foods — interim application','Labour Court, Dhaka · 10:30','Prep 2 of 6','bad'),
                                                    ('DEC','02','Padma Textiles — loan recovery','Artha Rin Adalat · 11:00','Awaiting client documents','warn'),
                                                    ('DEC','03','Jamuna Holdings — title suit','District Court · 09:30','Ready','ok'),
                                                    ('DEC','08','Meghna Agro — share transfer','High Court Division · 10:30','Prep 4 of 7','warn')])
    hear = card('Hearings this week', f'<ul class="flex flex-col gap-4">{hearings}</ul>', 'Open calendar', '#calendar')
    rows = [[f'<a href="#matter" class="hover:underline">{t2(t,i)}</a>', badge(s,tn), person(a,n) if a!='—' else btn('Assign lead','danger','sm','user','#team-assign'), '<span class="whitespace-nowrap">'+d+'</span>', meter(p)] for t,i,s,tn,a,n,d,p in [
        ('Shareholder dispute','Meghna Agro Industries','Preparation','info','NJ','N. Jahan','08 Dec',68),
        ('Loan recovery suit','Padma Textiles Ltd.','Awaiting client','warn','RH','R. Hasan','02 Dec',42),
        ('JV agreement review','Karnaphuli Shipping','Active','ok','TA','T. Ahmed','04 Dec',81),
        ('Employment claim','Rupsha Foods PLC','Unassigned','bad','—','No lead yet','01 Dec',25),
        ('Land title rectification','Jamuna Holdings','Hearing scheduled','accent','NJ','N. Jahan','03 Dec',74)]]
    hi = card('High-attention matters', table([('Matter',''),('Stage',''),('Lead',''),('Next date',''),('Readiness','')], rows, '640px'), 'View all matters', '#matters')
    tasks = ''.join(f'<li class="flex items-start gap-3"><input type="checkbox" class="mt-1 w-4 h-4 accent-[var(--accent)]" aria-label="Mark done: {t}" data-toast="Task marked done · recorded in the matter activity"><span class="flex-1"><span class="block text-sm font-medium text-ink">{t}</span><span class="block text-xs text-muted">{c}</span></span>{badge(p,tn)}</li>'
                    for t, c, p, tn in [('Review draft written statement','Meghna Agro','High','bad'),('Call client about sanction letters','Padma Textiles','High','bad'),
                                        ('Prepare hearing notes','Jamuna Holdings','Medium','warn'),('Verify board resolution upload','Meghna Agro','Low','neutral')])
    tk = card('My tasks today', f'<ul class="flex flex-col gap-4">{tasks}</ul>', 'View all', '#tasks')
    caprows = ''.join(f'<li><div class="flex items-baseline gap-2 mb-1.5"><span class="text-sm font-bold text-ink">{n}</span><span class="text-xs text-muted flex-1">{r}</span><span class="text-xs font-bold tnum {fg}">{l}%</span></div>{bar(l,bg)}</li>'
                      for n, r, l, fg, bg in [('Nusrat Jahan','Senior Counsel',112,'text-bad','bg-bad'),('Rafiq Hasan','Senior Counsel',104,'text-bad','bg-bad'),
                                              ('Tanvir Ahmed','Counsel',86,'text-warn','bg-warn'),('Mehnaz Karim','Associate',71,'text-info','bg-info'),('Arif Chowdhury','Associate',48,'text-info','bg-info')])
    cap = card('Team capacity', f'<ul class="flex flex-col gap-4">{caprows}</ul><p class="mt-4 text-xs text-muted">Operational load from matters, tasks and hearings. Not a performance score.</p>', 'Open Team & Capacity', '#team')
    obl = ''.join(f'<li><a href="#compliance" class="flex items-center gap-3 p-3 rounded-md bg-raised hover:bg-hover"><span class="text-accent">{ic("shield")}</span><span class="flex-1"><span class="block text-sm font-bold text-ink">{o}</span><span class="block text-xs text-muted">{c}</span></span>{badge(d,tn)}</a></li>'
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
    fl = filt('Practice area',['Practice: All','Corporate','Banking','Commercial','Employment','Property','Regulatory','Tax']) + filt('Lead lawyer',['Lead: Anyone','N. Jahan','R. Hasan','T. Ahmed','M. Karim','F. Akter','Unassigned']) + \
         filt('Client',['Client: All','Meghna Agro Industries','Padma Textiles Ltd.','Karnaphuli Shipping']) + filt('Priority',['Priority: Any','High','Medium','Low']) + filt('Next date',['Next date: Any','Next 7 days','Next 30 days','Overdue'])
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
             person(a,n) if a else btn('Assign lead','danger','sm','user','#team-assign'), f'<span class="whitespace-nowrap tnum">{d}</span>', meter(r)]
            for t,i,c,p,s,tn,pp,a,n,d,r in data]
    tbl = (f'<section class="bg-surface border border-line rounded-lg p-4">' +
           table([('Matter',''),('Client',''),('Practice',''),('Stage',''),('Priority',''),('Lead',''),('Next date',''),('Readiness','')], rows, '1080px') +
           f'<div class="flex flex-wrap items-center gap-2 pt-4"><p class="flex-1 text-[13px] text-muted">Showing 1–8 of 128 matters</p>{btn("Previous","secondary","sm","chev-l",attrs='disabled aria-disabled="true"',extra="opacity-50 cursor-not-allowed")}{btn("Next","secondary","sm","chev-r",toast="Page 2 of 16")}</div></section>')
    body = (page_head('Matters','128 active, 358 closed and archived. Every active matter has one accountable owner.', btn('Export','secondary','md','download',dialog='dlg-export')+btn('New matter','primary','md','plus','#intake-start')) +
            pills(['All · 128','Active · 74','Awaiting client · 17','Hearing scheduled · 14','On hold · 6','Closed and archived']) +
            f'<div class="flex flex-wrap items-center gap-2"><div class="w-full sm:w-72">{field("Search matters","",ph="Matter, client or ID",icon="search",id_="q-matters")}</div><div class="flex flex-wrap gap-2 sm:mt-5">{fl}</div>'
            f'<div class="flex gap-2 sm:ml-auto sm:mt-5">{btn("Save view","ghost","sm","plus",dialog="dlg-saveview")}{btn("Board view","secondary","sm","grid","#matters-board")}</div></div>' + tbl)
    return shell('matters', 'Matters', 'Matters', body)

MATTER_TABS = [('Overview','#matter'),('Tasks · 12','#matter-tasks'),('Documents & evidence · 18','#matter-docs'),('Hearings · 3','#matter-hearings'),('AI assessment','#ai'),
               ('Team','#matter-team'),('Internal notes','#matter-notes'),('Client updates','#matter-updates'),('Activity','#matter-activity')]

def matter_head(active):
    """Shared matter header + stage + linked tabs for every matter workspace screen."""
    head = (f'<div class="flex flex-wrap items-end justify-between gap-4"><div class="flex flex-col gap-2"><div class="flex flex-wrap gap-2">{badge("MTR-2026-0142")}{badge("Litigation · Corporate","info")}{badge("High priority","bad")}{badge("Confidential","accent")}</div>'
            '<h1 class="font-serif text-[32px] leading-10 font-semibold text-ink">Shareholder dispute — share transfer validity</h1><div class="flex flex-wrap gap-x-5 gap-y-1 text-[13px] text-muted">'
            f'<a href="#client" class="inline-flex items-center gap-1.5 min-h-[24px] hover:text-ink hover:underline">{ic("building","w-4 h-4")}Meghna Agro Industries Ltd.</a>' +
            ''.join(f'<span class="inline-flex items-center gap-1.5">{ic(i,"w-4 h-4")}{t}</span>' for i, t in [('scale','High Court Division, Company Bench'),('user','Lead: Nusrat Jahan'),('clock','Opened 12 Oct 2026')]) +
            f'</div></div><div class="flex flex-wrap gap-2">{btn("AI assessment","secondary","md","sparkles","#ai")}{btn("Change status","secondary","md","refresh",dialog="dlg-status")}{btn("Send client update","primary","md","message","#matter-updates")}</div></div>')
    st = stepper([('Intake','done',''),('Assessment','done',''),('Preparation','now','Current · since 26 Nov'),('Active','',''),('Completed','',''),('Closed','','')])
    return head + st + tabs(MATTER_TABS, active)

def matter_shell(sid, active, crumb, content):
    return shell(sid, 'Matters', f'<a href="#matters" class="hover:text-ink hover:underline">Matters</a> &nbsp;/&nbsp; <a href="#matter" class="hover:text-ink hover:underline">MTR-2026-0142</a>' + (f' &nbsp;/&nbsp; {crumb}' if crumb else ''), matter_head(active) + content)

def matter():
    rb = ''.join(f'<div class="grid grid-cols-[140px_1fr_44px] items-center gap-3"><span class="text-[13px] text-muted">{k}</span>{bar(v,"bg-ok" if v>=70 else "bg-warn" if v>=50 else "bg-bad")}<span class="text-xs font-bold text-ink text-right tnum">{v}%</span></div>'
                 for k, v in [('Facts captured',90),('Required documents',55),('Evidence verified',60),('Deadlines set',100),('Client information',40)])
    ready = (f'<section class="bg-surface border border-line rounded-lg p-6 grid gap-6 md:grid-cols-[200px_1fr]"><div><p class="text-xs font-bold uppercase tracking-wider text-muted">Readiness</p>'
             '<p class="font-serif text-[40px] leading-[48px] font-semibold text-ink tnum">68%</p><p class="text-xs text-muted">Operational completeness, not a likelihood of success. The firm sets the weights.</p></div>'
             f'<div class="flex flex-col gap-3">{rb}</div></section>')
    tasks = card('Tasks', table([('Task',''),('Owner',''),('Due',''),('Status',''),('Client sees',''),('Actions','w-24')], [
        [t1('Draft written statement'), person('MK','M. Karim'), '02 Dec', badge('In progress','info'), 'No', row_actions('Draft written statement', 'dlg-task-edit', 'dlg-task-del')],
        [t1('Review share transfer deed'), person('NJ','N. Jahan'), '30 Nov', badge('Under review','ai'), 'No', row_actions('Review share transfer deed', 'dlg-task-edit', 'dlg-task-del')],
        [t1('Obtain register of members extract'), person('FH','F. Hossain'), '28 Nov', badge('Overdue','bad'), 'No', row_actions('Obtain register of members extract', 'dlg-task-edit', 'dlg-task-del')],
        [t1('Collect signed board resolution'), 'Client', '03 Dec', badge('Awaiting client','warn'), 'Yes', row_actions('Collect signed board resolution', 'dlg-task-edit', 'dlg-task-del')]], '740px') +
        f'<div class="mt-3 flex justify-between gap-2">{btn("Add task","secondary","sm","plus",dialog="dlg-task")}{btn("All 12 tasks","ghost","sm","arrow-r","#matter-tasks")}</div>')
    doc = lambda i, n: f'<span class="inline-flex items-center gap-2 text-ink font-medium">{ic(i,"w-4 h-4")}{n}</span>'
    docs = card('Documents and evidence', table([('Document',''),('Version',''),('Source',''),('Status',''),('Visibility','')], [
        [doc('file','Share transfer deed.pdf'),'v2','WhatsApp chat (saved file)',badge('Received'),badge('Internal')],
        [doc('file','Memorandum & Articles.pdf'),'v1','Client portal',badge('Verified','ok'),badge('Client visible','info')],
        [doc('file','Legal opinion draft.docx'),'v3','Internal',badge('Under review','ai'),badge('Internal')],
        [doc('lock','Witness statement.pdf'),'v1','Internal',badge('Verified','ok'),badge('Restricted','bad')]], '640px') +
        f'<div class="mt-3 flex justify-between gap-2">{btn("Upload","secondary","sm","upload",dialog="dlg-upload")}{btn("All 18 documents","ghost","sm","arrow-r","#matter-docs")}</div>')
    nxt = ('<section class="bg-accent-subtle border border-accent rounded-lg p-5 flex flex-col gap-2"><p class="text-xs font-bold uppercase tracking-wider text-accent-text">Next hearing</p>'
           f'<p class="font-serif text-xl font-semibold text-ink">08 Dec 2026 · 10:30</p><p class="text-[13px] text-muted">High Court Division, Company Bench</p><span>{badge("Preparation checklist 4 of 7","warn")}</span>'
           f'<span>{btn("Open preparation","secondary","sm","arrow-r","#matter-hearings")}</span></section>')
    act_ = card('Client actions', f'<div class="p-4 rounded-md bg-raised flex flex-col gap-2"><span>{badge("Awaiting client · due 03 Dec","warn")}</span><p class="text-sm font-bold text-ink">Upload signed board resolution</p><p class="text-xs text-muted">Requested 26 Nov · viewed by client yesterday</p><span>{btn("Send reminder","secondary","sm","bell",toast="Reminder sent to Mahbub Kabir · portal and email")}</span></div>', 'New request', dialog='dlg-request')
    team = card('Matter team', '<ul class="flex flex-col gap-3">' + ''.join(f'<li>{person(a,n,r)}</li>' for a,n,r in [('NJ','Nusrat Jahan','Lead counsel · since 12 Oct'),('MK','Mehnaz Karim','Associate · since 14 Oct'),('LS','Labiba Sultana','Researcher · since 20 Nov'),('FH','Farid Hossain','Matter coordinator')]) + '</ul>', 'Manage', '#matter-team')
    feed = card('Recent activity', timeline([('AI assessment approved by Nusrat Jahan','Today, 09:40','bg-accent'),('Client viewed request: board resolution','Yesterday, 18:12','bg-accent'),('Status changed Assessment → Preparation','26 Nov · reason: assessment complete','bg-accent'),('Hearing added: 08 Dec, Company Bench','25 Nov · Farid Hossain','bg-accent')]), 'Audit trail', '#matter-activity')
    body = f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{ready}{tasks}{docs}</div><div class="flex flex-col gap-6">{nxt}{act_}{team}{feed}</div></div>'
    return matter_shell('matter', 0, '', body)

def ai():
    src = lambda s: f'<a href="#matter-docs" class="inline-flex items-center justify-center min-w-[24px] min-h-[24px] px-1.5 rounded bg-info-bg text-info text-xs font-bold no-underline" aria-label="Source {s}, open document">{s}</a>'
    head = page_head('AI legal assessment', 'Shareholder dispute — share transfer validity · MTR-2026-0142 · Version 3, generated today at 09:12',
                     badge('Draft · needs lawyer review','warn') + btn('Regenerate','secondary','md','refresh','#ai-start') + btn('Reject','secondary','md','x',dialog='dlg-ai-reject') + btn('Approve assessment','primary','md','check',dialog='dlg-ai-approve'))
    nt = note('AI-assisted draft, built only from documents you are allowed to open. It is not legal advice and the client cannot see it. Check every source before you rely on it.')
    summary = card('Matter summary', f'<p class="text-[15px] leading-7 text-ink">The client challenges the transfer of 12,000 shares recorded after the March 2026 board meeting, stating it was approved without a valid board resolution {src("S1")}. The transfer deed is signed by the transferor but the execution date is unclear {src("S2")}. The Articles restrict transfers to non-members without board consent {src("S3")}.</p>'
                   f'<div class="mt-4 flex flex-wrap gap-2">{badge("Issue: validity of share transfer","ai",False)}{badge("Issue: board authority","ai",False)}{badge("Issue: rectification of register","ai",False)}{badge("Practice: Corporate litigation","neutral",False)}{badge("Urgency: high, hearing in 9 days","bad",False)}</div>', 'Edit summary', dialog='dlg-ai-edit')
    refs = card('Suggested legal references', '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="p-3 rounded-md bg-raised flex flex-wrap gap-3 items-start"><span class="flex-1 min-w-[200px]"><span class="block text-sm font-bold text-ink">{r}</span><span class="block text-[13px] text-muted">{w}</span></span>{badge(s,tn,False)}</li>'
        for r, w, s, tn in [('Companies Act, 1994 — provisions on transfer of shares (section to verify)','Governs how a transfer is registered and when the company may refuse it.','Firm reference list','info'),
                            ('Companies Act, 1994 — rectification of the register of members (section to verify)','Relevant if the client asks the court to reverse the recorded transfer.','Firm reference list','info'),
                            ('Articles of Association — transfer restriction clause','Board consent is required for a transfer to a non-member.','Matter document S3','neutral')]) +
        '</ul><p class="mt-3 text-xs text-muted">Suggestions for research only. A lawyer confirms the current, applicable provision.</p>', 'Search knowledge', '#knowledge')
    nxt = card('Prepare next step', f'<div class="grid gap-4 md:grid-cols-[220px_1fr]">{field("Draft type","",kind="select",opts=["Client information request","Matter brief","Hearing note","Internal summary","Client update"],id_="ai-type")}'
               f'{field("Draft","Dear Mr. Kabir,\n\nTo prepare for the hearing on 8 December, please share: (1) the signed board resolution of March 2026, (2) a certified extract of the register of members, and (3) the 2025 trade licence. You can upload them in your client portal.",kind="textarea",id_="ai-draft")}</div>'
               f'<div class="mt-4 flex flex-wrap items-center gap-2 justify-end"><p class="flex-1 text-xs text-muted min-w-[220px]">Client-facing drafts are sent only after an authorised lawyer approves them.</p>{btn("Save draft","secondary",toast="Draft saved as AI version 3 · not visible to the client")}{btn("Send for approval","primary","md","arrow-r","#matter-updates",toast="Sent to Nusrat Jahan for approval")}</div>')
    miss = card('Missing information', '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="flex gap-2.5 items-start"><span class="{c}">{ic(i,"w-4 h-4")}</span><span><span class="block text-sm font-medium text-ink">{t}</span><span class="block text-xs text-muted">{s}</span></span></li>'
        for t, s, i, c in [('Signed board resolution (March 2026)','Requested from client · due 03 Dec','clock','text-warn'),('Register of members extract','Not received','alert','text-bad'),
                           ('Transfer deed execution date','Unclear in source S2','alert','text-warn'),('Memorandum & Articles','Verified','check','text-ok')]) +
        f'</ul><div class="mt-4">{btn("Add to client request","secondary","sm","plus",dialog="dlg-request")}</div>')
    risk = card('Risk and urgency signals', f'<div class="flex flex-col items-start gap-2">{badge("Hearing in 9 days, evidence incomplete","bad")}{badge("Deed execution date unclear","warn")}{badge("Two different transfer dates (S2, S4)","warn")}</div>')
    srcs = card('Sources used', '<ul class="flex flex-col gap-2">' + ''.join(f'<li class="flex items-center gap-2 text-[13px] text-ink">{src(s)}{n}</li>' for s, n in [('S1','WhatsApp screenshots, 12 Oct (text read by AI, checked)'),('S2','Share transfer deed.pdf, v2'),('S3','Memorandum & Articles.pdf'),('S4','Voice note transcript, 12 Oct')]) +
                '</ul><p class="mt-3 text-xs text-muted">Model and version are recorded for audit. Client data is not used to train models.</p>')
    sim = card('Similar past matters', '<ul class="flex flex-col gap-3">' + ''.join(f'<li><a href="#knowledge" class="inline-flex items-center min-h-[24px] text-sm font-bold text-accent-text hover:underline">{t}</a><span class="block text-xs text-muted">{s}</span></li>'
               for t, s in [('MTR-2024-0087 · Share transfer dispute','Matches issue tags, Company Bench, transfer restriction'),('Opinion: transfers without board consent','Knowledge library · 2025 · Corporate')]) + '</ul><p class="mt-3 text-xs text-muted">Match strength is a search signal, not a legal outcome.</p>')
    body = (head + tabs(MATTER_TABS, 4) + nt + f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{summary}{refs}{nxt}</div><div class="flex flex-col gap-6">{miss}{risk}{srcs}{sim}</div></div>')
    return shell('ai', 'AI Assistant', '<a href="#matters" class="hover:text-ink hover:underline">Matters</a> &nbsp;/&nbsp; <a href="#matter" class="hover:text-ink hover:underline">MTR-2026-0142</a> &nbsp;/&nbsp; AI assessment', body)

INTAKE_STEPS = ['Source and documents','Review AI extraction','Assign team','Complete details and verify']
INTAKE_HREF = ['#intake-start','#intake','#intake-team','#intake-verify']
def intake_steps(now, note_=''):
    return stepper([(l, 'done' if i < now else 'now' if i == now else '', note_ if i == now else '', INTAKE_HREF[i]) for i, l in enumerate(INTAKE_STEPS)])

def conf(level):
    return badge(f'{level} confidence', {'High':'ok','Medium':'warn','Low':'bad'}[level], False)
