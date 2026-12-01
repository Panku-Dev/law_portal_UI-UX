from kit import *

EV = {'hearing':('bg-accent-subtle border-accent','text-accent-text','Hearing'),'deadline':('bg-bad-bg border-bad','text-bad','Filing deadline'),
      'meeting':('bg-info-bg border-info','text-info','Client meeting'),'compliance':('bg-ok-bg border-ok','text-ok','Compliance'),'leave':('bg-raised border-line-strong','text-muted','Leave')}

EVH = {'hearing':'#matter-hearings','deadline':'#tasks','meeting':'#client','compliance':'#compliance','leave':'#team-calendar'}

def ev(kind, time, title, sub):
    bg, fg, lab = EV[kind]
    return (f'<a href="{EVH[kind]}" class="block rounded-md border-l-[3px] {bg} px-2.5 py-2 hover:brightness-110"><span class="block text-xs font-bold {fg}">{time} · {lab}</span>'
            f'<span class="block text-[13px] font-bold text-ink leading-tight">{title}</span><span class="block text-xs text-muted leading-tight">{sub}</span></a>')

def calendar():
    days = [('Mon','30 Nov',[ev('meeting','10:00','Quarterly review','Meghna Agro · S. Rahman'),ev('compliance','All day','RJSC return docs due','Karnaphuli Shipping')]),
            ('Tue','1 Dec',[ev('hearing','10:30','Interim application','Rupsha Foods · Labour Court'),ev('deadline','17:00','Reply to show-cause','BRB Cables · NBR')]),
            ('Wed','2 Dec',[ev('hearing','11:00','Loan recovery','Padma Textiles · Artha Rin Adalat'),ev('meeting','15:00','Witness preparation','Jamuna Holdings')]),
            ('Thu','3 Dec',[ev('hearing','09:30','Title suit','Jamuna Holdings · District Court'),ev('deadline','12:00','Board resolution due','Meghna Agro · client action')]),
            ('Fri','4 Dec',[ev('meeting','11:00','JV term sheet call','Karnaphuli Shipping'),ev('leave','All day','Tanvir Ahmed on leave','Team calendar')]),
            ('Sat','5 Dec',[]),('Sun','6 Dec',[ev('compliance','All day','Fire licence check','Padma Textiles')])]
    cols = ''.join(f'<div class="flex flex-col gap-2 min-w-[150px]"><div class="pb-2 border-b {"border-accent" if d=="1 Dec" else "border-line"}"><span class="block text-xs text-muted">{w}</span><span class="block text-base font-bold {"text-accent-text" if d=="1 Dec" else "text-ink"}">{d}</span></div>'
                   + (''.join(evs) if evs else '<p class="text-xs text-muted py-2">Nothing scheduled</p>') + '</div>' for w, d, evs in days)
    legend = ''.join(f'<span class="inline-flex items-center gap-1.5 text-xs text-muted"><span class="w-2.5 h-2.5 rounded-sm border-l-[3px] {EV[k][0]}"></span>{EV[k][2]}</span>' for k in EV)
    week = (f'<section class="bg-surface border border-line rounded-lg p-4"><div class="flex flex-wrap items-center gap-2 mb-4">'
            f'<button type="button" aria-label="Previous week" data-toast="Showing 23 – 29 Nov 2026" class="w-10 h-10 rounded-md border border-line inline-flex items-center justify-center text-muted">{ic("chev-l","w-4 h-4")}</button>'
            f'<button type="button" aria-label="Next week" data-toast="Showing 7 – 13 Dec 2026" class="w-10 h-10 rounded-md border border-line inline-flex items-center justify-center text-muted">{ic("chev-r","w-4 h-4")}</button>'
            f'<h2 class="font-serif text-xl font-semibold text-ink mr-auto">30 Nov – 6 Dec 2026</h2>{pills(["Day","Week","Month","Agenda"],1)}</div>'
            f'<div class="scroll"><div class="grid grid-cols-7 gap-3" style="min-width:1080px">{cols}</div></div><div class="mt-4 flex flex-wrap gap-4">{legend}</div></section>')
    cells = ''
    for i in range(35):
        day = i - 6
        if day < 1 or day > 31: cells += '<span></span>'; continue
        cls = 'text-ink hover:bg-raised aria-pressed:bg-accent aria-pressed:text-accent-on aria-pressed:font-bold'
        dot = '<span class="block mx-auto mt-0.5 w-1 h-1 rounded-full bg-accent"></span>' if day in (1,2,3,8,15) else '<span class="block h-1.5"></span>'
        cells += f'<button type="button" class="h-9 rounded-md text-[13px] tnum {cls}" aria-pressed="{"true" if day == 1 else "false"}" aria-label="{day} December{", has events" if day in (1,2,3,8,15) else ""}">{day}{dot}</button>'
    mini = card('December 2026', '<div class="grid grid-cols-7 gap-1 text-center">' + ''.join(f'<span class="text-xs font-bold text-muted" aria-hidden="true">{d}</span>' for d in 'MTWTFSS') + cells + '</div>')
    sel = ('<section class="bg-accent-subtle border border-accent rounded-lg p-5 flex flex-col gap-3"><p class="text-xs font-bold uppercase tracking-wider text-accent-text">Selected</p>'
           '<h2 class="font-serif text-xl font-semibold text-ink">Interim application — Rupsha Foods</h2><p class="text-[13px] text-muted">Tue 1 Dec · 10:30 · Labour Court, Dhaka · Court 3</p>'
           f'<div class="flex flex-wrap gap-2">{badge("Prep 2 of 6","bad")}{badge("Client notified","ok",False)}</div>'
           '<ul class="flex flex-col gap-2 text-sm">' + ''.join(f'<li class="flex items-center gap-2"><span class="{c}">{ic(i,"w-4 h-4")}</span><span class="text-ink">{t}</span></li>' for t, i, c in
           [('Brief counsel','check','text-ok'),('File vakalatnama','check','text-ok'),('Prepare witness list','clock','text-warn'),('Collect payroll records from client','clock','text-warn')]) + '</ul>'
           f'<div class="flex flex-wrap gap-2">{btn("Open matter","secondary","sm","arrow-r","#matter-hearings")}{btn("Reschedule","secondary","sm","calendar",dialog="dlg-reschedule")}{btn("Record outcome","primary","sm","edit",dialog="dlg-outcome")}</div></section>')
    fl = filt('People',['Everyone','Me','Corporate team','Banking team']) + filt('Court',['All courts','High Court Division','District Court','Labour Court'],'cal-court') + filt('Event type',['All event types','Hearings','Deadlines','Meetings','Compliance','Leave'])
    body = (page_head('Calendar','Hearings, deadlines, client meetings, compliance dates and leave in one place. Rescheduling a hearing moves its preparation tasks and notifies the team.',
                      btn('Sync with Outlook / Google','secondary','md','refresh',dialog='dlg-sync') + btn('Add event','primary','md','plus',dialog='dlg-event')) +
            f'<div class="flex flex-wrap gap-2">{pills(["My calendar","Team","Court hearings","Deadlines"],1)}{fl}</div>' +
            f'<div class="grid gap-6 2xl:grid-cols-[1fr_320px] items-start">{week}<div class="flex flex-col gap-6">{sel}{mini}</div></div>')
    return shell('calendar', 'Calendar', 'Calendar', body)

