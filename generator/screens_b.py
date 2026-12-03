from kit import *

# ---------------- Compliance ----------------
OBLIGATIONS = [  # id, obligation, recurrence, client, authority, due, owner, status, risk, due label, partner, checklist [(item, status, tone, done)], reminders [(text, when, dot)]
 dict(id='o1', ob='Trade licence renewal', rec='Yearly', client='Meghna Agro Industries', auth='City Corporation', due='27 Nov 2026', own=('FA','F. Akter','Farhana Akter'),
      st=('Overdue','bad'), risk=('High','bad'), when=('Overdue 2 days','bad'), partner='Sadia Rahman', nxt='27 Nov 2027',
      chk=[('Previous licence copy','Received','neutral',True),('Holding tax receipt','Verified','ok',True),('Rental agreement','Requested from client','warn',False),('Application and fee','Not started','neutral',False),('Renewed licence (evidence)','Pending','neutral',False)],
      rem=[('T-30 reminder sent to owner and client','28 Oct','bg-info'),('T-14 reminder sent','13 Nov','bg-info'),('T-7 escalated to relationship partner','20 Nov','bg-warn'),('Overdue escalation to management','Today','bg-bad')]),
 dict(id='o2', ob='RJSC annual return', rec='Yearly', client='Karnaphuli Shipping', auth='RJSC', due='05 Dec 2026', own=('FA','F. Akter','Farhana Akter'),
      st=('Awaiting client','warn'), risk=('High','bad'), when=('Due in 4 days','warn'), partner='Rahman Kabir', nxt='05 Dec 2027',
      chk=[('Audited accounts','Requested from client','warn',False),('AGM minutes','Requested from client','warn',False),('Form XII and fee','Prepared','ok',True),('Filed return receipt (evidence)','Pending','neutral',False)],
      rem=[('T-30 reminder sent to owner and client','05 Nov','bg-info'),('T-14 reminder sent','21 Nov','bg-info'),('T-7 reminder sent · client documents still missing','28 Nov','bg-warn')]),
 dict(id='o3', ob='Factory licence renewal', rec='Yearly', client='Padma Textiles Ltd.', auth='DIFE', due='13 Dec 2026', own=('AC','A. Chowdhury','Arif Chowdhury'),
      st=('In progress','info'), risk=('Medium','warn'), when=('Due in 12 days','warn'), partner='Rahman Kabir', nxt='13 Dec 2027',
      chk=[('Previous licence copy','Verified','ok',True),('Fire safety certificate','Verified','ok',True),('Inspection booking','Booked for 08 Dec','info',True),('Renewed licence (evidence)','Pending','neutral',False)],
      rem=[('T-30 reminder sent to owner and client','13 Nov','bg-info'),('T-14 reminder sent','29 Nov','bg-info')]),
 dict(id='o4', ob='IRC renewal', rec='Yearly', client='Rupsha Foods PLC', auth='CCI&E', due='26 Dec 2026', own=('FA','F. Akter','Farhana Akter'),
      st=('Not started','neutral'), risk=('Medium','warn'), when=('Due in 25 days','neutral'), partner='Sadia Rahman', nxt='26 Dec 2027',
      chk=[('Previous IRC copy','Not started','neutral',False),('Bank solvency certificate','Not started','neutral',False),('Renewed IRC (evidence)','Pending','neutral',False)],
      rem=[('T-30 reminder sent to owner and client','26 Nov','bg-info')]),
 dict(id='o5', ob='Office lease expiry', rec='One-time', client='Jamuna Holdings', auth='Contract', due='15 Jan 2027', own=('TA','T. Ahmed','Tanvir Ahmed'),
      st=('Not started','neutral'), risk=('Low','neutral'), when=('Due in 45 days','neutral'), partner='Rahman Kabir', nxt=None,
      chk=[('Client decision: renew or vacate','Not started','neutral',False),('Renewal or termination letter (evidence)','Pending','neutral',False)],
      rem=[('T-60 reminder sent to owner','16 Nov','bg-info')]),
 dict(id='o6', ob='Fire licence renewal', rec='Yearly', client='Padma Textiles Ltd.', auth='Fire Service & Civil Defence', due='02 Feb 2027', own=('AC','A. Chowdhury','Arif Chowdhury'),
      st=('Not started','neutral'), risk=('Low','neutral'), when=('Due in 63 days','neutral'), partner='Rahman Kabir', nxt='02 Feb 2028',
      chk=[('Previous licence copy','Not started','neutral',False),('Renewed licence (evidence)','Pending','neutral',False)],
      rem=[('T-90 reminder sent to owner','04 Nov','bg-info')]),
]

