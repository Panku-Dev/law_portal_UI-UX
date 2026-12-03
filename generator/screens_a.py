from kit import *

def dashboard():
    """Dashboard (SRS FR-085) as in the concept walkthrough's "Legal Operations Dashboard". Its two firm roles:
    Firm Management and Lawyer / Associate (clients use the portal). A small "View as" select in the hero switches them."""
    ROLES = [('mgmt','users','Firm Management'),('lawyer','briefcase','Lawyer / Associate')]
    view_as = ('<div class="relative z-10 flex justify-end px-4 pt-4 md:p-0 md:absolute md:top-4 md:right-8"><label class="inline-flex items-center gap-2 text-xs text-side-ink">View as'
               '<span class="relative inline-flex items-center"><select name="dash-view" data-panel class="h-11 md:h-8 pl-3 pr-8 rounded-md bg-side border border-side-line text-xs font-bold text-white appearance-none cursor-pointer hover:border-line-strong">'
               + ''.join(f'<option value="{k}"{" selected" if k == "mgmt" else ""}>{l}</option>' for k, _, l in ROLES) +
               f'</select><span class="pointer-events-none absolute right-2 text-side-muted">{ic("chev-d","w-4 h-4")}</span></span></label></div>')
    # Hero (concept walkthrough): full-width photo band with greeting, firm motto and values. Dark in both themes.
    # White-label: firm name, tagline, motto, values and photo all come from Branding (data-firm-*), never hard-coded.
    hero = ('<section class="hero relative -mx-4 md:-mx-8 -mt-6 overflow-hidden" aria-labelledby="dash-hello">'
            '<span class="hero-photo hero-img" aria-hidden="true"></span>'
            + view_as +
            '<div class="hero-glow relative px-4 md:px-8 pt-4 md:pt-14 pb-28 md:pb-32 min-h-[340px] lg:min-h-[440px]">'
            '<div class="max-w-[400px]"><h1 id="dash-hello"><span class="block text-2xl md:text-[28px] leading-9 font-normal text-side-ink">Good morning,</span> '
            '<span class="block font-display text-[40px] leading-[48px] md:text-[52px] md:leading-[60px] font-bold text-white">Rahman Kabir</span></h1>'
            '<p class="mt-2 text-base md:text-lg text-side-ink">Here’s what’s happening at <span data-firm-name>Your Firm</span> today.</p>'
            '<figure class="mt-8"><blockquote class="flex gap-3"><span class="font-display text-3xl leading-7 font-bold text-side-active-ink" aria-hidden="true">“</span>'
            '<p class="max-w-[290px] text-balance text-sm leading-8 italic tracking-[0.14em] text-side-active-ink"><span data-firm-motto>Legal excellence for a brighter Bangladesh.</span>”</p></blockquote>'
            '<span class="mt-3 ml-1 block w-8 h-0.5 bg-accent" aria-hidden="true"></span></figure>'
            '</div>'
            '<div class="hidden xl:flex absolute top-16 left-[42%] flex-col gap-6">'
            '<p class="text-sm leading-8 uppercase tracking-[0.4em] text-side-active-ink" data-firm-values><span class="block">People</span><span class="block">Perspective</span><span class="block">Progress</span></p>'
            '<span class="block w-10 h-0.5 bg-accent" aria-hidden="true"></span>'
            '<p><span class="block font-display text-lg tracking-[0.08em] text-side-active-ink" data-firm-name>Your Firm</span>'
            '<span class="block mt-1 max-w-[260px] text-xs leading-6 uppercase tracking-[0.25em] text-side-ink" data-firm-tagline>Legal Operations Platform</span></p></div></div></section>')
    chev = f'<span class="inline-flex items-center justify-center w-9 h-9 rounded-full border border-line-strong text-muted shrink-0" aria-hidden="true">{ic("chev-r","w-4 h-4")}</span>'
    PRIO = {'High': 'bad', 'Medium': 'info', 'Low': 'ok'}   # priority colours as in the concept walkthrough

    # ---------- AI assistant banner (same for both roles) ----------
    ai_tile = lambda t, i, l, sub, h: (f'<a href="{h}" class="tile tint-{t} flex items-center gap-3.5 p-4 min-h-[80px] rounded-xl border transition-colors {FOCUS}">'
                                       f'<span class="tint-text shrink-0">{ic(i,"w-8 h-8")}</span><span class="min-w-0"><span class="block text-sm font-bold text-ink">{l}</span>'
                                       f'<span class="block text-xs tint-text">{sub}</span></span></a>')
    ai_tiles = ''.join(ai_tile(*x) for x in [('violet','file','Analyze Matter','Get instant insights','#ai-start'),('info','scale','Find Relevant Law','Search cases and laws','#knowledge'),
                                              ('ok','edit','Draft Note','Create with AI','#ai'),('rose','check','Missing Checklist','Find what’s missing','#matter-docs')])
    ai_banner = ('<section class="ai-banner relative overflow-hidden border border-line rounded-xl p-5 sm:p-6 md:p-8 grid gap-6 lg:grid-cols-[minmax(0,1fr)_minmax(0,500px)] items-center">'
                 '<span class="ai-orb absolute hidden md:block w-[280px] h-[280px] left-[38%] -top-20" aria-hidden="true"></span><span class="ai-flare absolute hidden md:block w-10 h-10 left-[41%] top-[14px]" aria-hidden="true"></span>'
                 '<div class="relative flex flex-col items-start gap-3"><p class="text-xs font-bold uppercase tracking-[0.25em] text-ink"><span data-firm-name>Your Firm</span> AI assistant</p>'
                 '<h2 class="font-display text-[28px] leading-9 md:text-[36px] md:leading-[44px] font-bold text-ink">Your Intelligent<br>Legal Companion</h2>'
                 '<p class="text-[15px] leading-6 text-muted max-w-[420px]">Get quick insights, draft documents, find relevant laws and stay ahead in your matters. Drafts always need lawyer approval.</p>'
                 '<a href="#ai-start" class="mt-2 inline-flex items-center gap-2 h-11 px-5 rounded-md bg-accent text-accent-on hover:bg-accent-hover text-sm font-bold">Try AI Assistant' + ic('arrow-r','w-4 h-4') + '</a></div>'
                 f'<div class="ai-tray relative grid gap-3 sm:grid-cols-2 p-3 rounded-xl border border-line">{ai_tiles}</div></section>')

    # ---------- section builders ----------
    def kpis(items):
        return '<div class="grid gap-3 sm:gap-4 grid-cols-2 xl:grid-cols-4">' + ''.join(stat_tile(*k) for k in items) + '</div>'

    def recent(items):
        return panel('Recent Matters', '<div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">' + ''.join(matter_card(*m) for m in items) + '</div>', 'View All', '#matters', pad='')

    def hearings(items):
        rows = ''.join(
            f'<li><a href="#matter-hearings" class="flex items-center gap-3 sm:gap-4 p-3 rounded-lg hover:bg-raised {FOCUS}">'
            f'<span class="tint-chip tint-{tn} flex flex-col items-center justify-center w-14 h-16 rounded-lg shrink-0"><span class="font-display text-2xl leading-7 font-semibold text-ink tnum">{d}</span><span class="text-xs font-bold uppercase">{m}</span></span>'
            f'<span class="flex-1 min-w-0"><span class="block text-sm font-bold text-ink">{c}</span><span class="block text-xs text-muted">{t}</span>'
            f'<span class="mt-1.5 flex flex-wrap gap-x-4 gap-y-1 text-xs text-muted"><span class="inline-flex items-center gap-1.5">{ic("clock","w-3.5 h-3.5")}{tm}</span><span class="inline-flex items-center gap-1.5">{ic("pin","w-3.5 h-3.5")}{ct}</span></span></span>{chev}</a></li>'
            for d, m, c, t, tm, ct, tn in items)
        return panel('Upcoming Hearings', f'<ul class="flex flex-col divide-y divide-line">{rows}</ul>', 'View All', '#calendar', pad='p-2')

    def tasks(items):
        rows = ''.join(
            f'<li class="flex items-center gap-3 py-3 first:pt-0 last:pb-0"><label class="-m-3 w-11 h-11 inline-flex items-center justify-center shrink-0 cursor-pointer"><input type="checkbox" {"checked" if done else ""} class="w-5 h-5 accent-[var(--accent)]" aria-label="Mark done: {t}" data-toast="Task marked done · recorded in the matter activity"></label>'
            f'<span class="flex-1 min-w-0"><span class="block text-sm font-medium text-ink">{t}</span><span class="block text-xs text-muted">{c}</span></span>{badge(p, PRIO[p], False)}'
            f'<button type="button" aria-label="Task actions: {t}" data-dialog="dlg-task-edit" aria-haspopup="dialog" class="-mr-2 w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:text-ink hover:bg-raised shrink-0 {FOCUS}">'
            f'<svg class="w-5 h-5" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><circle cx="12" cy="5" r="1.6"/><circle cx="12" cy="12" r="1.6"/><circle cx="12" cy="19" r="1.6"/></svg></button></li>'
            for t, c, p, done in items)
        return panel('Tasks For Today', f'<ul class="divide-y divide-line">{rows}</ul>', 'View All', '#tasks', pad='p-4 sm:p-5')

    def team(items):
        cards = ''.join(
            f'<li><a href="#team-member" class="tint-{tn} flex flex-col gap-3 h-full p-4 rounded-xl bg-surface border border-line hover:border-line-strong transition-colors {FOCUS}">'
            f'<span class="flex items-center gap-3">{avatar(a,"w-11 h-11 text-sm")}<span class="min-w-0"><span class="block text-sm font-bold text-ink">{n}</span><span class="block text-xs text-muted">{r}</span></span></span>'
            f'<span class="flex items-baseline gap-2"><span class="font-display text-2xl leading-8 font-semibold text-ink tnum">{l}%</span><span class="text-xs text-muted">Workload</span></span>'
            f'<span role="meter" aria-label="Workload for {n}" aria-valuenow="{l}" aria-valuemin="0" aria-valuemax="100" class="block h-2 rounded-full bg-raised overflow-hidden"><span class="tint-fill block h-full rounded-full" style="width:{l}%"></span></span>'
            f'<span class="text-xs text-muted"><span class="font-bold text-ink tnum">{m}</span> active matters</span></a></li>' for a, n, r, l, m, tn in items)
        return panel('Team Resource Update', f'<ul class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">{cards}</ul>'
                     '<p class="text-xs text-muted">Operational workload, never a performance score.</p>', 'View Team', '#team', 'Current workload and active matters', pad='')

    quick = panel('Quick Actions', '<div class="grid gap-3 grid-cols-2 xl:grid-cols-4">' + ''.join(
        (f'<button type="button" data-dialog="{d}" aria-haspopup="dialog"' if d else f'<a href="{h}"') +
        f' class="tile tint-{TINT[t]} flex items-center gap-3 w-full p-3 sm:p-4 min-h-[64px] rounded-xl border text-left transition-colors {FOCUS}">'
        f'<span class="tint-chip inline-flex items-center justify-center w-10 h-10 rounded-lg shrink-0">{ic(i)}</span><span class="flex-1 min-w-0 text-sm font-bold text-ink">{l}</span>'
        f'<span class="hidden sm:inline text-muted">{ic("arrow-r","w-4 h-4")}</span>' + ('</button>' if d else '</a>')
        for t, i, l, h, d in [('gold','plus','New Matter','#intake-start',None),('violet','users','Add Client',None,'dlg-client'),
                              ('blue','upload','Upload Document',None,'dlg-upload'),('rose','calendar','Schedule Hearing',None,'dlg-event')]) + '</div>', pad='')

    comp = panel('Compliance & Renewal Alerts', '<ul class="grid gap-4 md:grid-cols-3">' + ''.join(
        f'<li><a href="#compliance" class="tile tint-{tn} flex items-center gap-4 h-full p-4 rounded-xl border transition-colors {FOCUS}">'
        f'<span class="tint-chip inline-flex items-center justify-center w-11 h-11 rounded-full shrink-0">{ic("bell")}</span>'
        f'<span class="flex-1 min-w-0"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{c}</span><span class="mt-2 block">{badge(b,tn,False)}</span></span>{chev}</a></li>'
        for t, c, b, tn in [('Trade Licence Renewal','Meghna Agro Industries','Due in 7 days','bad'),('NBR Filing Due','Rahim Agro Ltd.','Due in 14 days','warn'),
                            ('Environment Clearance','Jamuna Holdings','Due in 28 days','info')]) + '</ul>', 'View All', '#compliance', pad='')

    # ---------- the two roles of the concept walkthrough ----------
    # Firm Management: the whole firm, with Team Resource Update. Lawyer / Associate: own matters, hearings and tasks;
    # no team section (team capacity is a management-only module in the walkthrough).
    NJ = ('NJ', 'Nusrat Jahan')
    mgmt = dict(
        kpis=[('gold','Active Matters','128','12% from last month','briefcase','#matters','up','ok'),('blue','Active Clients','64','6% from last month','users','#clients','up','ok'),
              ('violet','Upcoming Hearings','14','25% from last week','calendar','#calendar','down','bad'),('green','Pending Tasks','23','8% from yesterday','check','#tasks','up','ok')],
        matters=[('Meghna Agro Industries','Shareholder Dispute','MTR-2026-0142','Active','ok','08 Dec 2026',NJ),
                 ('Delta Technologies Ltd.','Contract Review','MTR-2026-0171','Active','ok','10 Dec 2026',('RH','Rafiq Hasan')),
                 ('Jamuna Holdings','Land Dispute','MTR-2026-0118','Active','ok','15 Jan 2027',NJ),
                 ('Rahim Agro Ltd.','Regulatory Compliance','MTR-2026-0170','In Progress','warn','18 Dec 2026',('MK','Mehnaz Karim'))],
        hearings=[('08','Dec','Meghna Agro Industries','Shareholder Dispute','10:30 AM','High Court Division','accent'),
                  ('10','Dec','Delta Technologies Ltd.','Contract Review','11:00 AM','District Court, Dhaka','violet'),
                  ('15','Jan','Jamuna Holdings','Land Dispute','10:00 AM','District Court, Narayanganj','info')],
        tasks=[('Review draft agreement','Delta Technologies Ltd.','High',False),('Call with client','Rahim Agro Ltd.','Medium',True),
               ('Prepare hearing notes','Meghna Agro Industries','High',False),('Check compliance documents','Jamuna Holdings','Low',False)],
        team=[('NJ','Nusrat Jahan','Lead Counsel',78,12,'accent'),('RH','Rafiq Hasan','Senior Associate',65,9,'info'),
              ('MK','Mehnaz Karim','Associate',58,7,'violet'),('AC','Arif Chowdhury','Associate',42,5,'ok')])
    lawyer = dict(
        kpis=[('gold','Active Matters','12','8% from last month','briefcase','#matters','up','ok'),('blue','Active Clients','9','5% from last month','users','#clients','up','ok'),
              ('violet','Upcoming Hearings','3','1 more than last week','calendar','#calendar','up','ok'),('green','Pending Tasks','6','2 fewer than yesterday','check','#tasks','down','ok')],
        matters=[('Meghna Agro Industries','Shareholder Dispute','MTR-2026-0142','Active','ok','08 Dec 2026',NJ),
                 ('Jamuna Holdings','Land Dispute','MTR-2026-0118','Active','ok','15 Jan 2027',NJ),
                 ('Meghna Agro Industries','Supply Agreement Renewal','MTR-2026-0098','In Progress','warn','05 Jan 2027',NJ),
                 ('Karnaphuli Shipping','Joint Venture Review','MTR-2026-0131','Active','ok','22 Dec 2026',NJ)],
        hearings=[('08','Dec','Meghna Agro Industries','Shareholder Dispute','10:30 AM','High Court Division','accent'),
                  ('22','Dec','Karnaphuli Shipping','Joint Venture Review','11:30 AM','Commercial Court, Chattogram','violet'),
                  ('15','Jan','Jamuna Holdings','Land Dispute','10:00 AM','District Court, Narayanganj','info')],
        tasks=[('Review written statement draft','Meghna Agro Industries','High',False),('Prepare hearing notes','Meghna Agro Industries','High',False),
               ('Call with client','Karnaphuli Shipping','Medium',True),('Check title documents','Jamuna Holdings','Low',False)],
        team=None)

    def view(d):
        top = kpis(d['kpis'])
        rest = (ai_banner + recent(d['matters']) + f'<div class="grid gap-6 xl:grid-cols-2">{hearings(d["hearings"])}{tasks(d["tasks"])}</div>'
                + (team(d['team']) if d['team'] else '') + quick + comp)
        return top, rest

    views = [('mgmt',) + view(mgmt), ('lawyer',) + view(lawyer)]
    pane = lambda k, h, cls: f'<div data-panel-of="dash-view" data-panel-key="{k}" {"" if k == "mgmt" else "hidden"} class="{cls}">{h}</div>'
    top = '<div class="relative z-10 -mt-24 md:-mt-28">' + ''.join(pane(k, t, '') for k, t, _ in views) + '</div>'
    rest = ''.join(pane(k, r, 'flex flex-col gap-8') for k, _, r in views)
    return shell('dashboard', 'Dashboard', 'Dashboard', hero + top + rest)