def documents():
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*x, href='#documents') for x in [
        ('gold','Awaiting verification','9','Client uploads, oldest 3 days','upload'),('blue','Requested from clients','14','5 past due','clock'),
        ('green','Verified this week','37','By 6 reviewers','check'),('red','Restricted documents','22','Ethical-wall access only','lock')]) + '</div>'
    folders = ''.join(f'<button type="button" aria-pressed="{"true" if a else "false"}" class="flex items-center gap-3 h-9 px-3 rounded-md text-sm {"bg-accent-subtle text-accent-text font-bold" if a else "text-muted hover:text-ink"}">{ic(i,"w-4 h-4")}<span class="flex-1">{l}</span><span class="text-xs tnum">{n}</span></button>'
                      for i, l, n, a in [('upload','Awaiting verification','9',True),('file','All documents','2,418',False),('clock','Requested','14',False),('eye','Recently viewed','20',False),('book','Templates','64',False),('lock','Restricted','22',False)])
    side = f'<nav aria-label="Document views" class="bg-surface border border-line rounded-lg p-2 flex flex-col gap-0.5">{folders}</nav>'
    f = lambda i, n: f'<span class="inline-flex items-center gap-2 font-medium text-ink">{ic(i,"w-4 h-4")}{n}</span>'
    rows = [[f'<button type="button" class="hover:underline text-left" data-toast="{n} selected">{f(i,n)}</button>', f'<a href="#matter-docs" class="hover:underline">{t2(m,c)}</a>', E(ty), E(v), badge(s,st), badge(vi,vt), person(a,u), f'<span class="whitespace-nowrap">{d}</span>'] for i,n,m,c,ty,v,s,st,vi,vt,a,u,d in [
        ('file','Board_resolution_signed.pdf','Shareholder dispute','Meghna Agro','Board resolution','v1','Received','neutral','Client visible','info','MK','M. Kabir (client)','Today'),
        ('file','Sanction_letters_2024.pdf','Loan recovery suit','Padma Textiles','Evidence','v1','Received','neutral','Internal','neutral','SH','S. Hossain (client)','Yesterday'),
        ('file','Rental_agreement.pdf','Trade licence renewal','Meghna Agro','Supporting document','v2','Revision required','warn','Client visible','info','MK','M. Kabir (client)','28 Nov'),
        ('file','Payroll_register_Q3.xlsx','Employment claim','Rupsha Foods','Evidence','v1','Under review','ai','Internal','neutral','FH','F. Hossain','27 Nov'),
        ('lock','Witness_statement_2.pdf','Land title rectification','Jamuna Holdings','Witness statement','v1','Verified','ok','Restricted','bad','NJ','N. Jahan','26 Nov')]]
    tbl = (f'<section class="bg-surface border border-line rounded-lg p-4"><div class="flex flex-wrap items-center gap-2 mb-4"><h2 class="text-base font-bold text-ink mr-auto">Awaiting verification</h2>'
           f'<div class="w-64">{field("Search documents","",ph="Name, matter or client",icon="search",id_="q-docs")}</div></div>'
           + table([('Document',''),('Matter',''),('Type',''),('Ver.',''),('Status',''),('Visibility',''),('Uploaded by',''),('Date','')], rows, '1100px') + '</section>')
    vers = ''.join(f'<li class="flex gap-3"><span class="mt-1.5 w-2 h-2 rounded-full {c} shrink-0"></span><span><span class="block text-[13px] text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></span></li>'
                   for t, w, c in [('v2 uploaded by client','28 Nov · replaces v1','bg-accent'),('v1 marked “Revision required”','27 Nov · signature page missing · F. Akter','bg-warn'),('v1 uploaded by client','25 Nov','bg-line-strong')])
    det = (f'<section class="bg-surface border border-line rounded-lg p-5 flex flex-col gap-4"><div class="flex items-start justify-between gap-3"><div><p class="text-xs font-bold uppercase tracking-wider text-muted">Selected document</p>'
           f'<h2 class="mt-1 text-base font-bold text-ink">Board_resolution_signed.pdf</h2><p class="text-[13px] text-muted">Shareholder dispute · Meghna Agro · 2.1 MB</p></div>{badge("Received","neutral")}</div>'
           f'<div class="h-44 rounded-md bg-raised border border-line flex flex-col items-center justify-center gap-2 text-muted">{ic("file","w-8 h-8")}<span class="text-xs">Preview · 4 pages</span></div>'
           '<p class="text-[13px] text-muted">Client note: “All four directors have signed. The original is with our company secretary.”</p>'
           f'<div><p class="mb-2 text-xs font-bold uppercase tracking-wider text-muted">Version history</p><ol class="flex flex-col gap-2.5">{vers}</ol></div>'
           + field('Visibility','',kind='select',opts=['Client visible','Internal only','Restricted (ethical wall)'],id_='d-vis') +
           f'<div class="flex flex-wrap gap-2">{btn("Open preview","secondary","sm","eye",dialog="dlg-preview")}{btn("Request revision","secondary","sm","refresh",dialog="dlg-revision")}{btn("Verify","primary","sm","check",toast="Verified · client sees “Verified” in the portal")}</div>'
           '<p class="text-xs text-muted">Verifying, sharing and downloading are recorded in the audit trail. Files are scanned before anyone can open them.</p></section>')
    body = (page_head('Documents','Every document across matters, with versions, verification and visibility. Client uploads stay “Received” until someone at the firm verifies them.',
                      btn('Request from client','secondary','md','message',dialog='dlg-request') + btn('Upload','primary','md','upload',dialog='dlg-upload')) + k +
            f'<div class="grid gap-6 xl:grid-cols-[220px_1fr] 2xl:grid-cols-[220px_1fr_340px] items-start">{side}{tbl}<div class="xl:col-span-2 2xl:col-span-1">{det}</div></div>')
    return shell('documents', 'Documents', 'Documents', body)