def ob_dialog(o):
    """Obligation details popup, opened from the obligation name in the register."""
    sec = lambda t, h: f'<div><p class="mb-2 text-xs font-bold uppercase tracking-wider text-muted">{t}</p>{h}</div>'
    chk = '<ul class="flex flex-col gap-2.5">' + ''.join(
        f'<li class="flex items-center gap-3 text-sm"><input type="checkbox" {"checked" if d else ""} class="w-4 h-4 accent-[var(--accent)]" aria-label="{E(t)}"><span class="flex-1 text-ink">{E(t)}</span>{badge(s,tn,False)}</li>' for t, s, tn, d in o['chk']) + '</ul>'
    done = sum(1 for *_, d in o['chk'] if d)
    tl = '<ol class="flex flex-col gap-2.5">' + ''.join(
        f'<li class="flex gap-3"><span class="mt-1.5 w-2 h-2 rounded-full {c} shrink-0"></span><span><span class="block text-[13px] text-ink">{E(t)}</span><span class="block text-xs text-muted">{w}</span></span></li>' for t, w, c in o['rem']) + '</ol>'
    rec = f'{o["rec"]} · next cycle ({o["nxt"]}) created on completion' if o['nxt'] else 'One-time · no next cycle'
    facts = dl([('Client', f'<a href="#client" class="font-bold text-accent-text hover:underline">{E(o["client"])}</a>'), ('Authority', E(o['auth'])), ('Due', f'<span class="tnum">{o["due"]}</span>'),
                ('Owner', f'<span class="font-bold text-ink">{E(o["own"][2])}</span>'), ('Partner', E(o['partner'])), ('Recurrence', E(rec)), ('Risk', badge(o['risk'][0], o['risk'][1]))], '100px')
    body = (f'<div class="flex flex-wrap items-center gap-2">{badge(o["st"][0], o["st"][1])}{badge(o["when"][0], o["when"][1], False)}</div>'
            f'<div class="grid gap-5 md:grid-cols-2"><div class="flex flex-col gap-4">{facts}{sec("Reminders and escalation", tl)}</div>'
            f'<div class="flex flex-col gap-4">{sec("Checklist · " + str(done) + " of " + str(len(o["chk"])) + " done", chk)}{bar(int(done*100/len(o["chk"])), "bg-ok" if done == len(o["chk"]) else "bg-warn")}</div></div>'
            '<p class="text-xs text-muted">Completing needs evidence (receipt, certificate or renewed document). Reminders, requests and completion are recorded in the audit log.</p>')
    acts = (btn('Cancel obligation','ghost','md','x',dialog='dlg-ob-cancel') + btn('Edit','secondary','md','edit',dialog='dlg-ob-edit') +
            btn('Request documents','secondary','md','message',dialog='dlg-request') + btn('Upload evidence and complete','primary','md','upload',dialog='dlg-complete'))
    return modal(f'dlg-ob-{o["id"]}', o['ob'], body, acts, sub=f'{o["client"]} · {o["auth"]}', wide=True, dismiss='Close')

def ob_dialogs():
    return ''.join(ob_dialog(o) for o in OBLIGATIONS)

