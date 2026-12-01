from kit import *

def compliance():
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*x) for x in [
        ('gold','Due in 30 days','21','Reminders running','clock'),('red','Overdue','4','Escalated to partners','alert'),
        ('blue','Awaiting client','6','Documents requested','users'),('green','Completed this month','12','All with evidence','check')]) + '</div>'
    rows = [[t2(o,r), E(c), E(a), f'<span class="whitespace-nowrap tnum">{d}</span>', person(i,n), badge(s,st), badge(rk,rt)] for o,r,c,a,d,i,n,s,st,rk,rt in [
        ('Trade licence renewal','Yearly','Meghna Agro Industries','City Corporation','27 Nov 2026','FA','F. Akter','Overdue','bad','High','bad'),
        ('RJSC annual return','Yearly','Karnaphuli Shipping','RJSC','05 Dec 2026','FA','F. Akter','Awaiting client','warn','High','bad'),
        ('Factory licence renewal','Yearly','Padma Textiles Ltd.','DIFE','13 Dec 2026','AC','A. Chowdhury','In progress','info','Medium','warn'),
        ('IRC renewal','Yearly','Rupsha Foods PLC','CCI&E','26 Dec 2026','FA','F. Akter','Not started','neutral','Medium','warn'),
        ('Office lease expiry','One-time','Jamuna Holdings','Contract','15 Jan 2027','TA','T. Ahmed','Not started','neutral','Low','neutral'),
        ('Fire licence renewal','Yearly','Padma Textiles Ltd.','Fire Service & Civil Defence','02 Feb 2027','AC','A. Chowdhury','Not started','neutral','Low','neutral')]]
    reg = (f'<section class="bg-surface border border-line rounded-lg p-4"><div class="flex flex-wrap items-center gap-2 mb-4"><h2 class="text-base font-bold text-ink mr-auto">Register</h2>'
           f'{btn("All clients","secondary","sm","chev-d")}{btn("Owner: anyone","secondary","sm","chev-d")}{btn("Due: next 90 days","secondary","sm","chev-d")}</div>'
           + table([('Obligation',''),('Client',''),('Authority',''),('Due',''),('Owner',''),('Status',''),('Risk','')], rows, '980px') + '</section>')
    chk = ''.join(f'<li class="flex items-center gap-3 text-sm"><input type="checkbox" {"checked" if d else ""} class="w-4 h-4 accent-[var(--accent)]" aria-label="{t}"><span class="flex-1 text-ink">{t}</span>{badge(s,tn,False)}</li>'
                  for t, s, tn, d in [('Previous licence copy','Received','neutral',True),('Holding tax receipt','Verified','ok',True),('Rental agreement','Requested from client','warn',False),('Application and fee','Not started','neutral',False),('Renewed licence (evidence)','Pending','neutral',False)])
    tl = ''.join(f'<li class="flex gap-3"><span class="mt-1.5 w-2 h-2 rounded-full {c} shrink-0"></span><span><span class="block text-[13px] text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></span></li>'
                 for t, w, c in [('T-30 reminder sent to owner and client','28 Oct','bg-info'),('T-14 reminder sent','13 Nov','bg-info'),('T-7 escalated to relationship partner','20 Nov','bg-warn'),('Overdue escalation to management','Today','bg-bad')])
    detail = (f'<section class="bg-surface border border-line rounded-lg p-5 flex flex-col gap-5"><div class="flex justify-between gap-3 items-start"><div><p class="text-xs font-bold uppercase tracking-wider text-muted">Selected obligation</p>'
              f'<h2 class="mt-1 font-serif text-[22px] leading-7 font-semibold text-ink">Trade licence renewal</h2><p class="text-[13px] text-muted">Meghna Agro Industries · City Corporation</p></div>{badge("Overdue 2 days","bad")}</div>'
              '<dl class="grid grid-cols-[110px_1fr] gap-y-1.5 text-[13px]"><dt class="text-muted">Owner</dt><dd class="text-ink font-bold">Farhana Akter</dd><dt class="text-muted">Partner</dt><dd class="text-ink">Sadia Rahman</dd><dt class="text-muted">Recurrence</dt><dd class="text-ink">Yearly · next cycle created on completion</dd></dl>'
              f'<div><p class="mb-2 text-xs font-bold uppercase tracking-wider text-muted">Renewal checklist</p><ul class="flex flex-col gap-2.5">{chk}</ul></div>'
              f'<div><p class="mb-2 text-xs font-bold uppercase tracking-wider text-muted">Reminders and escalation</p><ol class="flex flex-col gap-2.5">{tl}</ol></div>'
              f'<div class="flex flex-wrap gap-2">{btn("Request documents","secondary","md","message")}{btn("Upload evidence and complete","primary","md","upload")}</div></section>')
    body = (page_head('Compliance and renewals','Licences, filings and agreement expiries across all clients. Reminders at 90, 60, 30, 14, 7 and 1 days, set per obligation type.', btn('Reminder rules','secondary','md','settings')+btn('Add obligation','primary','md','plus'))
            + k + f'<div class="grid gap-6 2xl:grid-cols-3 items-start"><div class="2xl:col-span-2">{reg}</div>{detail}</div>')
    return shell('compliance', 'Compliance', 'Compliance &nbsp;/&nbsp; Register', body)