def knowledge():
    search = ('<section class="bg-surface border border-line rounded-xl p-6 flex flex-col gap-4">'
              '<h2 class="font-serif text-[26px] leading-8 font-semibold text-ink">Find past work before you start from zero</h2>'
              f'<label class="relative block"><span class="sr-only">Search firm knowledge</span><span class="absolute left-4 top-1/2 -translate-y-1/2 text-muted">{ic("search")}</span>'
              '<input type="search" value="share transfer without board consent, private company" class="h-14 w-full rounded-lg bg-raised border border-line-strong pl-12 pr-4 text-base text-ink"></label>'
              '<div class="flex flex-wrap gap-2">' + filt('Practice',['Practice: Corporate','Practice: Any','Banking','Employment']) + filt('Court',['Court: Any','High Court Division','District Court'],'kn-court') + filt('Outcome',['Outcome: Any','Won','Settled','Lost','Withdrawn']) + filt('Year',['Year: 2019–2026','Last 2 years','Any year']) + filt('Type',['Type: All','Matters','Opinions','Hearing notes','Templates']) + '</div>'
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
            '<h2 class="font-serif text-xl font-semibold text-ink">MTR-2024-0087 · Share transfer dispute</h2>'
            '<dl class="grid grid-cols-[100px_1fr] gap-y-1.5 text-[13px]"><dt class="text-muted">Outcome</dt><dd class="text-ink">Settled; register rectified</dd><dt class="text-muted">Lead</dt><dd class="text-ink">Nusrat Jahan</dd><dt class="text-muted">Closed</dt><dd class="text-ink">14 Aug 2024</dd></dl>'
            '<div><p class="mb-1 text-xs font-bold uppercase tracking-wider text-muted">Why it matches</p><p class="text-sm text-ink leading-6">Both disputes concern shares moved to a non-member after a board meeting without a valid resolution, and both rely on the transfer restriction in the Articles.</p></div>'
            '<div><p class="mb-1 text-xs font-bold uppercase tracking-wider text-muted">Permitted excerpt</p><p class="text-sm text-muted leading-6 border-l-2 border-line-strong pl-3">“The board’s consent is a precondition to registering a transfer to a non-member; a transfer recorded without it is liable to be rectified…”</p></div>'
            f'<div class="flex flex-wrap gap-2">{btn("Link to current matter","primary","sm","link",dialog="dlg-link")}{btn("Open full record","secondary","sm","arrow-r","#knowledge-record")}</div>'
            '<p class="text-xs text-muted">Match strength is a search signal, not a legal outcome. Opening and linking are recorded for knowledge reports.</p></section>')
    body = (page_head('Knowledge','Approved past matters, opinions, research, hearing notes and templates, searchable by everyone who is allowed to see them.', btn('Template library','secondary','md','book','#settings-templates') + btn('Submit to knowledge','primary','md','plus',dialog='dlg-knowledge')) +
            search + f'<div class="grid gap-6 xl:grid-cols-[1fr_380px] items-start">{results}{prev}</div>')
    return shell('knowledge', 'Knowledge', 'Knowledge', body)