def compliance():
    k = f'<div class="{KPI_GRID}">' + ''.join(kpi(*x, href='#compliance') for x in [
        ('gold','Due in 30 days','21','Reminders running','clock'),('red','Overdue','4','Escalated to partners','alert'),
        ('blue','Awaiting client','6','Documents requested','users'),('green','Completed this month','12','All with evidence','check')]) + '</div>'
    name = lambda o: (f'<button type="button" data-dialog="dlg-ob-{o["id"]}" aria-haspopup="dialog" class="text-left rounded-sm focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent group">'
                      f'<span class="block text-sm font-medium text-ink group-hover:underline">{E(o["ob"])}</span><span class="block text-xs text-muted">{E(o["rec"])}</span></button>')
    rows = [[name(o), E(o['client']), E(o['auth']), f'<span class="whitespace-nowrap tnum">{o["due"]}</span>', person(o['own'][0], o['own'][1]), badge(*o['st']), badge(*o['risk'])] for o in OBLIGATIONS]
    filters = (f'<div class="flex flex-wrap items-center gap-2 mb-4">'
               f'{filt("Client",["All clients","Meghna Agro Industries","Padma Textiles Ltd.","Karnaphuli Shipping"],"c-client")}{filt("Type",["All types","Trade licence","RJSC annual return","Factory licence","IRC","Fire licence","Agreement expiry"],"c-type")}'
               f'{filt("Status",["All statuses","Overdue","Awaiting client","In progress","Not started"],"c-status")}{filt("Risk",["Any risk","High","Medium","Low"],"c-risk")}'
               f'{filt("Owner",["Owner: anyone","F. Akter","A. Chowdhury","T. Ahmed"],"c-owner")}{filt("Due",["Due: next 90 days","Overdue","Next 30 days","All"],"c-due")}</div>')
    open_tbl = table([('Obligation',''),('Client',''),('Authority',''),('Due',''),('Owner',''),('Status',''),('Risk','')], rows, '980px') + '<p class="mt-3 text-xs text-muted">Select an obligation to see its checklist, reminders and actions.</p>'
    done_rows = [[t2(o, r), E(c), f'<span class="tnum whitespace-nowrap">{d}</span>', E(v), f'<a href="#documents" class="inline-flex items-center gap-1.5 font-bold text-accent-text hover:underline">{ic("file","w-4 h-4")}{E(ev)}</a>', E(nx)] for o, r, c, d, v, ev, nx in [
        ('Trade licence renewal','Yearly','Padma Textiles Ltd.','24 Nov 2026','Farhana Akter','Trade_licence_2027.pdf','Next cycle due 24 Nov 2027'),
        ('RJSC annual return','Yearly','Meghna Agro Industries','18 Nov 2026','Farhana Akter','RJSC_receipt_2026.pdf','Next cycle due 30 Dec 2027'),
        ('Environmental clearance','Yearly','Rupsha Foods PLC','09 Nov 2026','Arif Chowdhury','DoE_clearance_renewed.pdf','Next cycle due 09 Nov 2027'),
        ('Distribution agreement','One-time','Rahim Agro Ltd.','02 Nov 2026','Tanvir Ahmed','Renewal_letter_signed.pdf','No next cycle')]]
    done_tbl = table([('Obligation',''),('Client',''),('Completed',''),('Verified by',''),('Evidence',''),('Next cycle','')], done_rows, '980px') + '<p class="mt-3 text-xs text-muted">Every completed obligation keeps its evidence and who verified it.</p>'
    canc_rows = [[t2('Factory licence renewal','Yearly'), 'Delta Technologies', '14 Oct 2026', 'Farhana Akter', 'Client closed the factory', btn('Reopen','ghost','sm','refresh',toast='Obligation reopened · reminders resume')]]
    canc_tbl = table([('Obligation',''),('Client',''),('Cancelled',''),('By',''),('Reason',''),('','w-28')], canc_rows, '820px') + '<p class="mt-3 text-xs text-muted">Cancelled obligations are kept for the audit and can be reopened.</p>'
    views = view_bar('ob-view', [('open','clock','Open','27'),('done','check','Completed','148'),('canc','x','Cancelled','3')], 'open')
    reg = (f'<section class="bg-surface border border-line rounded-lg p-4 min-w-0">{filters}'
           + view_panel('ob-view', 'open', 'open', f'<h2 class="mb-3 text-base font-bold text-ink">Open obligations</h2>{open_tbl}')
           + view_panel('ob-view', 'done', 'open', f'<h2 class="mb-3 text-base font-bold text-ink">Completed</h2>{done_tbl}')
           + view_panel('ob-view', 'canc', 'open', f'<h2 class="mb-3 text-base font-bold text-ink">Cancelled</h2>{canc_tbl}') + '</section>')
    body = (page_head('Compliance and renewals','Licences, filings and agreement expiries across all clients. Reminders at 90, 60, 30, 14, 7 and 1 days, set per obligation type.', btn('Reminder rules','secondary','md','settings','#settings-alerts')+btn('Add obligation','primary','md','plus',dialog='dlg-obligation'))
            + k + views + reg)
    return shell('compliance', 'Compliance', 'Compliance &nbsp;/&nbsp; Register', body)