def client():
    head = (f'<div class="flex flex-wrap items-end justify-between gap-4"><div class="flex items-center gap-4">'
            f'<span class="inline-flex items-center justify-center w-16 h-16 rounded-lg bg-accent-subtle text-accent-text font-serif text-2xl font-semibold">MA</span>'
            f'<div><div class="flex flex-wrap gap-2 mb-1">{badge("Active client","ok")}{badge("Corporate","neutral")}{badge("Client since 2019","accent",False)}</div>'
            '<h1 class="font-serif text-[30px] leading-9 font-semibold text-ink">Meghna Agro Industries Ltd.</h1>'
            '<p class="text-[13px] text-muted">CL-0412 · Agro-processing · Relationship partner: Sadia Rahman</p></div></div>'
            f'<div class="flex flex-wrap gap-2">{btn("Log interaction","secondary","md","message")}{btn("New matter","primary","md","plus","#intake")}</div></div>')
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*x) for x in [
        ('gold','Active matters','3','1 hearing this month','briefcase'),('green','Open obligations','5','1 overdue','shield'),
        ('blue','Pending client actions','2','Oldest 6 days','clock'),('sky','Last interaction','2 days ago','Call with Mr. Kabir','message')]) + '</div>'
    mats = card('Matters', table([('Matter',''),('Stage',''),('Lead',''),('Next date','')], [
        [f'<a href="#matter" class="hover:underline">{t2("Shareholder dispute — share transfer","MTR-2026-0142")}</a>', badge('Preparation','info'), person('NJ','N. Jahan'), '08 Dec'],
        [t2('Trade licence and RJSC compliance','MTR-2026-0109'), badge('Active','ok'), person('FA','F. Akter'), '12 Dec'],
        [t2('Supply agreement renewal','MTR-2026-0098'), badge('Client review','warn'), person('TA','T. Ahmed'), '18 Dec'],
        [t2('Land acquisition advisory','MTR-2025-0311'), badge('Closed','neutral'), person('RH','R. Hasan'), '—']], '560px'), 'All matters')
    feed = card('Interactions', '<ol class="flex flex-col gap-4">' + ''.join(
        f'<li class="flex gap-3"><span class="w-8 h-8 rounded-md bg-raised inline-flex items-center justify-center text-muted shrink-0">{ic(i,"w-4 h-4")}</span><span class="flex-1"><span class="block text-sm font-medium text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></span>{badge(v,tn,False)}</li>'
        for i, t, w, v, tn in [('phone','Call with Mahbub Kabir about the hearing','27 Nov · Nusrat Jahan','Team','neutral'),('message','Portal message: board resolution question','25 Nov · client','Client visible','info'),
                                 ('calendar','Quarterly review meeting','12 Nov · Sadia Rahman','Partner only','accent'),('file','Engagement letter renewed','01 Nov · Sadia Rahman','Team','neutral')]) + '</ol>', 'Log interaction')
    contacts = card('Contacts', '<ul class="flex flex-col gap-3.5">' + ''.join(f'<li class="flex items-center gap-3">{person(a,n,r)}<span class="ml-auto">{badge(p,tn,False)}</span></li>'
        for a, n, r, p, tn in [('MK','Mahbub Kabir','Managing Director · primary','Portal admin','accent'),('NR','Nusrat Rahman','Legal & Compliance Head','Portal user','info'),('SH','Shafiq Hossain','Finance Manager','No portal','neutral')]) + '</ul>', 'Add contact')
    rel = card('Related entities', '<div class="flex flex-wrap gap-2">' + ''.join(badge(x,'neutral',False) for x in ['Parent: Meghna Group','Sister: Meghna Feeds Ltd.','Subsidiary: MA Logistics']) + '</div>')
    obl = card('Obligations', '<ul class="flex flex-col gap-2.5">' + ''.join(f'<li class="flex items-center gap-3"><span class="flex-1 text-sm text-ink">{o}</span>{badge(d,tn)}</li>'
        for o, d, tn in [('Trade licence renewal','Overdue 2 days','bad'),('Environmental clearance','Due 20 Feb','neutral'),('RJSC annual return','Due 30 Jan','neutral')]) + '</ul>', 'Register', '#compliance')
    opp = ('<section class="bg-surface border border-line rounded-lg p-5"><div class="flex items-center gap-2 mb-2"><span class="text-accent">' + ic('trend') + '</span><h2 class="text-base font-bold text-ink">Service opportunity</h2></div>'
           '<p class="text-sm text-muted">Supply agreement with Delta Foods expires in 3 months. Suggest a renewal review to the relationship partner.</p>'
           f'<div class="mt-3 flex gap-2">{btn("Create follow-up","secondary","sm","plus")}{btn("Dismiss","ghost","sm")}</div></section>')
    body = (head + k + tabs(['Overview','Matters · 4','Documents','Interactions','Obligations · 5','Relationship notes']) +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{mats}{feed}</div><div class="flex flex-col gap-6">{contacts}{rel}{obl}{opp}</div></div>')
    return shell('client', 'Clients', 'Clients &nbsp;/&nbsp; Meghna Agro Industries', body)

def team():
    ppl = [('NJ','Nusrat Jahan','Senior Counsel · Corporate',112,'bad',8,14,3),('RH','Rafiq Hasan','Senior Counsel · Banking',104,'bad',7,12,2),('TA','Tanvir Ahmed','Counsel · Commercial',86,'warn',6,9,1),
           ('MK','Mehnaz Karim','Associate · Corporate',71,'info',5,11,1),('AC','Arif Chowdhury','Associate · Regulatory',48,'info',3,6,0),('LS','Labiba Sultana','Researcher',35,'info',2,7,0)]
    cards = ''.join(f'<article class="bg-surface border border-line rounded-lg p-4 flex flex-col gap-3"><div class="flex items-center gap-3">{avatar(a,"w-10 h-10 text-sm")}<span class="flex-1"><span class="block text-sm font-bold text-ink">{n}</span><span class="block text-xs text-muted">{r}</span></span>'
                    f'<span class="text-sm font-bold tnum text-{t}">{l}%</span></div>{bar(l,"bg-"+t)}<dl class="grid grid-cols-3 text-center text-xs text-muted"><div><dt>Matters</dt><dd class="text-base font-bold text-ink tnum">{m}</dd></div><div><dt>Tasks</dt><dd class="text-base font-bold text-ink tnum">{tk}</dd></div><div><dt>Hearings</dt><dd class="text-base font-bold text-ink tnum">{h}</dd></div></dl></article>'
                    for a, n, r, l, t, m, tk, h in ppl)
    rec = ''.join(f'<li class="p-4 rounded-md bg-raised flex flex-wrap items-center gap-3">{person(a,n,r)}<span class="flex-1 min-w-[200px] text-[13px] text-muted">{why}</span>{badge(fit,tn,False)}</li>'
                  for a, n, r, why, fit, tn in [('AC','Arif Chowdhury','Proposed lead · Associate','Handled 4 employment matters; capacity 48%; knows the client from 2024 advisory','Strong fit','ok'),
                                                ('TA','Tanvir Ahmed','Proposed supervising counsel','Senior employment experience; capacity 86%, so supervision only','Good fit','info')])
    reco = (f'<section class="bg-surface border border-accent rounded-lg p-5 flex flex-col gap-4"><div class="flex flex-wrap items-center gap-2"><span class="text-accent">{ic("sparkles")}</span><h2 class="text-base font-bold text-ink mr-auto">Recommended team · Employment termination claim (Rupsha Foods)</h2>{badge("Unassigned 2 days","bad")}</div>'
            f'<ul class="flex flex-col gap-3">{rec}</ul><p class="text-xs text-muted">Based on expertise, past matters, client familiarity, urgency and workload. Management confirms every assignment, and the reason is recorded.</p>'
            f'<div class="flex flex-wrap justify-end gap-2">{btn("Choose someone else","secondary")}{btn("Confirm assignment","primary","md","check")}</div></section>')
    reb = card('Rebalancing suggestions', '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="flex flex-wrap items-center gap-3 text-sm"><span class="flex-1 min-w-[220px] text-ink">{t}</span>{btn("Review","secondary","sm")}</li>'
               for t in ['Move “Supply agreement renewal” from Nusrat Jahan to Mehnaz Karim','Share hearing preparation for Padma Textiles between Rafiq Hasan and Arif Chowdhury']) + '</ul>')
    body = (page_head('Team and capacity','Live workload across lawyers. Capacity is an operational indicator, never a performance rating.', btn('Team calendar','secondary','md','calendar')+btn('Allocate matter','primary','md','plus'))
            + reco + f'<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(260px,1fr))]">{cards}</div>' + reb)
    return shell('team', 'Team & Capacity', 'Team and capacity', body)