def hbar(label, val, maxv, tone='bg-accent', suffix=''):
    return (f'<li class="grid grid-cols-[140px_1fr_56px] items-center gap-3"><span class="text-[13px] text-muted">{label}</span>'
            f'<span class="h-6 rounded bg-raised overflow-hidden"><span class="block h-full rounded {tone}" style="width:{round(val/maxv*100)}%"></span></span><span class="text-sm font-bold text-ink text-right tnum">{val}{suffix}</span></li>')

def reports():
    cat = ''.join(f'<button type="button" aria-pressed="{"true" if a else "false"}" data-toast="{t} report · sample shows Matter portfolio" class="flex items-start gap-3 p-3 rounded-md text-left {"bg-accent-subtle" if a else "hover:bg-raised"}"><span class="{"text-accent" if a else "text-muted"} mt-0.5">{ic(i,"w-4 h-4")}</span><span><span class="block text-sm font-bold {"text-accent-text" if a else "text-ink"}">{t}</span><span class="block text-xs text-muted">{d}</span></span></button>'
                  for i, t, d, a in [('briefcase','Matter portfolio','Status, practice, ageing',True),('users','Client and CRM','Activity, service mix',False),('user','Resource capacity','Workload, unassigned work',False),
                                     ('shield','Compliance','Due, overdue, completed',False),('alert','Risk and deadlines','Hearings, overdue tasks',False),('book','Knowledge usage','Searches, reuse',False),
                                     ('phone','Client portal adoption','Logins, uploads',False),('clock','Operational SLA','Intake to matter time',False),('key','Audit and security','Access changes',False)])
    catalog = f'<nav aria-label="Reports" class="bg-surface border border-line rounded-lg p-2 flex flex-col gap-0.5">{cat}</nav>'
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(160px,1fr))]">' + ''.join(kpi(*x, href='#matters') for x in [
        ('gold','Active matters','128','+6 vs October','briefcase'),('blue','Opened this month','22','Intake to matter: 1.6 days','inbox'),
        ('green','Closed this month','15','All with outcome recorded','check'),('red','Older than 180 days','11','Review recommended','clock')]) + '</div>'
    stage = card('Active matters by stage', '<ul class="flex flex-col gap-2.5">' + ''.join(hbar(l,v,40,t) for l,v,t in [('Intake',9,'bg-line-strong'),('Assessment',14,'bg-info'),('Preparation',31,'bg-info'),('Active',38,'bg-ok'),('Awaiting client',17,'bg-warn'),('Hearing scheduled',14,'bg-accent'),('On hold',5,'bg-line-strong')]) + '</ul>', 'Open list', '#matters')
    prac = card('By practice area', '<ul class="flex flex-col gap-2.5">' + ''.join(hbar(l,v,40) for l,v in [('Corporate',36),('Banking',22),('Regulatory',21),('Commercial',18),('Employment',13),('Property',11),('Tax',7)]) + '</ul>', 'Open list', '#matters')
    months = [('Jun',1.9),('Jul',2.4),('Aug',2.1),('Sep',1.8),('Oct',1.7),('Nov',1.6)]
    cols = ''.join(f'<div class="flex flex-col items-center gap-1.5 flex-1"><span class="text-xs font-bold text-ink tnum">{v}</span><span class="w-full max-w-[44px] rounded-t {"bg-accent" if m=="Nov" else "bg-info"}" style="height:{round(v/2.5*140)}px"></span><span class="text-xs text-muted">{m}</span></div>' for m, v in months)
    sla = card('Days from request to matter', f'<div class="flex items-end gap-3 h-[190px]" role="img" aria-label="Median days from request to matter by month, falling from 2.4 in July to 1.6 in November">{cols}</div><p class="mt-3 text-xs text-muted">Median per month. Formula and date basis are in the KPI catalogue.</p>')
    ageing = card('Ageing — oldest active matters', table([('Matter',''),('Client',''),('Stage',''),('Age','')], [
        [f'<a href="#matter" class="hover:underline">{t1("Land acquisition advisory")}</a>','Rahim Agro Ltd.',badge('On hold'),'<span class="tnum">412 days</span>'],
        [t1('Tax appeal — VAT assessment'),'BRB Cables Ltd.',badge('Active','ok'),'<span class="tnum">301 days</span>'],
        [t1('Recovery of dues'),'Delta Technologies',badge('Awaiting client','warn'),'<span class="tnum">244 days</span>']], '480px'), 'All 11', '#matters')
    body = (page_head('Reports','Standard reports with filters, saved views and exports. Every number opens the records behind it, and exports follow the same permissions as the screens.',
                      btn('Save view','secondary','md','plus',dialog='dlg-saveview') + btn('KPI definitions','secondary','md','help',dialog='dlg-kpi') + btn('Export','primary','md','download',dialog='dlg-export')) +
            f'<div class="grid gap-6 xl:grid-cols-[260px_1fr] items-start">{catalog}<div class="flex flex-col gap-6">'
            f'<div class="flex flex-wrap items-center gap-2"><h2 class="font-serif text-[22px] font-semibold text-ink mr-auto">Matter portfolio · November 2026</h2>' + filt('Period',['This month','Last month','This quarter','Year to date']) + filt('Practice area',['All practice areas','Corporate','Banking'],'r-prac') + filt('Lead',['All leads','N. Jahan','R. Hasan'],'r-lead') + '</div>'
            f'{k}<div class="grid gap-6 2xl:grid-cols-2">{stage}{prac}{sla}{ageing}</div><p class="text-xs text-muted">Workload and timing figures are operational measures, not lawyer quality scores.</p></div></div>')
    return shell('reports', 'Reports', 'Reports &nbsp;/&nbsp; Matter portfolio', body)