def client():
    head = (f'<div class="flex flex-wrap items-end justify-between gap-4"><div class="flex items-center gap-4">'
            f'<span class="inline-flex items-center justify-center w-16 h-16 rounded-lg bg-accent-subtle text-accent-text font-display text-2xl font-semibold" aria-hidden="true">MA</span>'
            f'<div><div class="flex flex-wrap gap-2 mb-1">{badge("Active client","ok")}{badge("Corporate","neutral")}{badge("Client since 2019","accent",False)}</div>'
            '<h1 class="font-display text-[30px] leading-9 font-semibold text-ink">Meghna Agro Industries Ltd.</h1>'
            '<p class="text-[13px] text-muted">CL-0412 · Agro-processing · Relationship partner: Sadia Rahman</p></div></div>'
            f'<div class="flex flex-wrap gap-2">{btn("Edit profile","secondary","md","edit",dialog="dlg-client-edit")}{btn("Log interaction","secondary","md","message",dialog="dlg-interaction")}{btn("New matter","primary","md","plus","#intake-start")}</div></div>')
    k = f'<div class="{KPI_GRID}">' + ''.join(kpi(*x) for x in [
        ('gold','Active matters','3','1 hearing this month','briefcase','#matters'),('green','Open obligations','5','1 overdue','shield','#compliance'),
        ('blue','Pending client actions','2','Oldest 6 days','clock','#matter-updates'),('sky','Last interaction','2 days ago','Call with Mr. Kabir','message','#client')]) + '</div>'
    mrows = [[f'<a href="#matter" class="hover:underline">{t2("Shareholder dispute — share transfer","MTR-2026-0142")}</a>', badge('Preparation','info'), person('NJ','N. Jahan'), '08 Dec'],
             [f'<a href="#matter" class="hover:underline">{t2("Trade licence and RJSC compliance","MTR-2026-0109")}</a>', badge('Active','ok'), person('FA','F. Akter'), '12 Dec'],
             [f'<a href="#matter" class="hover:underline">{t2("Supply agreement renewal","MTR-2026-0098")}</a>', badge('Client review','warn'), person('TA','T. Ahmed'), '18 Dec'],
             [f'<a href="#matter" class="hover:underline">{t2("Land acquisition advisory","MTR-2025-0311")}</a>', badge('Closed','neutral'), person('RH','R. Hasan'), '—']]
    mats = card('Matters', table([('Matter',''),('Stage',''),('Lead',''),('Next date','')], mrows, '560px') + f'<p class="mt-3 text-xs text-muted inline-flex items-center gap-1.5">{ic("lock","w-3.5 h-3.5")}Only matters you may open are listed. Restricted matters are not shown, not even as a count.</p>', 'Open in Matters', '#matters')
    inter = [('phone','Call with Mahbub Kabir about the hearing','27 Nov · Nusrat Jahan','Team','neutral'),('message','Portal message: board resolution question','25 Nov · client','Client visible','info'),
             ('calendar','Quarterly review meeting','12 Nov · Sadia Rahman','Partner only','accent'),('file','Engagement letter renewed','01 Nov · Sadia Rahman','Team','neutral')]
    feedl = '<ol class="flex flex-col gap-4">' + ''.join(
        f'<li class="flex gap-3"><span class="w-8 h-8 rounded-md bg-raised inline-flex items-center justify-center text-muted shrink-0">{ic(i,"w-4 h-4")}</span><span class="flex-1"><span class="block text-sm font-medium text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></span>{badge(v,tn,False)}</li>'
        for i, t, w, v, tn in inter) + '</ol>'
    feed = card('Interactions', feedl, 'Log interaction', dialog='dlg-interaction')
    profile = card('Profile', dl([('Client ID','CL-0412'),('Registration','RJSC C-48213'),('Address','Plot 14, Tejgaon Industrial Area, Dhaka 1208'),('Phone','+880 2 5503 1180'),('Email','legal@meghnaagro.example'),('Partner','Sadia Rahman')], '100px'), 'Edit', dialog='dlg-client-edit')
    contacts = card('Contacts', '<ul class="flex flex-col gap-3.5">' + ''.join(f'<li class="flex flex-wrap items-center gap-x-3 gap-y-2"><span class="flex-1 min-w-[160px]">{person(a,n,r)}</span>{badge(p,tn,False)}<span class="inline-flex gap-1">{iconbtn("edit",f"Edit contact: {n}",dialog="dlg-contact-edit")}{iconbtn("x",f"Remove contact: {n}",dialog="dlg-contact-remove")}</span></li>'
        for a, n, r, p, tn in [('MK','Mahbub Kabir','Managing Director · primary','Portal admin','accent'),('NR','Nusrat Rahman','Legal & Compliance Head','Portal user','info'),('SH','Shafiq Hossain','Finance Manager','No portal','neutral')]) + '</ul>', 'Add contact', dialog='dlg-contact')
    rel = card('Related entities', '<div class="flex flex-wrap gap-2">' + ''.join(badge(x,'neutral',False) for x in ['Parent: Meghna Group','Sister: Meghna Feeds Ltd.','Subsidiary: MA Logistics']) + '</div>', 'Edit', dialog='dlg-client-edit')
    obls = [('Trade licence renewal','Overdue 2 days','bad'),('Environmental clearance','Due 20 Feb','neutral'),('RJSC annual return','Due 30 Jan','neutral')]
    obl = card('Obligations', '<ul class="flex flex-col gap-2.5">' + ''.join(f'<li class="flex items-center gap-3"><a href="#compliance" class="flex-1 flex items-center min-h-[24px] text-sm text-ink hover:underline">{o}</a>{badge(d,tn)}</li>' for o, d, tn in obls) + '</ul>', 'Register', '#compliance')
    opp = ('<section class="bg-surface border border-line rounded-lg p-5"><div class="flex items-center gap-2 mb-2"><span class="text-accent">' + ic('trend') + '</span><h2 class="text-base font-bold text-ink">Service opportunity</h2></div>'
           '<p class="text-sm text-muted">Supply agreement with Delta Foods expires in 3 months. Suggest a renewal review to the relationship partner.</p>'
           f'<div class="mt-3 flex gap-2">{btn("Create follow-up","secondary","sm","plus",dialog="dlg-opp-follow")}{btn("Dismiss","ghost","sm",dialog="dlg-opp-dismiss")}</div></section>')
    overview = f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{mats}{feed}</div><div class="flex flex-col gap-6">{profile}{contacts}{rel}{obl}{opp}</div></div>'
    docs = card('Client documents', table([('Document',''),('Matter',''),('Status',''),('Visibility',''),('Updated','')], [
        [f'<a href="#documents" class="font-medium text-ink hover:underline">{n}</a>', E(m), badge(s_,st), badge(v,vt), d] for n, m, s_, st, v, vt, d in [
        ('Board_resolution_signed.pdf','Shareholder dispute','Received','neutral','Client visible','info','Today'),('Memorandum & Articles.pdf','Shareholder dispute','Verified','ok','Client visible','info','24 Nov'),
        ('Rental_agreement.pdf','Trade licence renewal','Revision required','warn','Client visible','info','28 Nov'),('Engagement letter 2026.pdf','Relationship','Verified','ok','Internal','neutral','01 Nov')]], '640px'), 'Open Documents', '#documents')
    notes = card('Relationship notes', '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="p-3 rounded-md bg-raised"><div class="flex flex-wrap items-center gap-2 mb-1"><span class="text-sm font-bold text-ink mr-auto">{a}</span>{badge(v,tn,False)}</div><p class="text-sm text-muted">{t}</p></li>' for a, v, tn, t in [
        ('Sadia Rahman · 12 Nov','Partner only','accent','Board is considering a second plant in 2027; expect licensing and land work.'),
        ('Nusrat Jahan · 27 Nov','Team','neutral','Mr. Kabir prefers WhatsApp for quick updates and email for documents.')]) + '</ul>', 'Add note', dialog='dlg-note')
    body = head + k + tabpanels('client', [('Overview', overview), ('Matters · 4', mats), ('Documents', docs), ('Interactions', feed), ('Obligations · 5', obl), ('Relationship notes', notes)])
    return shell('client', 'Clients', '<a href="#clients" class="hover:text-ink hover:underline">Clients</a> &nbsp;/&nbsp; Meghna Agro Industries', body)