SWATCH = [('Gold','#E9B35E'),('Teal','#2BB3A3'),('Burgundy','#C2506A'),('Royal blue','#5B8DEF'),('Emerald','#3FBF7F'),('Silver','#B8C2CC')]

def branding():
    sw = ''.join(f'<button type="button" data-accent="{h}" aria-pressed="{"true" if i==0 else "false"}" class="group flex flex-col items-center gap-1.5 p-2 rounded-md border border-line hover:border-line-strong aria-pressed:border-accent">'
                 f'<span class="w-10 h-10 rounded-full" style="background:{h}"></span><span class="text-xs text-muted">{n}</span></button>' for i, (n, h) in enumerate(SWATCH))
    form = card('Firm branding', (
        '<div class="flex flex-col gap-5">' +
        '<div class="grid gap-4 sm:grid-cols-2">' + field('Firm name','Your Firm',id_='b-name',hint='Shown in the sidebar, client portal and emails.') + field('Tagline','Legal Operations Platform',id_='b-tag') + '</div>' +
        '<div class="flex flex-col gap-1.5"><span class="text-xs font-bold text-muted">Logo</span><div class="flex items-center gap-4 p-4 rounded-md border border-dashed border-line-strong">'
        f'<span class="inline-flex items-center justify-center w-14 h-14 rounded-md border border-accent text-accent bg-accent-subtle">{ic("scale","w-7 h-7")}</span>'
        f'<span class="flex-1 text-[13px] text-muted">SVG or PNG, square, at least 256 × 256 px. Shown on a dark sidebar.</span><label class="inline-flex items-center gap-2 h-10 px-4 rounded-md bg-raised border border-line-strong text-sm font-bold text-ink cursor-pointer">{ic("upload","w-4 h-4")}Upload<input type="file" accept="image/*" class="sr-only" id="b-logo"></label></div></div>'
        f'<div><span class="text-xs font-bold text-muted">Accent colour</span><div class="mt-2 flex flex-wrap gap-2" id="b-swatches">{sw}</div><p class="mt-2 text-xs text-muted">Used for primary buttons, active navigation and highlights. Text on the accent stays dark for contrast.</p></div>'
        '<div class="grid gap-4 sm:grid-cols-2">' + field('Client portal welcome','Welcome to your legal workspace.',id_='b-welcome') + field('Support email','support@yourfirm.example',id_='b-email') + '</div>'
        '<div class="grid gap-4 sm:grid-cols-3">' + field('Time zone','',kind='select',opts=['Asia/Dhaka (UTC+06:00)','Asia/Kolkata (UTC+05:30)','Asia/Dubai (UTC+04:00)'],id_='b-tz') +
        field('Date format','',kind='select',opts=['29 Nov 2026','29/11/2026','2026-11-29'],id_='b-date') + field('Language','',kind='select',opts=['English','Bangla (later)'],id_='b-lang') + '</div>'
        f'<div class="flex justify-end gap-2">{btn("Reset","secondary","md",None,None,"",'id="b-reset"')}{btn("Save branding","primary","md","check")}</div></div>'))
    prev = ('<section class="bg-surface border border-line rounded-lg p-5"><h2 class="text-base font-bold text-ink mb-4">Live preview</h2>'
            '<div class="rounded-lg overflow-hidden border border-line"><div class="bg-side p-4 flex flex-col gap-3">' + brand_block() +
            f'<span class="flex items-center gap-3 h-10 px-3 rounded-md text-sm bg-side-active text-side-active-ink font-bold">{ic("home")}Dashboard</span><span class="flex items-center gap-3 h-10 px-3 rounded-md text-sm text-side-ink">{ic("briefcase")}Matters</span></div>'
            f'<div class="bg-canvas p-4 flex flex-wrap gap-2">{btn("New intake","primary","md","plus")}{badge("Confidential","accent")}</div></div>'
            '<p class="mt-4 text-xs text-muted">Changes here update this whole prototype, so you can see another firm’s brand on every screen.</p></section>')
    nav = '<nav aria-label="Settings" class="flex lg:flex-col gap-1 scroll">' + ''.join(f'<a href="#{t}" class="h-9 px-3 inline-flex items-center rounded-md text-sm whitespace-nowrap {"bg-accent-subtle text-accent-text font-bold" if l==a else "text-muted hover:text-ink"}">{l}</a>'
          for l, t, a in [('Firm branding','branding','Firm branding'),('Users and roles','users',''),('Practice areas','branding',''),('Matter statuses','branding',''),('Alert rules','branding',''),('Audit log','branding','')]) + '</nav>'
    body = page_head('Settings','Make the platform your firm’s own. Only firm administrators can change these settings, and every change is audited.') + f'<div class="grid gap-6 lg:grid-cols-[200px_1fr] items-start">{nav}<div class="grid gap-6 2xl:grid-cols-[1fr_380px] items-start">{form}{prev}</div></div>'
    return shell('branding', 'Settings', 'Settings &nbsp;/&nbsp; Firm branding', body)