def matters():
    fl = filt('Practice area',['Practice: All']+PRACTICE_NAMES) + filt('Lead lawyer',['Lead: Anyone','N. Jahan','R. Hasan','T. Ahmed','M. Karim','F. Akter','Unassigned']) + \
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
    body = (page_head('Matters','128 active, 358 closed and archived. Every active matter has one accountable owner.', layout_toggle(MATTER_LAYOUTS,'List','Matter layout')+btn('Export','secondary','md','download',dialog='dlg-export')+btn('New matter','primary','md','plus','#intake-start')) +
            pills(['All · 128','Active · 74','Awaiting client · 17','Hearing scheduled · 14','On hold · 6','Closed and archived']) +
            f'<div class="flex flex-wrap items-center gap-2"><div class="w-full sm:w-72">{field("Search matters","",ph="Matter, client or ID",icon="search",id_="q-matters")}</div><div class="flex flex-wrap gap-2 sm:mt-5">{fl}</div>'
            f'<div class="flex gap-2 sm:ml-auto sm:mt-5">{btn("Save view","ghost","sm","plus",dialog="dlg-saveview")}</div></div>' + tbl)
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
    unlink = lambda t: (f'<button type="button" aria-label="Remove link: {E(t)}" title="Remove link" data-dialog="dlg-unlink" aria-haspopup="dialog" '
                        f'class="shrink-0 w-11 h-11 md:w-10 md:h-10 inline-flex items-center justify-center rounded-md text-muted hover:text-ink hover:bg-hover focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent">{ic("x","w-4 h-4")}</button>')
    kn = card('Linked knowledge', '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="p-3 rounded-md bg-raised flex gap-2 items-start"><div class="flex-1 min-w-0 flex flex-col gap-1.5">'
        f'<a href="#knowledge-record" class="inline-flex items-center min-h-[24px] text-sm font-bold text-ink hover:underline hover:text-accent-text">{E(t)}</a>'
        f'<div class="flex flex-wrap gap-1.5">{badge(k,"neutral",False)}{badge("Internal")}</div>'
        f'<p class="text-[13px] text-ink">“{E(why)}”</p><p class="text-xs text-muted">{E(who)}</p></div>{unlink(t)}</li>'
        for t, k, why, who in [
            ('MTR-2024-0087 · Share transfer dispute','Archived matter · Settled 2024','Same transfer restriction and remedy.','Linked by Nusrat Jahan · 28 Nov · from Knowledge'),
            ('Opinion: transfers to non-members without board consent','Legal opinion · 2025','Board consent point for the written statement.','Added by Farid Hossain at intake · 12 Oct')]) +
        '</ul><p class="mt-3 text-xs text-muted">Past work used as reference. Internal only: the client never sees linked knowledge. Links count towards knowledge reuse reports.</p>',
        'Search knowledge', '#knowledge')
    feed = card('Recent activity', timeline([('AI assessment approved by Nusrat Jahan','Today, 09:40','bg-accent'),('Client viewed request: board resolution','Yesterday, 18:12','bg-accent'),('Status changed Assessment → Preparation','26 Nov · reason: assessment complete','bg-accent'),('Hearing added: 08 Dec, Company Bench','25 Nov · Farid Hossain','bg-accent')]), 'Audit trail', '#matter-activity')
    body = f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{ready}{tasks}{docs}</div><div class="flex flex-col gap-6">{nxt}{act_}{team}{kn}{feed}</div></div>'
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