from screens_g import profile_id

def team():
    ppl = [('NJ','Nusrat Jahan','Senior Counsel · Corporate',112,'bad',8,14,3),('RH','Rafiq Hasan','Senior Associate · Corporate',104,'bad',7,12,2),('TA','Tanvir Ahmed','Counsel · Commercial',86,'warn',6,9,1),
           ('MK','Mehnaz Karim','Associate · Corporate',71,'info',5,11,1),('AC','Arif Chowdhury','Associate · Regulatory',48,'info',3,6,0),('LS','Labiba Sultana','Researcher · Litigation support',35,'info',2,7,0)]
    cards = ''.join(f'<a href="#{profile_id(a.lower())}" class="bg-surface border border-line rounded-lg p-4 flex flex-col gap-3 hover:border-line-strong" aria-label="{n}, capacity {l} percent, open detail"><div class="flex items-center gap-3">{avatar(a,"w-10 h-10 text-sm")}<span class="flex-1"><span class="block text-sm font-bold text-ink">{n}</span><span class="block text-xs text-muted">{r}</span></span>'
                    f'<span class="text-sm font-bold tnum text-{t}">{l}%</span></div>{bar(l,"bg-"+t)}<dl class="grid grid-cols-3 text-center text-xs text-muted"><div><dt>Matters</dt><dd class="text-base font-bold text-ink tnum">{m}</dd></div><div><dt>Tasks</dt><dd class="text-base font-bold text-ink tnum">{tk}</dd></div><div><dt>Hearings</dt><dd class="text-base font-bold text-ink tnum">{h}</dd></div></dl></a>'
                    for a, n, r, l, t, m, tk, h in ppl)
    rec = ''.join(f'<li class="p-4 rounded-md bg-raised flex flex-wrap items-center gap-3">{person(a,n,r)}<span class="flex-1 min-w-[200px] text-[13px] text-muted">{why}</span>{badge(fit,tn,False)}</li>'
                  for a, n, r, why, fit, tn in [('AC','Arif Chowdhury','Proposed Lead · Associate','Handled 4 employment matters; capacity 48%; knows the client from 2024 advisory','Strong fit','ok'),
                                                ('TA','Tanvir Ahmed','Proposed Support · Counsel, supervises','Senior employment experience; capacity 86%, so supervision only','Good fit','info')])
    reco = (f'<section class="bg-surface border border-accent rounded-lg p-5 flex flex-col gap-4"><div class="flex flex-wrap items-center gap-2"><span class="text-accent">{ic("sparkles")}</span><h2 class="text-base font-bold text-ink mr-auto">Recommended team · Employment termination claim (Rupsha Foods)</h2>{badge("Unassigned 2 days","bad")}</div>'
            f'<ul class="flex flex-col gap-3">{rec}</ul><p class="text-xs text-muted">Based on expertise, past matters, client familiarity, urgency and workload. Management confirms every assignment, and the reason is recorded.</p>'
            f'<div class="flex flex-wrap justify-end gap-2">{btn("Reject recommendation","ghost","md","x",dialog="dlg-rec-reject")}{btn("Choose someone else","secondary","md",None,"#team-assign")}{btn("Review and assign","primary","md","arrow-r","#team-assign")}</div></section>')
    reb = card('Rebalancing suggestions', '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="flex flex-wrap items-center gap-3 text-sm"><span class="flex-1 min-w-[220px] text-ink">{t}</span>{btn("Review","secondary","sm",dialog="dlg-rebalance")}</li>'
               for t in ['Move “Supply agreement renewal” from Nusrat Jahan to Mehnaz Karim','Share hearing preparation for Padma Textiles between Rafiq Hasan and Arif Chowdhury']) + '</ul>')
    body = (page_head('Team and capacity','Live workload across lawyers. Capacity is an operational indicator, never a performance rating.', btn('Team calendar','secondary','md','calendar','#team-calendar')+btn('Allocate matter','primary','md','plus','#team-assign'))
            + reco + f'<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(260px,1fr))]">{cards}</div>' + reb)
    return shell('team', 'Team & Capacity', 'Team and capacity', body)

