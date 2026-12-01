from kit import *

def dashboard():
    """Role dashboards (SRS FR-085, §3.3). A segmented switcher shows the management, lead counsel, associate and
    legal operations views; relationship partners and compliance officers start on Client 360° and Compliance."""
    ROLES = [('mgmt','users','Management'),('lead','briefcase','Lead counsel'),('assoc','edit','Associate'),('ops','inbox','Legal operations')]
    seg = ('<fieldset class="min-w-0"><legend class="sr-only">Dashboard view</legend><div class="scroll"><div class="inline-flex w-max gap-1 p-1 rounded-md bg-raised border border-line">' + ''.join(
        f'<label class="shrink-0 inline-flex items-center gap-2 min-h-[40px] px-3 rounded text-sm whitespace-nowrap cursor-pointer text-muted hover:text-ink has-[:checked]:bg-accent has-[:checked]:text-accent-on has-[:checked]:font-bold has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-accent">'
        f'<input type="radio" name="dash-view" value="{k}" data-panel class="sr-only" {"checked" if k == "mgmt" else ""}>{ic(i,"w-4 h-4")}{l}</label>' for k, i, l in ROLES) + '</div></div></fieldset>')
    others = ('<p class="text-xs text-muted">Other roles start elsewhere: relationship partners on <a href="#clients" class="font-bold text-accent-text hover:underline">Client 360°</a>, '
              'compliance officers on <a href="#compliance" class="font-bold text-accent-text hover:underline">Compliance</a>.</p>')
    hero = (f'<section class="bg-surface border border-line rounded-xl p-6 md:p-8 flex flex-col gap-5">'
            '<div class="flex flex-wrap items-start justify-between gap-4"><div class="max-w-2xl"><p class="text-[13px] text-muted">Tuesday, 1 December 2026</p>'
            '<h1 class="mt-1 font-display text-[34px] leading-10 font-semibold text-ink">Good morning, Rahman</h1>'
            '<p class="mt-2 text-sm text-muted">9 matters need attention today. 3 hearings this week still have open preparation tasks.</p></div>'
            f'{btn("Export","secondary","md","download",dialog="dlg-export")}</div>'
            f'<div class="flex flex-col gap-2">{seg}{others}</div></section>')
    grid4 = lambda ks: '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*k[:5], href=k[5]) for k in ks) + '</div>'
    perm = '<p class="text-xs text-muted inline-flex items-center gap-1.5">' + ic('lock','w-3.5 h-3.5') + 'Counts and lists include only records you are allowed to open. All names and figures are sample data.</p>'
    linklist = lambda items: '<ul class="flex flex-col gap-2.5">' + ''.join(
        f'<li><a href="{h}" class="flex items-center gap-3 p-3 rounded-md bg-raised hover:bg-hover min-h-[44px]"><span class="text-accent">{ic(i)}</span><span class="flex-1 min-w-0"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{s}</span></span>{badge(b, tn)}</a></li>'
        for i, t, s, b, tn, h in items) + '</ul>'

    # ---------- shared pieces ----------
    hearings = ''.join(f'<li><a href="#matter-hearings" class="flex gap-3.5 rounded-md hover:bg-raised -m-1.5 p-1.5"><span class="flex flex-col items-center justify-center w-[52px] h-[56px] rounded-md bg-accent-subtle shrink-0"><span class="text-xs font-bold text-accent-text">{m}</span><span class="font-display text-xl font-semibold text-ink leading-6 tnum">{d}</span></span>'
                       f'<span class="flex flex-col items-start gap-1"><span class="text-sm font-bold text-ink">{t}</span><span class="text-xs text-muted">{c}</span>{badge(st,tone)}</span></a></li>'
                       for m, d, t, c, st, tone in [('DEC','01','Rupsha Foods — interim application','Labour Court, Dhaka · 10:30','Prep 2 of 6','bad'),
                                                    ('DEC','02','Padma Textiles — loan recovery','Artha Rin Adalat · 11:00','Awaiting client documents','warn'),
                                                    ('DEC','03','Jamuna Holdings — title suit','District Court · 09:30','Ready','ok')])
    hear = card('Hearings this week · 1–6 Dec', f'<ul class="flex flex-col gap-4">{hearings}</ul>', 'Open calendar', '#calendar')

    # ---------- management ----------
    ack = (f'<section class="bg-bad-bg border border-bad rounded-lg p-4 flex flex-col gap-3" aria-label="Needs acknowledgement"><div class="flex items-center gap-2"><span class="text-bad">{ic("alert")}</span>'
           '<h2 class="text-base font-bold text-ink mr-auto">Needs acknowledgement · 2</h2><a href="#notifications" class="text-sm font-bold text-accent-text hover:underline min-h-[44px] inline-flex items-center">All alerts</a></div><ul class="flex flex-col gap-2">' + ''.join(
           f'<li class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-surface"><a href="{h}" class="flex-1 min-w-[220px] hover:underline"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{s}</span></a>'
           f'{btn("Acknowledge","primary","sm","check",toast="Acknowledged · recorded with your name and time")}</li>' for t, s, h in [
           ('Hearing moved to 15 Jan','Jamuna Holdings · title suit · 5 min ago','#matter-hearings'),('Trade licence renewal overdue','Meghna Agro · escalated to management · yesterday','#compliance')]) + '</ul></section>')
    kpis = grid4([('gold','Active matters','128','+6 this month','briefcase','#matters'),('blue','Active clients','64','+3 this month','users','#clients'),
        ('sky','Hearings · next 7 days','14','3 not ready','calendar','#calendar'),('red','Overdue tasks','23','8 overdue more than 7 days','alert','#tasks'),
        ('gold','Awaiting client','17','5 past due date','clock','#matters'),('green','Compliance due · 30 days','21','4 overdue','shield','#compliance')])
    qa = ''.join(f'<a href="{h}" class="flex items-center gap-3 p-3 rounded-md bg-raised border border-line hover:border-line-strong"><span class="text-accent">{ic(i)}</span><span><span class="block text-sm font-bold text-ink">{l}</span><span class="block text-xs text-muted">{s}</span></span></a>'
                 for i, l, s, h in [('file','Summarise a matter','From documents and notes','#ai-start'),('search','Find relevant law','Acts, sections, precedents','#knowledge'),('edit','Draft a client request','Sent for lawyer approval','#ai'),('check','Missing checklist','What is still needed','#matter-docs')])
    ai = (f'<section class="h-full bg-surface border border-accent rounded-lg p-6 flex flex-col gap-4"><div class="flex flex-wrap items-center gap-2.5"><span class="text-accent">{ic("sparkles")}</span>'
          f'<span class="text-xs font-bold uppercase tracking-wider text-accent-text">AI legal assistant</span>{badge("Drafts need lawyer approval","ai")}</div>'
          '<h2 class="font-display text-[26px] leading-8 font-semibold text-ink">Prepare your next step in minutes</h2>'
          '<p class="text-sm text-muted max-w-xl">Summaries, missing documents, legal references and draft client requests, grounded in your matter files. Nothing reaches a client without approval.</p>'
          f'<div class="mt-auto grid gap-3 sm:grid-cols-2">{qa}</div></section>')
    rows = [[f'<a href="#matter" class="hover:underline">{t2(t,i)}</a>', badge(s,tn), person(a,n) if a!='—' else btn('Assign lead','danger','sm','user','#team-assign'), '<span class="whitespace-nowrap">'+d+'</span>', meter(p)] for t,i,s,tn,a,n,d,p in [
        ('Shareholder dispute','Meghna Agro Industries','Preparation','info','NJ','N. Jahan','08 Dec',68),('Loan recovery suit','Padma Textiles Ltd.','Awaiting client','warn','RH','R. Hasan','02 Dec',42),
        ('JV agreement review','Karnaphuli Shipping','Active','ok','TA','T. Ahmed','04 Dec',81),('Employment claim','Rupsha Foods PLC','Unassigned','bad','—','No lead yet','01 Dec',25),
        ('Land title rectification','Jamuna Holdings','Hearing scheduled','accent','NJ','N. Jahan','03 Dec',74)]]
    hi = card('High-attention matters', table([('Matter',''),('Stage',''),('Lead',''),('Next date',''),('Readiness','')], rows, '640px'), 'View all matters', '#matters')
    act = card('Recent activity', '<ol class="flex flex-col gap-3">' + ''.join(
        f'<li class="flex gap-3"><span class="mt-1.5 w-2 h-2 rounded-full {c} shrink-0"></span><a href="{h}" class="flex-1 hover:underline"><span class="block text-sm text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></a></li>' for t, w, c, h in [
        ('Nusrat Jahan approved AI assessment v3','Shareholder dispute · 09:40','bg-ai','#ai'),('Client uploaded the board resolution','Meghna Agro · 09:12','bg-info','#documents'),
        ('Matter MTR-2026-0163 created from intake','Rupsha Foods · 08:55','bg-accent','#matter'),('Supply agreement reassigned to Mehnaz Karim','Reason recorded · yesterday','bg-warn','#matter-team'),
        ('Trade licence renewal completed with evidence','Padma Textiles · yesterday','bg-ok','#compliance')]) + '</ol>', 'Audit log', '#settings-audit')
    capp = [('Arif Chowdhury','Associate',48),('Mehnaz Karim','Associate',71),('Nusrat Jahan','Senior Counsel',112),('Rafiq Hasan','Senior Associate',104),('Tanvir Ahmed','Counsel',86)]
    caprows = ''.join(f'<li><div class="flex flex-wrap items-baseline gap-2 mb-1.5"><span class="text-sm font-bold text-ink">{n}</span><span class="text-xs text-muted flex-1">{r}</span>'
                      + (badge('Over capacity','bad',False) if l > 100 else badge('Busy','warn',False) if l >= 80 else '') + f'<span class="text-xs font-bold tnum text-ink">{l}%</span></div>{bar(min(l,100), "bg-bad" if l > 100 else "bg-warn" if l >= 80 else "bg-info")}</li>'
                      for n, r, l in capp)
    cap = card('Team capacity', f'<ul class="flex flex-col gap-4">{caprows}</ul><p class="mt-4 text-xs text-muted">Listed alphabetically. Operational load from matters, tasks and hearings, never a performance score.</p>', 'Open Team & Capacity', '#team')
    comp = card('Compliance and renewal alerts', linklist([('shield','Trade licence renewal','Meghna Agro Industries','Overdue 2 days','bad','#compliance'),('shield','RJSC annual return','Karnaphuli Shipping','Due in 4 days','warn','#compliance'),
                                                           ('shield','Factory licence renewal','Padma Textiles','Due in 12 days','warn','#compliance')]), 'Open register', '#compliance')
    opp = card('Opportunities', linklist([('trend','Supply agreement with Delta Foods expires in 3 months','Meghna Agro · suggest a renewal review','For S. Rahman','info','#client'),
                                         ('trend','Second plant planned for 2027','Meghna Agro · licensing and land work likely','For S. Rahman','info','#client'),
                                         ('trend','IRC renewal for Rupsha Foods due 26 Dec','Offer to handle the filing','For R. Kabir','info','#compliance')]) +
               '<p class="mt-3 text-xs text-muted">Suggestions for relationship partners. Nothing is sent to a client automatically.</p>', 'Clients', '#clients')
    mgmt = (ack + kpis + f'<div class="grid gap-6 xl:grid-cols-3"><div class="xl:col-span-2">{ai}</div>{hear}</div>'
            f'<div class="grid gap-6 xl:grid-cols-3"><div class="xl:col-span-2">{hi}</div>{act}</div>'
            f'<div class="grid gap-6 lg:grid-cols-3">{cap}{comp}{opp}</div>')

    # ---------- lead counsel (sample: Nusrat Jahan) ----------
    lk = grid4([('gold','My matters','8','2 need attention','briefcase','#matters'),('sky','My hearings · 7 days','2','1 not ready','calendar','#calendar'),
                ('blue','Waiting for my approval','3','Oldest 2 days','check','#ai'),('red','Client actions overdue','1','Trade licence · Meghna Agro','clock','#matter-updates')])
    appr = card('Waiting for my approval', linklist([('sparkles','AI assessment v3 · Shareholder dispute','Draft · needs lawyer review','AI draft','ai','#ai'),
        ('message','Client update: hearing confirmed','Shareholder dispute · drafted by Mehnaz Karim','Client update','info','#matter-updates'),
        ('file','Written statement (draft)','Shareholder dispute · submitted by Mehnaz Karim','Review','warn','#matter-docs')]) +
        '<p class="mt-3 text-xs text-muted">Nothing reaches a client until you approve it.</p>')
    mym = card('My matters', table([('Matter',''),('Stage',''),('Next date',''),('Readiness','')], [
        [f'<a href="#matter" class="hover:underline">{t2(t,c)}</a>', badge(s,tn), f'<span class="whitespace-nowrap">{d}</span>', meter(p)] for t, c, s, tn, d, p in [
        ('Shareholder dispute','Meghna Agro','Preparation','info','08 Dec',68),('Land title rectification','Jamuna Holdings','Hearing scheduled','accent','03 Dec',74),('Supply agreement renewal','Meghna Agro','Client review','warn','18 Dec',55)]], '560px'), 'All 8', '#matters')
    lead = (f'<p class="text-xs text-muted">Lead counsel view · sample: Nusrat Jahan</p>' + lk + f'<div class="grid gap-6 xl:grid-cols-3"><div class="xl:col-span-2 flex flex-col gap-6">{appr}{mym}</div>{hear}</div>')

    # ---------- associate (sample: Mehnaz Karim) ----------
    ak = grid4([('gold','My tasks','9','3 due today','check','#tasks'),('red','Overdue','1','Obtain register extract','alert','#tasks'),
                ('blue','Submitted for review','2','Waiting for Nusrat Jahan','clock','#matter-docs'),('sky','Assigned matters','5','2 hearings this month','briefcase','#matters')])
    mt = card('My tasks today', '<ul class="flex flex-col gap-4">' + ''.join(
        f'<li class="flex items-start gap-3"><input type="checkbox" class="mt-1 w-4 h-4 accent-[var(--accent)]" aria-label="Mark done: {t}" data-toast="Task marked done · recorded in the matter activity"><span class="flex-1"><span class="block text-sm font-medium text-ink">{t}</span><span class="block text-xs text-muted">{c}</span></span>{badge(p,tn)}</li>'
        for t, c, p, tn in [('Draft written statement','Shareholder dispute · due 2 Dec','High','bad'),('Research: rectification of register','Shareholder dispute · due today','Medium','warn'),('Prepare hearing bundle index','Title suit · due 3 Dec','Medium','warn')]) + '</ul>', 'All tasks', '#tasks')
    sub = card('Submitted for review', linklist([('file','Written statement (draft v2)','Sent to Nusrat Jahan · yesterday','Under review','ai','#matter-docs'),
                                                ('message','Client update: hearing confirmed','Sent to Nusrat Jahan · today','Under review','ai','#matter-updates')]) +
              '<p class="mt-3 text-xs text-muted">You draft and research; a lead counsel approves anything that reaches a client.</p>')
    assoc = (f'<p class="text-xs text-muted">Associate view · sample: Mehnaz Karim</p>' + ak + f'<div class="grid gap-6 xl:grid-cols-3"><div class="xl:col-span-2 flex flex-col gap-6">{mt}{sub}</div>{ai}</div>')

    # ---------- legal operations (sample: Farid Hossain) ----------
    ok_ = grid4([('gold','New intake requests','4','2 from the client portal','inbox','#intake-queue'),('blue','Incomplete matters','6','Missing mandatory fields','briefcase','#matters'),
                 ('red','Overdue operational actions','5','Document chasing, dates','clock','#tasks'),('sky','Data-quality issues','7','Duplicates and missing data','alert','#clients')])
    iq = card('Intake queue', linklist([('inbox','Request from Rupsha Foods','Client portal · 20 min ago','New','info','#intake-queue'),
        ('image','WhatsApp screenshot · Delta Technologies','Uploaded by Farid Hossain · 1 h ago','AI read','ai','#intake'),('message','Pasted email · Padma Textiles','Possible duplicate of INT-2026-0381','Check duplicate','warn','#intake-email')]), 'Open queue', '#intake-queue')
    dq = card('Data-quality issues', linklist([('users','2 possible duplicate clients','Meghna Agro / Meghna Agro Industries','Review','warn','#clients'),
        ('briefcase','3 matters without a next date','Corporate · Banking','Fix','warn','#matters'),('building','2 clients missing registration number','Delta Technologies, Rahim Agro','Fix','warn','#clients')]), 'Clients', '#clients')
    oa = card('Overdue operational actions', linklist([('clock','Chase bank statements','Loan recovery suit · 6 days overdue','Overdue','bad','#matter-updates'),
        ('clock','File vakalatnama copy','Title suit · 2 days overdue','Overdue','bad','#tasks')]), 'Tasks', '#tasks')
    ops = (f'<p class="text-xs text-muted">Legal operations view · sample: Farid Hossain</p>' + ok_ + f'<div class="grid gap-6 xl:grid-cols-3"><div class="xl:col-span-2 flex flex-col gap-6">{iq}{oa}</div>{dq}</div>')

    panes = ''.join(f'<div data-panel-of="dash-view" data-panel-key="{k}" {"" if k == "mgmt" else "hidden"} class="flex flex-col gap-6">{h}</div>' for k, h in [('mgmt',mgmt),('lead',lead),('assoc',assoc),('ops',ops)])
    body = hero + panes + perm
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
            '<h1 class="font-display text-[32px] leading-10 font-semibold text-ink">Shareholder dispute — share transfer validity</h1><div class="flex flex-wrap gap-x-5 gap-y-1 text-[13px] text-muted">'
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
             '<p class="font-display text-[40px] leading-[48px] font-semibold text-ink tnum">68%</p><p class="text-xs text-muted">Operational completeness, not a likelihood of success. The firm sets the weights.</p></div>'
             f'<div class="flex flex-col gap-3">{rb}</div></section>')
    tasks = card('Tasks', table([('Task',''),('Owner',''),('Due',''),('Status',''),('Client sees',''),('Actions','w-24')], [
        [t1('Draft written statement'), person('MK','M. Karim'), '02 Dec', badge('In progress','info'), 'No', row_actions('Draft written statement', 'dlg-task-edit', 'dlg-task-cancel')],
        [t1('Review share transfer deed'), person('NJ','N. Jahan'), '30 Nov', badge('Under review','ai'), 'No', row_actions('Review share transfer deed', 'dlg-task-edit', 'dlg-task-cancel')],
        [t1('Obtain register of members extract'), person('FH','F. Hossain'), '28 Nov', badge('Overdue','bad'), 'No', row_actions('Obtain register of members extract', 'dlg-task-edit', 'dlg-task-cancel')],
        [t1('Collect signed board resolution'), 'Client', '03 Dec', badge('Awaiting client','warn'), 'Yes', row_actions('Collect signed board resolution', 'dlg-task-edit', 'dlg-task-cancel')]], '740px') +
        f'<div class="mt-3 flex justify-between gap-2">{btn("Add task","secondary","sm","plus",dialog="dlg-task")}{btn("All 12 tasks","ghost","sm","arrow-r","#matter-tasks")}</div>')
    doc = lambda i, n: f'<span class="inline-flex items-center gap-2 text-ink font-medium">{ic(i,"w-4 h-4")}{n}</span>'
    docs = card('Documents and evidence', table([('Document',''),('Version',''),('Source',''),('Status',''),('Visibility','')], [
        [doc('file','Share transfer deed.pdf'),'v2','WhatsApp chat (saved file)',badge('Received'),badge('Internal')],
        [doc('file','Memorandum & Articles.pdf'),'v1','Client portal',badge('Verified','ok'),badge('Client visible','info')],
        [doc('file','Legal opinion draft.docx'),'v3','Internal',badge('Under review','ai'),badge('Internal')],
        [doc('lock','Witness statement.pdf'),'v1','Internal',badge('Verified','ok'),badge('Restricted','bad')]], '640px') +
        f'<div class="mt-3 flex justify-between gap-2">{btn("Upload","secondary","sm","upload",dialog="dlg-upload")}{btn("All 18 documents","ghost","sm","arrow-r","#matter-docs")}</div>')
    nxt = ('<section class="bg-accent-subtle border border-accent rounded-lg p-5 flex flex-col gap-2"><p class="text-xs font-bold uppercase tracking-wider text-accent-text">Next hearing</p>'
           f'<p class="font-display text-xl font-semibold text-ink">08 Dec 2026 · 10:30</p><p class="text-[13px] text-muted">High Court Division, Company Bench</p><span>{badge("Preparation checklist 4 of 7","warn")}</span>'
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
    vers = card('Version history', '<ol class="flex flex-col gap-3">' + ''.join(
        f'<li class="p-3 rounded-md {"bg-accent-subtle border border-accent" if cur else "bg-raised"} flex flex-col gap-1.5"><div class="flex flex-wrap items-center gap-2"><span class="text-sm font-bold text-ink mr-auto">{v}{" · current" if cur else ""}</span>{badge(s, tn)}</div>'
        f'<span class="text-xs text-muted">{w}</span><span class="text-xs text-muted">{why}</span>' + ('' if cur else f'<span>{btn("Compare with v3","ghost","sm","refresh",dialog="dlg-ai-compare")}</span>') + '</li>'
        for v, s, tn, w, why, cur in [
            ('v3','Draft · needs review','warn','Today 09:12 · generated for Nusrat Jahan','Sources S1–S4 · model recorded',True),
            ('v2','Rejected','bad','25 Nov · rejected by Nusrat Jahan','Reason: wrong transfer date · sources S1–S3',False),
            ('v1','Needs clarification','warn','22 Nov · not enough sources','Asked for the share transfer deed and board minutes',False)]) +
        '</ol><p class="mt-3 text-xs text-muted">Every version keeps its sources, reviewer and status. Human edits are stored separately from the AI text.</p>')
    body = (head + tabs(MATTER_TABS, 4) + nt + f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{summary}{refs}{nxt}</div><div class="flex flex-col gap-6">{vers}{miss}{risk}{srcs}{sim}</div></div>')
    return shell('ai', 'AI Assistant', '<a href="#matters" class="hover:text-ink hover:underline">Matters</a> &nbsp;/&nbsp; <a href="#matter" class="hover:text-ink hover:underline">MTR-2026-0142</a> &nbsp;/&nbsp; AI assessment', body)

INTAKE_STEPS = ['Source and documents','Review AI extraction','Assign team','Complete details and verify']
INTAKE_HREF = ['#intake-start','#intake','#intake-team','#intake-verify']
def intake_steps(now, note_=''):
    return stepper([(l, 'done' if i < now else 'now' if i == now else '', note_ if i == now else '', INTAKE_HREF[i]) for i, l in enumerate(INTAKE_STEPS)])

def conf(level):
    return badge(f'{level} confidence', {'High':'ok','Medium':'warn','Low':'bad'}[level], False)