def users():
    rows = [[person(a,n,e), badge(r,tn,False), E(sc), badge(m,mt), f'<span class="whitespace-nowrap">{la}</span>', f'<button type="button" aria-label="More actions for {n}" class="w-8 h-8 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("more","w-4 h-4")}</button>']
            for a,n,e,r,tn,sc,m,mt,la in [
        ('RK','Rahman Kabir','rahman@yourfirm.example','Managing Partner','accent','Firm-wide (ethical walls apply)','MFA on','ok','Now'),
        ('SR','Sadia Rahman','sadia@yourfirm.example','Relationship Partner','info','Owned clients','MFA on','ok','12 min ago'),
        ('NJ','Nusrat Jahan','nusrat@yourfirm.example','Lead Counsel','info','Assigned matters','MFA on','ok','1 h ago'),
        ('MK','Mehnaz Karim','mehnaz@yourfirm.example','Associate','neutral','Assigned matters','MFA off','warn','Yesterday'),
        ('FH','Farid Hossain','farid@yourfirm.example','Legal Operations','neutral','Operational fields','MFA on','ok','3 h ago'),
        ('FA','Farhana Akter','farhana@yourfirm.example','Compliance Officer','neutral','Compliance matters','MFA on','ok','Today'),
        ('IT','IT Administrator','it@yourfirm.example','System Admin','bad','Configuration only','MFA on','ok','2 days ago')]]
    tbl = f'<section class="bg-surface border border-line rounded-lg p-4">' + table([('User',''),('Role',''),('Scope',''),('Security',''),('Last active',''),('','w-12')], rows, '900px') + '</section>'
    mods = ['CRM','Matters','AI','Knowledge','Capacity','Compliance','Reports','Admin']
    mx = [('Management',['R/W','Firm','Approve','Read','R/W','R/W','Firm','—']),('Relationship Partner',['R/W','Scoped','Approve','Read','Read','R/W','Scoped','—']),
          ('Lead Counsel',['Scoped','Assigned','Approve','Read','Scoped','Assigned','Scoped','—']),('Associate',['Scoped','Assigned','Draft','Read','Self','Assigned','Self','—']),
          ('Legal Operations',['R/W','Scoped','Draft','Scoped','Read','R/W','Ops','—']),('System Admin',['Config','Config','Config','Config','Config','Config','Admin','Full'])]
    def chip(v):
        tn = 'accent' if v in ('Approve','Full','Firm') else 'info' if v in ('R/W','Config','Admin') else 'neutral'
        return badge(v, tn, False) if v != '—' else '<span class="text-muted">—</span>'
    matrix = card('Role permissions', table([('Role','')] + [(m,'') for m in mods], [[t1(r)] + [chip(v) for v in vs] for r, vs in mx], '900px') +
                  '<p class="mt-3 text-xs text-muted">Every request checks the role and the client, matter and ethical-wall scope. Client portal roles are managed per client organisation.</p>', 'Edit roles')
    body = (page_head('Users and roles','Invite staff, assign roles and scopes, and check who has multi-factor sign-in.', btn('Export list','secondary','md','download')+btn('Invite user','primary','md','plus')) +
            pills(['Staff · 18','Client portal users · 46','External specialists · 2','Deactivated · 3']) + tbl + matrix)
    return shell('users', 'Settings', 'Settings &nbsp;/&nbsp; Users and roles', body)