SWATCH = [('Gold','#E9B35E'),('Teal','#2BB3A3'),('Burgundy','#C2506A'),('Royal blue','#5B8DEF'),('Emerald','#3FBF7F'),('Silver','#B8C2CC')]

def branding():
    sw = ''.join(f'<button type="button" data-accent="{h}" aria-pressed="{"true" if i==0 else "false"}" class="group flex flex-col items-center gap-1.5 p-2 rounded-md border border-line hover:border-line-strong aria-pressed:border-accent">'
                 f'<span class="w-10 h-10 rounded-full" style="background:{h}"></span><span class="text-xs text-muted">{n}</span></button>' for i, (n, h) in enumerate(SWATCH))
    form = card('Firm branding', (
        '<div class="flex flex-col gap-5">' +
        '<div class="grid gap-4 sm:grid-cols-2">' + field('Firm name','Your Firm',id_='b-name',hint='Shown in the sidebar, client portal and emails.') + field('Tagline','Legal Operations Platform',id_='b-tag') + '</div>' +
        '<div class="grid gap-4 sm:grid-cols-2">' + field('Dashboard motto','Legal excellence for a brighter Bangladesh.',id_='b-motto',hint='Quote under the greeting on the dashboard.') + field('Dashboard values','People · Perspective · Progress',id_='b-values',hint='Up to three words, separated by “·”. Shown over the dashboard photo.') + '</div>' +
        '<div class="flex flex-col gap-1.5"><span class="text-xs font-bold text-muted">Dashboard photo</span><div class="flex flex-wrap items-center gap-4 p-4 rounded-md border border-dashed border-line-strong">'
        '<span class="hero-photo w-28 h-14 rounded-md bg-cover bg-center bg-side" aria-hidden="true"></span>'
        f'<span class="flex-1 min-w-[180px] text-[13px] text-muted">JPG or PNG, wide (about 2.3 : 1), at least 2000 px wide, subject on the right third. It fades into the background on the left. Default: library with Lady Justice.</span><label class="inline-flex items-center gap-2 h-10 px-4 rounded-md bg-raised border border-line-strong text-sm font-bold text-ink cursor-pointer">{ic("upload","w-4 h-4")}Upload<input type="file" accept="image/*" class="sr-only" id="b-hero"></label></div></div>' +
        '<div class="flex flex-col gap-1.5"><span class="text-xs font-bold text-muted">Logo</span><div class="flex items-center gap-4 p-4 rounded-md border border-dashed border-line-strong">'
        f'<span class="inline-flex items-center justify-center w-14 h-14 rounded-md border border-accent text-accent bg-accent-subtle">{ic("scale","w-7 h-7")}</span>'
        f'<span class="flex-1 text-[13px] text-muted">SVG or PNG, square, at least 256 × 256 px. Shown on a dark sidebar.</span><label class="inline-flex items-center gap-2 h-10 px-4 rounded-md bg-raised border border-line-strong text-sm font-bold text-ink cursor-pointer">{ic("upload","w-4 h-4")}Upload<input type="file" accept="image/*" class="sr-only" id="b-logo"></label></div></div>'
        f'<div><span class="text-xs font-bold text-muted">Accent colour</span><div class="mt-2 flex flex-wrap gap-2" id="b-swatches">{sw}</div><p class="mt-2 text-xs text-muted">Used for primary buttons, active navigation and highlights. Text on the accent stays dark for contrast.</p></div>'
        '<div class="grid gap-4 sm:grid-cols-2">' + field('Client portal welcome','Welcome to your legal workspace.',id_='b-welcome') + field('Support email','support@yourfirm.example',id_='b-email') + '</div>'
        '<div class="grid gap-4 sm:grid-cols-3">' + field('Time zone','',kind='select',opts=['Asia/Dhaka (UTC+06:00)','Asia/Kolkata (UTC+05:30)','Asia/Dubai (UTC+04:00)'],id_='b-tz') +
        field('Date format','',kind='select',opts=['29 Nov 2026','29/11/2026','2026-11-29'],id_='b-date') + field('Language','',kind='select',opts=['English','Bangla (later)'],id_='b-lang') + '</div>'
        f'<div class="flex justify-end gap-2">{btn("Reset","secondary","md",None,None,"",'id="b-reset"')}{btn("Save branding","primary","md","check",toast="Branding saved · change recorded in the audit log")}</div></div>'))
    prev = ('<section class="bg-surface border border-line rounded-lg p-5"><h2 class="text-base font-bold text-ink mb-4">Live preview</h2>'
            '<div class="rounded-lg overflow-hidden border border-line" inert aria-label="Preview only"><div class="bg-side p-4 flex flex-col gap-3">' + brand_block() +
            f'<span class="flex items-center gap-3 h-10 px-3 rounded-md text-sm bg-side-active text-side-active-ink font-bold">{ic("home")}Dashboard</span><span class="flex items-center gap-3 h-10 px-3 rounded-md text-sm text-side-ink">{ic("briefcase")}Matters</span></div>'
            f'<div class="bg-canvas p-4 flex flex-wrap gap-2">{btn("New intake","primary","md","plus")}{badge("Confidential","accent")}</div></div>'
            '<p class="mt-4 text-xs text-muted">Changes here update this whole prototype, so you can see another firm’s brand on every screen.</p></section>')
    return settings_page('branding', 'Firm branding', 'Make the platform your firm’s own: name, logo, accent colour and regional formats.', f'<div class="grid gap-6 2xl:grid-cols-[1fr_380px] items-start">{form}{prev}</div>', 'Firm branding')

def users():
    rows = [[person(a,n,e), badge(r,tn,False), E(sc), badge(m,mt), f'<span class="whitespace-nowrap">{la}</span>', f'<button type="button" aria-label="More actions for {n}" data-dialog="{"dlg-invite-pending" if m == "Invite pending" else "dlg-user"}" aria-haspopup="dialog" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("more","w-4 h-4")}</button>']
            for a,n,e,r,tn,sc,m,mt,la in [
        ('RK','Rahman Kabir','rahman@yourfirm.example','Managing Partner','accent','Firm-wide (ethical walls apply)','MFA on','ok','Now'),
        ('SR','Sadia Rahman','sadia@yourfirm.example','Relationship Partner','info','Owned clients','MFA on','ok','12 min ago'),
        ('NJ','Nusrat Jahan','nusrat@yourfirm.example','Lead Counsel','info','Assigned matters','MFA on','ok','1 h ago'),
        ('MK','Mehnaz Karim','mehnaz@yourfirm.example','Associate','neutral','Assigned matters','MFA off','warn','Yesterday'),
        ('FH','Farid Hossain','farid@yourfirm.example','Legal Operations','neutral','Operational fields','MFA on','ok','3 h ago'),
        ('FA','Farhana Akter','farhana@yourfirm.example','Compliance Officer','neutral','Compliance matters','MFA on','ok','Today'),
        ('IT','IT Administrator','it@yourfirm.example','System Admin','bad','Configuration only','MFA on','ok','2 days ago'),
        ('SA','Shirin Akter','shirin@yourfirm.example','Associate','neutral','Assigned matters','Invite pending','warn','Sent 29 Nov · expires 6 Dec')]]
    tbl = f'<section class="bg-surface border border-line rounded-lg p-4">' + table([('User',''),('Role',''),('Scope',''),('Security',''),('Last active',''),('','w-12')], rows, '900px') + '</section>'
    mods = ['CRM','Matters','AI','Knowledge','Capacity','Compliance','Reports','Admin']
    mx = [('Management',['R/W','Firm','Approve','Read','R/W','R/W','Firm','—']),('Relationship Partner',['R/W','Scoped','Approve','Read','Read','R/W','Scoped','—']),
          ('Lead Counsel',['Scoped','Assigned','Approve','Read','Scoped','Assigned','Scoped','—']),('Associate',['Scoped','Assigned','Draft','Read','Self','Assigned','Self','—']),
          ('Legal Operations',['R/W','Scoped','Draft','Scoped','Read','R/W','Ops','—']),('System Admin',['Config','Config','Config','Config','Config','Config','Admin','Full'])]
    def chip(v):
        tn = 'accent' if v in ('Approve','Full','Firm') else 'info' if v in ('R/W','Config','Admin') else 'neutral'
        return badge(v, tn, False) if v != '—' else '<span class="text-muted">—</span>'
    matrix = card('Role permissions', table([('Role','')] + [(m,'') for m in mods], [[t1(r)] + [chip(v) for v in vs] for r, vs in mx], '900px') +
                  '<p class="mt-3 text-xs text-muted">Every request checks the role and the client, matter and ethical-wall scope. Client portal roles are managed per client organisation.</p>', 'Edit roles', dialog='dlg-roles')
    content = pills(['Staff · 18','Invited · 1','Client portal users · 46','External specialists · 2','Deactivated · 3']) + tbl + matrix
    return settings_page('users', 'Users and roles', 'Invite staff, assign roles and scopes, and check who has multi-factor sign-in.', content, 'Users and roles',
                         btn('Export list','secondary','md','download',dialog='dlg-export')+btn('Invite user','primary','md','plus',dialog='dlg-invite'))
