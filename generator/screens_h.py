"""Vendor console (Miaki) and the firm-side screens that talk to the vendor (support, subscription).

Business rules (see DESIGN_GUIDE §6.3 and docs/SCREENS.md):
- Each law firm gets its own isolated portal (own address, data, users, branding, encryption key).
- Miaki staff never see firm content: no matters, clients, documents, messages, notes, or their counts/titles.
  The console shows only the firm account, plan, billing, usage totals and support conversations.
- No "sign in as the firm". Support uses tickets, live chat and phone, plus what the firm chooses to share
  (redacted screenshots, error reference IDs).
- Firm clients never contact Miaki; the client portal stays fully white-label."""
from kit import *
from screens_c import proto_bar

VNAV = [('', [('home','Overview','platform')]),
        ('Firms', [('building','Law firms','vendor-firms'),('plus','Onboard a firm','vendor-onboard')]),
        ('Commercial', [('grid','Plans and modules','vendor-plans'),('chart','Billing','vendor-billing')]),
        ('Support', [('inbox','Support desk','vendor-support'),('message','Live chat','vendor-chat'),('shield','Platform status','vendor-status')]),
        ('Administration', [('check','Approvals','vendor-approvals'),('users','Miaki team','vendor-team'),('key','Audit log','vendor-audit')])]
COUNT = {'vendor-support': '9', 'vendor-chat': '2', 'vendor-approvals': '4'}

def vshell(sid, active, crumb, content):
    def link(i, l, t, mobile=False):
        on = t == active
        c = COUNT.get(t)
        cnt = f'<span class="ml-auto text-xs font-bold tnum px-1.5 rounded-full bg-white/10">{c}<span class="sr-only"> open</span></span>' if c and not mobile else ''
        cls = 'bg-side-active text-side-active-ink font-bold' if on else 'text-side-ink hover:bg-white/5 font-medium'
        if mobile:
            return f'<a href="#{t}" class="px-3 h-10 inline-flex items-center rounded-md text-sm whitespace-nowrap {cls}" {"aria-current=page" if on else ""}>{l}</a>'
        return f'<a href="#{t}" class="flex items-center gap-3 h-10 px-3 rounded-md text-sm {cls}" {"aria-current=page" if on else ""}>{ic(i)}<span>{l}</span>{cnt}</a>'
    groups = ''.join((f'<div><p class="px-3 mb-1 text-xs font-bold uppercase tracking-wider text-side-muted">{g}</p>' if g else '<div>') +
                     '<div class="flex flex-col gap-0.5">' + ''.join(link(i, l, t) for i, l, t in items) + '</div></div>' for g, items in VNAV)
    side = (f'<aside class="hidden lg:flex flex-col gap-6 w-[248px] shrink-0 bg-side border-r border-side-line px-4 py-5 sticky top-0 h-screen overflow-y-auto">'
            f'<div class="px-1 flex flex-col gap-1">{miaki_logo()}<span class="text-xs text-side-muted">Legal Ops platform console</span></div>'
            f'<nav aria-label="Console" class="flex flex-col gap-5">{groups}</nav>'
            f'<p class="mt-auto px-3 text-xs text-side-muted flex gap-2">{ic("lock","w-4 h-4")}<span>No access to firm or client data by design.</span></p></aside>')
    mob = ''.join(link(i, l, t, True) for g, items in VNAV for i, l, t in items)
    mobile = (f'<div class="lg:hidden bg-side border-b border-side-line"><div class="px-4 py-3 flex items-center gap-2">{miaki_logo("w-[103px] h-8")}<span class="text-xs text-side-muted">console</span></div>'
              f'<nav aria-label="Console" class="scroll px-3 pb-3"><div class="flex gap-1">{mob}</div></nav></div>')
    top = (f'<header class="flex flex-wrap items-center gap-3 md:gap-4 px-4 md:px-8 py-4 border-b border-line bg-canvas"><p class="text-sm text-muted flex-1 min-w-[140px]">{crumb}</p>'
           '<form role="search" data-search-vendor class="relative w-full sm:w-72 order-last sm:order-none" onsubmit="return false"><label><span class="sr-only">Search firms and tickets</span>'
           f'<span class="absolute left-3 top-1/2 -translate-y-1/2 text-muted">{ic("search","w-4 h-4")}</span><input type="search" placeholder="Search firms, tickets, invoices…" class="h-10 w-full rounded-md bg-surface border border-line pl-9 pr-3 text-sm text-ink placeholder:text-muted"></label></form>'
           f'<span class="hidden md:inline-flex">{badge("On call · phone line open","ok")}</span>'
           + iconbtn('bell', 'Console notifications, 2 unread', True, href='#vendor-support') +
           f'<button type="button" class="hidden md:inline-flex rounded-md px-1 hover:bg-surface" aria-label="Account menu: Farhana Urmi"{act("dlg-v-account")}>{person("FU","Farhana Urmi","Support lead · Miaki")}</button></header>')
    return (f'<section class="screen vendor" id="screen-{sid}" data-screen="{sid}" hidden><div class="lg:flex min-h-screen">{side}<div class="flex-1 min-w-0 flex flex-col">{mobile}{top}'
            f'<main class="flex-1 px-4 md:px-8 pt-6 pb-24 flex flex-col gap-6 max-w-[1320px] w-full">{proto_bar()}{content}</main></div></div></section>')

VC = lambda *parts: ' &nbsp;/&nbsp; '.join(parts)
FIRM_STATUS = {'Live':'ok','Onboarding':'warn','Trial':'info','Past due':'bad','Suspended':'bad','Offboarding':'neutral','Closed':'neutral'}
FIRMS = [  # name, code, address, status, plan, seats used/limit, storage GB, region, since, owner
    ('SN&A Legal','SNA','sna.legalops.example','Live','Enterprise','48 / 60','182','Bangladesh','Mar 2026','Farhana Urmi'),
    ('Rahman & Partners','RNP','rahman.legalops.example','Live','Professional','31 / 35','64','Bangladesh','Jun 2026','Imran Hossain'),
    ('Chowdhury Law Chambers','CLC','chowdhury.legalops.example','Onboarding','Core','6 / 15','1','Bangladesh','Nov 2026','Imran Hossain'),
    ('Dhaka Corporate Counsel','DCC','dcc.legalops.example','Trial','Professional','12 / 20','4','Singapore','Nov 2026','Farhana Urmi'),
    ('Karim Associates','KAS','karim.legalops.example','Past due','Core','9 / 10','22','Bangladesh','Jan 2026','Imran Hossain')]

# ---------------- Sign in ----------------
def vendor_signin():
    form = ('<form class="flex flex-col gap-4" onsubmit="return false">' + field('Miaki email','',ph='name@miaki.example',id_='vs-email') +
            field('Password','',ph='••••••••',id_='vs-pass').replace('<input ','<input type="password" ') +
            btn('Sign in','primary','md','arrow-r','#platform',extra='w-full h-11') + btn('Sign in with Miaki SSO','secondary','md','key','#platform',extra='w-full h-11') +
            '<p class="text-xs text-muted">Multi-factor sign-in is required for every Miaki staff account. Sign-ins are recorded in the console audit log.</p></form>')
    return (f'<section class="screen vendor" id="screen-vendor-signin" data-screen="vendor-signin" hidden><div class="min-h-screen grid lg:grid-cols-2">'
            f'<div class="bg-side p-8 lg:p-12 flex flex-col justify-between gap-8">{miaki_logo("w-[154px] h-12")}<div><p class="font-display text-[34px] leading-10 font-semibold text-white max-w-md">Run every law firm’s portal from one console.</p>'
            '<p class="mt-3 text-sm text-side-ink max-w-md">Onboard firms, manage plans and billing, and support their teams — without ever seeing their legal data.</p></div><p class="text-xs text-side-muted">Sample data · prototype</p></div>'
            '<main class="flex items-center justify-center px-4 py-10"><div class="w-full max-w-sm flex flex-col gap-6"><div><h1 class="font-display text-[30px] leading-9 font-semibold text-ink">Console sign-in</h1>'
            f'<p class="mt-1 text-sm text-muted">For Miaki staff only.</p></div>{form}</div></main></div></section>')

# ---------------- Overview ----------------
def platform():
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*x) for x in [
        ('blue','Firms live','3','1 onboarding · 1 trial','building','#vendor-firms'),('sky','Staff seats in use','106 / 140','76% of purchased seats','users','#vendor-billing'),
        ('red','Open tickets','9','2 near their response target','inbox','#vendor-support'),('green','Uptime · 30 days','99.96%','No P1 incidents','shield','#vendor-status'),
        ('blue','Monthly recurring revenue','BDT 4.2 lakh','+8% vs October','chart','#vendor-billing'),('gold','Waiting for Owner approval','4','Oldest 4 days','check','#vendor-approvals')]) + '</div>'
    att = card('Firms needing attention', '<ul class="flex flex-col gap-2.5">' + ''.join(
        f'<li><a href="#vendor-firm" class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-raised hover:bg-hover"><span class="flex-1 min-w-[180px]"><span class="block text-sm font-bold text-ink">{n}</span><span class="block text-xs text-muted">{w}</span></span>{badge(s, t)}</a></li>'
        for n, w, s, t in [('Karim Associates','Invoice INV-2026-0118 overdue 9 days · suspension review on day 15','Past due','bad'),('Dhaka Corporate Counsel','Trial ends in 14 days · no plan chosen yet','Trial','info'),
                           ('Chowdhury Law Chambers','Onboarding: firm admin has not set up branding (6 days)','Onboarding','warn'),('Rahman & Partners','31 of 35 staff seats used (89%) · suggest more seats before renewal','Seats nearly full','info')]) + '</ul>', 'All firms', '#vendor-firms')
    q = card('Support queue', table([('Priority',''),('Open',''),('Near target',''),('Channel mix','')], [
        [badge('P1 · Critical','bad'), '<span class="tnum">0</span>', '<span class="tnum">0</span>', '—'], [badge('P2 · High','warn'), '<span class="tnum">2</span>', '<span class="tnum">1</span>', 'Phone 1 · Ticket 1'],
        [badge('P3 · Normal','info'), '<span class="tnum">5</span>', '<span class="tnum">1</span>', 'Chat 2 · Ticket 3'], [badge('P4 · Low','neutral'), '<span class="tnum">2</span>', '<span class="tnum">0</span>', 'Ticket 2']], '520px'), 'Open support desk', '#vendor-support')
    st = card('Platform status', '<ul class="flex flex-col gap-2">' + ''.join(f'<li class="flex items-center gap-3 text-sm"><span class="flex-1 text-ink">{c}</span>{badge(s, t)}</li>' for c, s, t in [
        ('Firm workspaces','Operational','ok'),('Client portals','Operational','ok'),('AI services','Degraded · slower drafts','warn'),('Email notifications','Operational','ok'),('File storage','Operational','ok')]) +
        '</ul><p class="mt-3 text-xs text-muted">Next maintenance: Fri 4 Dec, 23:00–23:30 BST · firm admins notified.</p>', 'Status and maintenance', '#vendor-status')
    body = (page_head('Overview', 'All law firms on the platform: health, support, revenue. No firm content is ever shown here.', btn('Onboard a firm','primary','md','plus','#vendor-onboard')) +
            no_firm_data('This console is built so that Miaki staff cannot open any firm’s matters, clients, documents or messages. Figures are account, billing, usage and support data only.') + k +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{att}{q}</div>{st}</div>')
    return vshell('platform', 'platform', 'Miaki console &nbsp;/&nbsp; Overview', body)

# ---------------- Firms ----------------
def vendor_firms():
    rows = [[f'<a href="#vendor-firm" class="hover:underline">{t2(n, a)}</a>', badge(s, FIRM_STATUS[s]), E(p), f'<span class="tnum">{u}</span>', f'<span class="tnum">{g} GB</span>', E(r), f'<span class="whitespace-nowrap">{c}</span>', E(o)]
            for n, cd, a, s, p, u, g, r, c, o in FIRMS]
    body = (page_head('Law firms', 'Every firm has its own portal, data, users and branding. You manage the account, not its contents.', btn('Export list','secondary','md','download',dialog='dlg-export') + btn('Onboard a firm','primary','md','plus','#vendor-onboard')) +
            f'<div class="flex flex-wrap items-center gap-2">{pills(["All · 5","Live · 2","Onboarding · 1","Trial · 1","Past due · 1","Suspended · 0","Closed"])}'
            f'<span class="sm:ml-auto flex gap-2">{filt("Plan",["Any plan","Core","Professional","Enterprise"],"vf-plan")}{filt("Account owner",["Any owner","Farhana Urmi","Imran Hossain"],"vf-own")}</span></div>' +
            card(None, table([('Firm and portal address',''),('Status',''),('Plan',''),('Staff seats',''),('Storage',''),('Data region',''),('Customer since',''),('Account owner','')], rows, '1080px'), pad='p-4') +
            '<p class="text-xs text-muted">Seats and storage are billing totals. Matter, client and document counts are deliberately not available to Miaki.</p>')
    return vshell('vendor-firms', 'vendor-firms', VC('Miaki console','Law firms'), body)

def vendor_firm():
    head = (f'<div class="flex flex-wrap items-end justify-between gap-4"><div class="flex items-center gap-4"><span class="w-14 h-14 rounded-lg bg-accent-subtle text-accent-text font-display text-xl font-semibold inline-flex items-center justify-center" aria-hidden="true">CL</span>'
            f'<div><div class="flex flex-wrap gap-2 mb-1">{badge("Onboarding","warn")}{badge("Core plan","neutral",False)}{badge("Region: Bangladesh","neutral",False)}</div>'
            '<h1 class="font-display text-[30px] leading-9 font-semibold text-ink">Chowdhury Law Chambers</h1><p class="text-[13px] text-muted">CLC · chowdhury.legalops.example · account owner Imran Hossain</p></div></div>'
            f'<div class="flex flex-wrap gap-2">{btn("Open ticket for this firm","secondary","md","inbox",dialog="dlg-v-ticket")}{btn("Change plan","secondary","md","grid",dialog="dlg-v-plan")}{btn("Resend admin invite","primary","md","arrow-r",toast="Invite re-sent to Tasnim Chowdhury")}</div></div>')
    setup = '<ol class="flex flex-col gap-2.5">' + ''.join(f'<li class="flex items-center gap-2 text-sm"><span class="{c}">{ic(i,"w-4 h-4")}</span><span class="flex-1 text-ink">{t}</span><span class="text-xs text-muted">{w}</span></li>' for t, i, c, w in [
        ('Portal created and address live','check','text-ok','24 Nov · Miaki'),('First firm admin signed in with MFA','check','text-ok','25 Nov · firm'),('Firm branding set','clock','text-warn','Waiting on firm · 6 days'),
        ('Practice areas and statuses reviewed','clock','text-warn','Waiting on firm'),('Staff invited (6 of 15 seats)','clock','text-muted','In progress · firm'),('Go live','clock','text-muted','Planned 10 Dec')]) + '</ol>'
    overview = (f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">' +
                card('Account', dl([('Legal name','Chowdhury Law Chambers'),('Firm code','CLC'),('Portal address','chowdhury.legalops.example'),('Custom domain','portal.chowdhurylaw.example ' + badge('DNS not verified','warn',False)),
                                    ('Data region','Bangladesh'),('Encryption','Own key for this firm · Miaki has no access'),('Created','24 Nov 2026 by Imran Hossain')], '130px')) +
                card('Setup progress', setup + '<p class="mt-3 text-xs text-muted">Progress comes from setup flags only. Miaki cannot see what the firm configured.</p>') +
                '</div><div class="flex flex-col gap-6">' +
                card('Firm contacts', '<ul class="flex flex-col gap-3">' + ''.join(f'<li>{person(a,n,r)}</li>' for a, n, r in [('TC','Tasnim Chowdhury','Firm admin · tasnim@chowdhurylaw.example'),('RC','Rezaul Chowdhury','Billing contact · Managing Partner')]) + '</ul>'
                     '<p class="mt-3 text-xs text-muted">Contacts the firm gave Miaki for its account. Other staff and all clients are not visible.</p>') +
                card('Health', dl([('Portal uptime','100% · 30 days'),('Last admin activity','Today'),('Open tickets','1'),('Error rate','Normal')], '130px')) + '</div></div>')
    usage = ''.join(f'<li><div class="flex items-baseline gap-2 mb-1.5"><span class="text-sm font-bold text-ink flex-1">{l}</span><span class="text-xs text-muted tnum">{v}</span></div>{bar(p, "bg-warn" if p >= 80 else "bg-info")}</li>' for l, v, p in [
        ('Staff seats','6 of 15',40),('Client portal seats','Included · unlimited',0),('Storage','1 GB of 50 GB',2),('AI credits this month','120 of 2,000',6)])
    sub = (f'<div class="grid gap-6 xl:grid-cols-2 items-start">' + card('Plan', dl([('Plan','Core'),('Billing','Monthly · BDT 2,500 per staff seat'),('Trial','No'),('Renews','24 Dec 2026'),('Payment','Bank transfer')], '100px') +
           f'<div class="mt-4 flex flex-wrap gap-2">{btn("Change plan","secondary","sm","grid",dialog="dlg-v-plan")}{btn("Add seats","secondary","sm","plus",dialog="dlg-v-plan")}</div>') +
           card('Usage this month', f'<ul class="flex flex-col gap-4">{usage}</ul><p class="mt-3 text-xs text-muted">Totals only. Never broken down by matter or client.</p>') + '</div>' +
           card('Invoices', table([('Invoice',''),('Period',''),('Amount',''),('Status','')], [[t1('INV-2026-0141'),'24 Nov – 23 Dec','<span class="tnum">BDT 15,000</span>',badge('Due 01 Dec','warn')]], '520px'), 'All billing', '#vendor-billing'))
    mods = card('Modules for this firm', '<ul>' + ''.join(f'<li class="flex items-center gap-3 py-2 border-b border-line last:border-0"><span class="flex-1 text-sm text-ink">{m}</span>{badge(inc, t, False)}'
        f'<button type="button" role="switch" aria-checked="{"true" if on else "false"}" aria-label="{m}" class="w-14 h-11 inline-flex items-center justify-center rounded-md"><span data-track class="w-11 h-6 rounded-full p-0.5 {"bg-accent" if on else "bg-line-strong"}"><span class="block w-5 h-5 rounded-full bg-white {"translate-x-5" if on else ""}"></span></span></button></li>'
        for m, on, inc, t in [('Client 360 and intake',True,'In plan','neutral'),('Matter management',True,'In plan','neutral'),('AI legal intelligence',False,'Add-on','accent'),('Knowledge and archive',False,'Professional','neutral'),
                              ('Resource and capacity',True,'In plan','neutral'),('Client portal',True,'In plan','neutral'),('Compliance and renewals',True,'In plan','neutral'),('Reports and dashboards',True,'In plan','neutral')]) + '</ul>'
        f'<div class="mt-4 flex flex-wrap items-center gap-2"><p class="flex-1 min-w-[220px] text-xs text-muted">Turning a module off hides it for the firm; its data stays with the firm and comes back when re-enabled. The firm admin is notified.</p>{btn("Save modules","primary","sm","check",toast="Modules saved · firm admin notified · audited")}</div>')
    sup = card('Support history', table([('Ticket',''),('Channel',''),('Priority',''),('Status',''),('Opened','')], [
        [f'<a href="#vendor-support" class="hover:underline">{t2("Cannot verify custom domain","TCK-2041")}</a>', badge('Ticket','neutral',False), badge('P3 · Normal','info'), badge('Waiting on firm','warn'), '28 Nov'],
        [f'<a href="#vendor-support" class="hover:underline">{t2("How do we invite associates?","CHT-0877")}</a>', badge('Live chat','neutral',False), badge('P4 · Low','neutral'), badge('Resolved','ok'), '25 Nov']], '640px'), 'Open desk', '#vendor-support')
    life_steps = stepper([('Onboarding','now','Since 24 Nov'),('Trial or Live','',''),('Past due','',''),('Suspended','',''),('Offboarding','',''),('Closed','','')])
    life = (life_steps + '<div class="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">' + linkcard('clock','Extend trial or onboarding','Up to 30 more days, with a reason.',dialog='dlg-v-trial') +
            linkcard('check','Mark as live','When the firm admin confirms go-live.',dialog='dlg-v-live') + linkcard('lock','Suspend portal','Read-only access; data kept. Owner approval.',dialog='dlg-v-suspend',tone='text-bad') +
            linkcard('download','Start offboarding','30 days for the firm to export, then deletion.',dialog='dlg-v-offboard',tone='text-bad') + '</div>' +
            card('Lifecycle rules', '<ul class="list-disc pl-5 flex flex-col gap-1.5 text-sm text-muted">'
                 '<li><strong class="text-ink">Past due:</strong> reminders on day 3 and 7; suspension review on day 15.</li><li><strong class="text-ink">Suspended:</strong> staff and clients can sign in and read, nothing new can be created; data is kept.</li>'
                 '<li><strong class="text-ink">Offboarding:</strong> the firm admin downloads a full export for 30 days; Miaki never handles the export file.</li><li><strong class="text-ink">Closed:</strong> data and backups deleted within 30 days; a deletion certificate goes to the firm.</li></ul>'))
    body = head + no_firm_data() + tabpanels('vfirm', [('Overview', overview), ('Subscription and usage', sub), ('Modules', mods), ('Support · 2', sup), ('Lifecycle', life)])
    return vshell('vendor-firm', 'vendor-firms', VC('Miaki console', '<a href="#vendor-firms" class="hover:text-ink hover:underline">Law firms</a>', 'Chowdhury Law Chambers'), body)

def vendor_onboard():
    st = stepper([('Firm details','done','','#vendor-onboard'),('Portal address and region','done','','#vendor-onboard'),('Plan and modules','done','','#vendor-onboard'),('First admin','now','Invite'),('Review and create','','')])
    sec = lambda n, t, body: card(f'{n}. {t}', body)
    s1 = sec(1, 'Firm details', '<div class="grid gap-4 sm:grid-cols-2">' + field('Legal name *','Chowdhury Law Chambers',id_='vo-name') + field('Firm code *','CLC',id_='vo-code',hint='Short code used in invoices and support.') +
             field('Country','',kind='select',opts=['Bangladesh','Other'],id_='vo-country') + field('Billing contact email *','billing@chowdhurylaw.example',id_='vo-bill') + '</div>')
    s2 = sec(2, 'Portal address and data region', '<div class="grid gap-4 sm:grid-cols-2">' + field('Portal address *','chowdhury',id_='vo-sub',hint='chowdhury.legalops.example · each firm gets its own separate portal.') +
             field('Custom domain (optional)','portal.chowdhurylaw.example',id_='vo-dom',hint='The firm adds a DNS record; we verify it.') +
             field('Data region *','',kind='select',opts=['Bangladesh','Singapore'],id_='vo-reg',hint='Cannot be changed after creation.') + field('Encryption','Own key for this firm (automatic)',id_='vo-enc') + '</div>')
    plans = ''.join(f'<label class="flex items-start gap-3 p-4 rounded-lg border border-line bg-raised cursor-pointer has-[:checked]:border-accent has-[:checked]:bg-accent-subtle"><input type="radio" name="vo-plan" class="mt-1 accent-[var(--accent)]" {"checked" if i==0 else ""}>'
                    f'<span><span class="block text-sm font-bold text-ink">{n}</span><span class="block text-xs text-muted">{d}</span></span></label>' for i, (n, d) in enumerate([('Core','6 modules · BDT 2,500 per staff seat'),('Professional','7 modules + 2,000 AI credits · BDT 3,500'),('Enterprise','All 8 modules + 10,000 AI credits · custom')]))
    s3 = sec(3, 'Plan and modules', f'<fieldset><legend class="sr-only">Plan</legend><div class="grid gap-3 md:grid-cols-3">{plans}</div></fieldset><div class="mt-4 grid gap-4 sm:grid-cols-3">' +
             field('Staff seats *','15',id_='vo-seats') + field('Start as','',kind='select',opts=['Onboarding, then live','30-day trial'],id_='vo-trial') + field('Add-ons','',kind='select',opts=['None','AI legal intelligence','Extra storage 100 GB'],id_='vo-addon') + '</div>')
    s4 = sec(4, 'First firm admin', '<div class="grid gap-4 sm:grid-cols-2">' + field('Name *','Tasnim Chowdhury',id_='vo-an') + field('Email *','tasnim@chowdhurylaw.example',id_='vo-ae') + '</div>'
             '<p class="mt-3 text-xs text-muted">The firm admin sets up MFA, branding, users and roles. Miaki does not get a user account inside the firm’s portal.</p>')
    s5 = sec(5, 'Starter configuration', field('Starter pack','',kind='select',opts=['Bangladesh litigation and corporate (practice areas, statuses, checklists)','Blank — firm configures everything'],id_='vo-pack',hint='Templates only, no data. The firm can change everything after go-live.') +
             '<ul class="mt-3 flex flex-col gap-2">' + checkrow('Send welcome email with setup guide', None, True) + checkrow('Book an onboarding call with the firm admin', None, True) + '</ul>')
    review = card('Review and create', dl([('Firm','Chowdhury Law Chambers · CLC'),('Portal','chowdhury.legalops.example'),('Region','Bangladesh'),('Plan','Core · 15 seats'),('First admin','Tasnim Chowdhury')], '90px') +
                  f'<div class="mt-4 flex flex-col gap-2">{btn("Create firm portal","primary","md","check","#vendor-firm",toast="Portal created · invite sent to Tasnim Chowdhury",extra="w-full")}{btn("Save draft","secondary","md",None,toast="Onboarding draft saved",extra="w-full")}</div>'
                  '<p class="mt-3 text-xs text-muted">Creating the portal provisions a separate database schema, storage bucket and encryption key for this firm.</p>')
    body = (page_head('Onboard a firm', 'Create a separate portal for a new law firm. The firm’s own admin takes it from there.') + st +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{s1}{s2}{s3}{s4}{s5}</div><div class="xl:sticky xl:top-6">{review}</div></div>')
    return vshell('vendor-onboard', 'vendor-onboard', VC('Miaki console','Onboard a firm'), body)

# ---------------- Commercial ----------------
MODS = ['Client 360 and intake','Matter management','AI legal intelligence','Knowledge and archive','Resource and capacity','Client portal','Compliance and renewals','Reports and dashboards']
def vendor_plans():
    inc = {'Core':[1,1,0,0,1,1,1,1],'Professional':[1,1,0,1,1,1,1,1],'Enterprise':[1,1,1,1,1,1,1,1]}
    cards = ''.join(f'<section class="bg-surface border {"border-accent" if n=="Professional" else "border-line"} rounded-lg p-5 flex flex-col gap-3"><div class="flex items-center gap-2"><h2 class="font-display text-[22px] font-semibold text-ink flex-1">{n}</h2>{badge(f"{c} firms","neutral",False)}</div>'
                    f'<p class="text-[28px] leading-8 font-bold text-ink tnum">{p}</p><p class="text-xs text-muted">{d}</p><ul class="flex flex-col gap-1.5 text-sm">' +
                    ''.join(f'<li class="flex items-center gap-2 {"text-ink" if on else "text-muted"}">{ic("check" if on else "x","w-4 h-4")}<span>{m}</span><span class="sr-only">{"included" if on else "not included"}</span></li>' for m, on in zip(MODS, inc[n])) + '</ul>'
                    f'<div class="mt-auto pt-2">{btn("Edit plan","secondary","sm","edit",dialog="dlg-v-plan")}</div></section>'
                    for n, p, d, c in [('Core','BDT 2,500','per staff seat per month · client portal seats included',2),('Professional','BDT 3,500','per staff seat per month · 2,000 AI credits',2),('Enterprise','Custom','annual contract · 10,000 AI credits · named support lead',1)])
    addons = card('Add-ons', table([('Add-on',''),('Price',''),('Firms','')], [[t1('AI legal intelligence (for Core)'),'BDT 1,000 per seat','1'],[t1('AI credits · 5,000 pack'),'BDT 8,000','2'],[t1('Extra storage · 100 GB'),'BDT 3,000 per month','1'],[t1('Custom domain'),'Included','3']], '560px'), 'New add-on', dialog='dlg-v-plan')
    body = (page_head('Plans and modules', 'What each plan includes. Changing a plan affects new firms; existing firms keep their terms until renewal.', btn('New plan','primary','md','plus',dialog='dlg-v-plan')) +
            f'<div class="grid gap-6 lg:grid-cols-3 items-stretch">{cards}</div>' + addons)
    return vshell('vendor-plans', 'vendor-plans', VC('Miaki console','Plans and modules'), body)

def vendor_billing():
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*x, href='#vendor-billing') for x in [
        ('green','Monthly recurring revenue','BDT 4.2 lakh','+8% vs October','chart'),('blue','Invoices due this week','3','BDT 1.1 lakh','clock'),('red','Past due','1','Karim Associates · 9 days','alert'),('sky','Trials ending · 30 days','1','Dhaka Corporate Counsel','building')]) + '</div>'
    rows = [[t1(i), f'<a href="#vendor-firm" class="hover:underline">{E(f)}</a>', E(p), f'<span class="tnum">{a}</span>', badge(s, t), f'<span class="whitespace-nowrap">{d}</span>',
             btn('Remind','secondary','sm','bell',toast=f'Reminder sent to {f} billing contact') if s in ('Due','Past due') else btn('View','ghost','sm','eye',dialog='dlg-v-invoice')]
            for i, f, p, a, s, t, d in [('INV-2026-0118','Karim Associates','Nov 2026','BDT 22,500','Past due','bad','22 Nov'),('INV-2026-0141','Chowdhury Law Chambers','24 Nov – 23 Dec','BDT 15,000','Due','warn','01 Dec'),
                                        ('INV-2026-0139','Rahman & Partners','Dec 2026','BDT 1,08,500','Due','warn','05 Dec'),('INV-2026-0132','SN&A Legal','Q4 2026','BDT 6,30,000','Paid','ok','02 Oct'),('INV-2026-0120','Rahman & Partners','Nov 2026','BDT 1,05,000','Paid','ok','05 Nov')]]
    body = (page_head('Billing', 'Subscriptions and invoices for each firm. Miaki bills the firm, never the firm’s clients.', btn('Record payment','secondary','md','check',dialog='dlg-v-payment') + btn('Export','secondary','md','download',dialog='dlg-export')) + k +
            card(None, table([('Invoice',''),('Firm',''),('Period',''),('Amount',''),('Status',''),('Due',''),('','')], rows, '980px'), pad='p-4') +
            card('Collection rules', '<ul class="list-disc pl-5 flex flex-col gap-1.5 text-sm text-muted"><li>Reminder emails to the billing contact on the due date, day 3 and day 7.</li><li>Day 15: suspension review. Suspension needs an Owner’s approval and is never automatic.</li><li>Suspended portals stay readable so firms can keep serving clients and export data.</li></ul>'))
    return vshell('vendor-billing', 'vendor-billing', VC('Miaki console','Billing'), body)

# ---------------- Support ----------------
CH = {'Ticket':'inbox','Live chat':'message','Phone':'phone'}
def chan(c):
    return f'<span class="inline-flex items-center gap-1.5 text-sm text-ink">{ic(CH[c],"w-4 h-4")}{c}</span>'

def sla_card():
    return card('Response targets', '<ul class="flex flex-col gap-2.5">' + ''.join(f'<li class="grid grid-cols-[108px_1fr] gap-x-3 items-start">{badge(p, t)}<span><span class="block text-xs font-bold text-ink">{r}</span><span class="block text-xs text-muted">{w}</span></span></li>' for p, w, r, t in SLA) +
                '</ul><p class="mt-3 text-xs text-muted">Live chat: Sunday–Thursday, 09:00–18:00 BST. Phone: same hours; P1 critical line 24/7.</p>')


# ---------------- Owner approvals (four-eyes) ----------------
APPROVALS = [  # what, firm/person, requested by, when, reason, risk tone, kind
    ('Suspend firm portal','Karim Associates','Imran Hossain (Billing)','Today 09:10','Invoice INV-2026-0118 unpaid for 15 days; 3 reminders sent; no reply from billing contact.','bad','Suspension'),
    ('Change role: Nabila Rahman → Support lead','Miaki team','Farhana Urmi (Support lead)','Yesterday 17:40','Covers the support lead rota from January.','warn','Role change'),
    ('Start offboarding','Old Town Legal','Imran Hossain (Onboarding)','28 Nov','Firm gave written notice; contract ends 31 Dec. 30-day export window will open.','warn','Offboarding'),
    ('Send audit entries to the firm','SN&A Legal','Farhana Urmi (Support lead)','27 Nov','Firm admin requested all console entries about their account for an internal review.','info','Firm request'),
]

def vendor_approvals():
    rows = ''.join(
        f'<li class="p-4 rounded-lg bg-surface border border-line flex flex-col gap-3"><div class="flex flex-wrap items-start gap-2"><div class="flex-1 min-w-[220px]">'
        f'<p class="text-xs text-muted">{E(k)} · {E(f)}</p><h2 class="text-base font-bold text-ink">{E(w)}</h2><p class="text-xs text-muted">Requested by {E(by)} · {E(when)}</p></div>{badge(k, tn, False)}</div>'
        f'<p class="text-sm text-ink leading-6">{E(r)}</p>'
        f'<div class="flex flex-wrap gap-2">{btn("Decline","secondary","md","x",dialog="dlg-v-decline")}{btn("Approve","primary","md","check",dialog="dlg-v-approve")}</div></li>'
        for w, f, by, when, r, tn, k in APPROVALS)
    done = card('Decided recently', table([('Request',''),('Decision',''),('By',''),('When','')], [
        [t2('Extend trial by 14 days','Dhaka Corporate Counsel'), badge('Approved','ok'), 'Huzaifa Ahmed (Owner)', '26 Nov'],
        [t2('Discount 20% on renewal','Rahman & Partners'), badge('Declined','bad'), 'Huzaifa Ahmed (Owner)', '22 Nov']], '620px'), 'Audit log', '#vendor-audit')
    rules = card('Approval rules', '<ul class="flex flex-col gap-2 text-sm text-ink list-disc pl-5"><li>Suspension, offboarding, role changes and sending audit entries to a firm need an Owner.</li>'
                 '<li>The person who asked cannot approve their own request.</li><li>Declining needs a reason; both decisions go to the audit log and the requester is notified.</li>'
                 '<li>No approval can grant access to firm content.</li></ul>')
    body = (page_head('Approvals', 'Requests that need an Owner’s decision before they take effect.') +
            note('Only Owners see Approve and Decline. Other staff see their own requests and their status. This prototype shows the page as an Owner sees it.', 'info', 'key') +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-3"><h2 class="font-display text-xl font-semibold text-ink">Waiting · {len(APPROVALS)}</h2><ul class="flex flex-col gap-3">{rows}</ul>{done}</div>{rules}</div>')
    return vshell('vendor-approvals', 'vendor-approvals', VC('Miaki console','Approvals'), body)

# ---------------- Support desk: selectable tickets ----------------
TICKETS = [
    dict(id='TCK-2047', s='Client portal upload fails for large PDFs', f='Rahman & Partners', who='Farzana Islam, firm admin', c='Phone', p=('P2 · High','warn'), st=('Open','info'), due='in 35 min', near=True, a='Farhana U.', opened='10:20 by phone',
         thread=[('Rahman & Partners · Farzana Islam','Phone call · 10:20','Client uploads over 20 MB fail with error reference ERR-UPL-413. Smaller files work.'),('Farhana Urmi · Miaki','Note to firm · 10:31','Thanks — we can reproduce with the reference. No need to send the file itself. We will update you within the hour.')],
         diag=[('Error reference','ERR-UPL-413'),('Module','Client portal · upload'),('When','Today 09:58–10:15, 4 times'),('Browser','Chrome 131, Android')]),
    dict(id='TCK-2045', s='AI drafts are slow today', f='SN&A Legal', who='Rahman Kabir, managing partner', c='Ticket', p=('P2 · High','warn'), st=('Escalated','ai'), due='in 2 h', near=False, a='Engineering', opened='08:05 by ticket',
         thread=[('SN&A Legal · Rahman Kabir','Ticket · 08:05','AI assessments take more than 5 minutes this morning.'),('Farhana Urmi · Miaki','Note to firm · 08:20','We see slower AI responses across the platform and have escalated to engineering. Status page updated.')],
         diag=[('Error reference','—'),('Module','AI services'),('When','Since 07:40'),('Related incident','AI services degraded')]),
    dict(id='CHT-0881', s='How do we add a new practice area?', f='Dhaka Corporate Counsel', who='Sabrina Huq, firm admin', c='Live chat', p=('P3 · Normal','info'), st=('Open','info'), due='in 5 h', near=False, a='Nabila R.', opened='11:02 from live chat',
         thread=[('Dhaka Corporate Counsel · Sabrina Huq','Chat · 11:02','Where do we add “Intellectual property” as a practice area?'),('Nabila Rahman · Miaki','Chat · 11:04','Settings → Matter setup → Add practice area. I have sent the guide link.')],
         diag=[('Error reference','—'),('Module','Settings · Matter setup'),('When','—'),('Browser','Edge 131, Windows')]),
    dict(id='TCK-2041', s='Cannot verify custom domain', f='Chowdhury Law Chambers', who='Tasnim Chowdhury, firm admin', c='Ticket', p=('P3 · Normal','info'), st=('Waiting on firm','warn'), due='paused', near=False, a='Imran H.', opened='Yesterday by ticket',
         thread=[('Chowdhury Law Chambers · Tasnim Chowdhury','Ticket · yesterday','Our domain portal.chowdhurylaw.example does not verify.'),('Imran Hossain · Miaki','Note to firm · yesterday','Please add the TXT record we sent; we will check once you confirm. The response timer is paused while we wait.')],
         diag=[('Error reference','ERR-DNS-204'),('Module','Custom domain'),('When','Since 29 Nov'),('Record','TXT not found')]),
    dict(id='TCK-2039', s='Invoice needs our BIN number', f='Karim Associates', who='Billing contact', c='Ticket', p=('P4 · Low','neutral'), st=('New','info'), due='in 2 days', near=False, a='Unassigned', opened='30 Nov by ticket',
         thread=[('Karim Associates · billing contact','Ticket · 30 Nov','Please reissue invoice INV-2026-0118 with our BIN number.')],
         diag=[('Error reference','—'),('Module','Billing'),('When','—'),('Invoice','INV-2026-0118')]),
]

def ticket_panel(t, first):
    msgs = ''.join(f'<li class="p-3 rounded-md {"bg-raised" if i==0 else "bg-hover ml-6 md:ml-10"}"><p class="text-xs text-muted">{E(w)} · {E(tm)}</p><p class="mt-1 text-sm text-ink leading-6">{E(m)}</p></li>' for i, (w, tm, m) in enumerate(t['thread']))
    assign = btn('Assign to me','secondary','md','user',toast=f'{t["id"]} assigned to you') if t['a'] == 'Unassigned' else ''
    return (f'<section data-panel-of="vs-sel" data-panel-key="{t["id"]}" {"" if first else "hidden"} aria-label="Selected ticket" class="bg-surface border border-line rounded-lg p-5 flex flex-col gap-4">'
            f'<div class="flex flex-wrap items-start gap-2"><div class="flex-1 min-w-[200px]">{overline(t["id"] + " · opened " + t["opened"])}'
            f'<h2 class="mt-1 font-display text-[22px] leading-7 font-semibold text-ink">{E(t["s"])}</h2><p class="text-[13px] text-muted">{E(t["f"])} · {E(t["who"])}</p></div>{badge(*t["p"])}{badge(*t["st"])}</div>'
            f'<p class="text-xs {"text-bad font-bold" if t["near"] else "text-muted"}">Response due {E(t["due"])} · assignee {E(t["a"])}</p>'
            f'<ol class="flex flex-col gap-2" aria-label="Conversation">{msgs}</ol>' +
            card('Diagnostics shared by the firm', dl([(k, E(v)) for k, v in t['diag']], '120px') + '<p class="mt-2 text-xs text-muted">Technical metadata only. File names, content and client identities are never included.</p>', pad='p-4', extra='bg-raised') +
            field('Reply to the firm','',ph='Write a reply… (the firm sees this)',kind='textarea',id_=f'vs-reply-{t["id"].lower()}') +
            f'<div class="flex flex-wrap gap-2">{btn("Send reply","primary","md","arrow-r",toast="Reply sent · ticket updated")}{assign}{btn("Internal note","secondary","md","edit",dialog="dlg-v-note")}{btn("Escalate to engineering","secondary","md","alert",dialog="dlg-v-escalate")}{btn("Resolve","secondary","md","check",dialog="dlg-v-resolve")}</div>'
            + note('Never ask a firm for client names, matter details or documents. Ask for error references or a screenshot with client information removed.', 'warn', 'lock') + '</section>')

def vendor_support():
    pick = lambda t, first: (f'<label class="flex items-start gap-2 cursor-pointer rounded-sm has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-accent">'
                             f'<input type="radio" name="vs-sel" value="{t["id"]}" data-panel class="sr-only" {"checked" if first else ""} aria-label="Open {t["id"]}: {E(t["s"])}">'
                             f'<span><span class="block text-sm font-medium text-ink hover:underline">{E(t["s"])}</span><span class="block text-xs text-muted">{t["id"]}</span></span></label>')
    rows = [[pick(t, i == 0), f'<a href="#vendor-firm" class="hover:underline">{E(t["f"])}</a>', chan(t['c']), badge(*t['p']), badge(*t['st']),
             f'<span class="whitespace-nowrap tnum {"text-bad font-bold" if t["near"] else ""}">{t["due"]}</span>', E(t['a'])] for i, t in enumerate(TICKETS)]
    queue = (f'<section class="bg-surface border border-line rounded-lg p-4"><div class="flex flex-wrap items-center gap-2 mb-4">{pills(["All open · 9","Mine · 3","Unassigned · 1","Near target · 2"])}'
             f'<span class="sm:ml-auto flex flex-wrap gap-2">{filt("Channel",["All channels","Ticket","Live chat","Phone"],"vs-ch")}{filt("Priority",["Any priority","P1","P2","P3","P4"],"vs-p")}</span></div>'
             + table([('Ticket',''),('Firm',''),('Channel',''),('Priority',''),('Status',''),('Response due',''),('Assignee','')], rows, '1040px')
             + '<p class="mt-3 text-xs text-muted">Select a ticket to open it below. The response timer pauses while a ticket waits on the firm.</p></section>')
    panels = ''.join(ticket_panel(t, i == 0) for i, t in enumerate(TICKETS))
    body = (page_head('Support desk', 'Tickets, live chats and phone calls from firm staff, in one queue.', btn('Log a phone call','secondary','md','phone',dialog='dlg-v-call') + btn('New ticket','primary','md','plus',dialog='dlg-v-ticket')) +
            queue + f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2">{panels}</div>{sla_card()}</div>')
    return vshell('vendor-support', 'vendor-support', VC('Miaki console','Support desk'), body)

def vendor_chat():
    chats = ''.join(f'<li><button type="button" aria-pressed="{"true" if a else "false"}" class="w-full flex items-start gap-3 p-3 rounded-md text-left min-h-[44px] {"bg-accent-subtle" if a else "hover:bg-raised"}">{avatar(i)}<span class="flex-1 min-w-0"><span class="block text-sm font-bold text-ink">{f}</span><span class="block text-xs text-muted truncate">{n} · {w}</span></span>{badge(s, t)}</button></li>'
                    for i, f, n, w, s, t, a in [('DC','Dhaka Corporate Counsel','Mehreen Ali','2 min','Active','ok',True),('KA','Karim Associates','Sohel Karim','waiting 1 min','Waiting','warn',False),('SN','SN&A Legal','Farid Hossain','ended 10:05','Ended','neutral',False)])
    msgs = [('them','Mehreen Ali · Dhaka Corporate Counsel','11:02','Hi, how do we add a new practice area for tax work?'),
            ('me','Nabila Rahman · Miaki','11:03','Hi Mehreen! A firm admin can add it in Settings → Matter setup → Add practice area. Would you like the step-by-step guide?'),
            ('them','Mehreen Ali · Dhaka Corporate Counsel','11:04','Yes please. I am the admin.')]
    bub = ''.join(f'<li class="flex {"justify-end" if w=="me" else ""}"><div class="max-w-[80%] rounded-lg px-3 py-2 {"bg-hover" if w=="me" else "bg-raised"}"><p class="text-xs text-muted">{n} · {t}</p><p class="text-sm text-ink leading-6">{m}</p></div></li>' for w, n, t, m in msgs)
    convo = (f'<section class="bg-surface border border-line rounded-lg flex flex-col min-h-[60vh]"><div class="flex flex-wrap items-center gap-3 p-4 border-b border-line">{avatar("MA","w-10 h-10 text-sm")}<span class="flex-1"><span class="block text-[15px] font-bold text-ink">Mehreen Ali</span><span class="block text-xs text-muted">Firm admin · Dhaka Corporate Counsel · Trial</span></span>'
             f'{btn("Convert to ticket","secondary","sm","inbox",toast="Chat converted to ticket CHT-0881 · transcript attached")}{btn("End chat","ghost","sm","x",toast="Chat ended · the firm can rate the conversation")}</div>'
             f'<ol class="flex-1 flex flex-col gap-3 p-4" aria-label="Chat conversation">{bub}<li class="text-xs text-muted">Mehreen is typing…</li></ol>'
             '<div class="px-3 pt-3 flex flex-wrap gap-2">' + ''.join(btn(q,'secondary','sm',toast='Saved reply inserted') for q in ['Send setup guide','Share status page','Ask for error reference']) + '</div>'
             '<form class="flex items-end gap-2 p-3" onsubmit="return false"><label class="flex-1"><span class="sr-only">Reply</span><textarea rows="2" placeholder="Reply to Mehreen…" class="w-full rounded-md bg-raised border border-line px-3 py-2 text-sm text-ink placeholder:text-muted"></textarea></label>'
             f'<button type="button" aria-label="Send reply" data-toast="Message sent" class="w-11 h-11 rounded-md bg-accent text-accent-on inline-flex items-center justify-center">{ic("arrow-r","w-5 h-5")}</button></form></section>')
    info = card('Firm account', dl([('Firm','Dhaka Corporate Counsel'),('Status', badge('Trial · 14 days left','info')),('Plan','Professional (trial)'),('Open tickets','0'),('Previous chats','2')], '100px') +
                f'<div class="mt-3">{btn("Open firm account","ghost","sm","arrow-r","#vendor-firm")}</div>') + sla_card()
    body = (page_head('Live chat', 'Chats started from the Help and support page inside each firm’s workspace.', f'{badge("You are online","ok")}' + btn('Go offline','secondary','md',None,toast='You are offline · new chats go to other agents')) +
            f'<div class="grid gap-6 xl:grid-cols-[300px_1fr_320px] items-start"><nav aria-label="Chats" class="bg-surface border border-line rounded-lg p-2"><ul class="flex flex-col gap-1">{chats}</ul></nav>{convo}<div class="flex flex-col gap-6">{info}</div></div>')
    return vshell('vendor-chat', 'vendor-chat', VC('Miaki console','Live chat'), body)

def vendor_status():
    comps = card('Components', '<ul class="flex flex-col gap-2.5">' + ''.join(f'<li class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-raised"><span class="flex-1 min-w-[160px] text-sm font-bold text-ink">{c}</span><span class="text-xs text-muted">{u}</span>{badge(s, t)}</li>' for c, u, s, t in [
        ('Firm workspaces','99.98% · 90 days','Operational','ok'),('Client portals','99.97%','Operational','ok'),('AI services','99.80%','Degraded','warn'),('Email notifications','99.99%','Operational','ok'),('File storage and scanning','99.99%','Operational','ok')]) + '</ul>',
        'Update status', dialog='dlg-v-incident')
    inc = card('Incidents and maintenance', timeline([('AI services: slower draft generation · investigating','Today 09:40 · P2 · firm admins notified','bg-warn'),('Scheduled maintenance: database upgrade','Fri 4 Dec, 23:00–23:30 BST · announced','bg-info'),('Resolved: email delays','18 Nov · 22 minutes','bg-ok')]),
               'Schedule maintenance', dialog='dlg-v-maint')
    ann = card('Announcements to firms', table([('Announcement',''),('Audience',''),('Status','')], [
        [t2('New: client portal works on tablets and desktop','Release note · 30 Nov'),'All firm admins',badge('Published','ok')],[t2('Maintenance on 4 Dec','Maintenance notice'),'All firms',badge('Scheduled','info')]], '560px'), 'New announcement', dialog='dlg-v-announce')
    body = (page_head('Platform status', 'What firms see on their status banner and in announcements. Never mentions any firm by name.') +
            f'<div class="grid gap-6 xl:grid-cols-2 items-start">{comps}{inc}</div>' + ann)
    return vshell('vendor-status', 'vendor-status', VC('Miaki console','Platform status'), body)

# ---------------- Administration ----------------
def vendor_team():
    rows = [[person(a, n, e), badge(r, t, False), badge('MFA on','ok'), E(f), f'<span class="whitespace-nowrap">{l}</span>',
             f'<button type="button" aria-label="Actions for {n}" data-dialog="dlg-v-staff" aria-haspopup="dialog" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("more","w-4 h-4")}</button>']
            for a, n, e, r, t, f, l in [('HA','Huzaifa Ahmed','huzaifa.ahmed@miaki.co','Owner','accent','All firms','Today'),('FU','Farhana Urmi','farhana.urmi@miaki.co','Support lead','info','All firms','Now'),
                                        ('NR','Nabila Rahman','nabila@miaki.example','Support agent','neutral','All firms','Now'),('IH','Imran Hossain','imran@miaki.example','Onboarding manager','neutral','Assigned firms','1 h ago'),
                                        ('TB','Tahmid Bari','tahmid@miaki.example','Billing','neutral','All firms','Yesterday'),('SD','Sadia Dey','sadia@miaki.example','Engineering','neutral','Escalated tickets','Today')]]
    areas = ['Firms','Onboarding','Plans','Billing','Support','Status','Team','Audit','Firm content']
    mx = [('Owner',['Manage','Manage','Manage','Manage','Manage','Manage','Manage','Read','No access']),('Support lead',['Read','—','Read','—','Manage','Manage','—','Read','No access']),
          ('Support agent',['Read','—','—','—','Work','Read','—','—','No access']),('Onboarding manager',['Manage','Manage','Read','—','Work','—','—','—','No access']),
          ('Billing',['Read','—','Read','Manage','—','—','—','—','No access']),('Engineering',['—','—','—','—','Escalations','Manage','—','—','No access'])]
    chip = lambda v: badge(v, 'bad' if v == 'No access' else 'accent' if v == 'Manage' else 'info' if v in ('Work','Escalations') else 'neutral', False) if v != '—' else '<span class="text-muted">—</span>'
    matrix = card('Role permissions', table([('Role','')] + [(x, '') for x in areas], [[t1(r)] + [chip(v) for v in vs] for r, vs in mx], '980px') +
                  '<p class="mt-3 text-xs text-muted">“Firm content” (matters, clients, documents, messages, notes) is not available to any Miaki role. There is no override.</p>')
    body = (page_head('Miaki team', 'Staff who can use this console. MFA is required for everyone.', btn('Invite staff','primary','md','plus',dialog='dlg-v-invite')) +
            card(None, table([('Person',''),('Role',''),('Security',''),('Firms',''),('Last active',''),('','w-12')], rows, '900px'), pad='p-4') + matrix)
    return vshell('vendor-team', 'vendor-team', VC('Miaki console','Miaki team'), body)

def vendor_audit():
    rows = [[f'<span class="whitespace-nowrap tnum">{w}</span>', person(a, n), E(ac), E(f), badge(c, t, False)] for w, a, n, ac, f, c, t in [
        ('Today 10:31','FU','Farhana Urmi','Replied to TCK-2047','Rahman & Partners','Support','info'),('Today 09:40','SD','Sadia Dey','Set AI services to Degraded','Platform','Status','warn'),
        ('Yesterday 16:12','IH','Imran Hossain','Created portal chowdhury.legalops.example','Chowdhury Law Chambers','Onboarding','accent'),('Yesterday 15:02','MA','Huzaifa Ahmed','Changed plan Core → Professional (trial)','Dhaka Corporate Counsel','Plans','neutral'),
        ('28 Nov 09:00','TB','Tahmid Bari','Sent payment reminder INV-2026-0118','Karim Associates','Billing','neutral'),('27 Nov 21:14','—','Unknown','Failed console sign-in (3 attempts)','Console','Security','bad')]]
    body = (page_head('Audit log', 'Everything Miaki staff do in this console. Append-only. Each firm can request the entries about its account.', btn('Export','secondary','md','download',dialog='dlg-export')) +
            f'<div class="flex flex-wrap gap-2">{filt("Staff",["Anyone","Farhana Urmi","Imran Hossain","Huzaifa Ahmed"],"va-s")}{filt("Firm",["Any firm","SN&A Legal","Rahman & Partners","Chowdhury Law Chambers"],"va-f")}{filt("Category",["Any category","Onboarding","Plans","Billing","Support","Status","Security"],"va-c")}</div>' +
            card(None, table([('When',''),('Staff',''),('Action',''),('Firm',''),('Category','')], rows, '900px'), pad='p-4'))
    return vshell('vendor-audit', 'vendor-audit', VC('Miaki console','Audit log'), body)

# ---------------- Firm side: support and subscription ----------------
def channels():
    return ('<div class="grid gap-3 md:grid-cols-3">' +
            linkcard('inbox', 'Create a support ticket', 'For anything that can wait for a written answer. Track it under My tickets.', dialog='dlg-ticket') +
            linkcard('message', 'Live chat', 'Online now · usually answers in 2 minutes. Sunday–Thursday, 09:00–18:00.', dialog='dlg-chat') +
            f'<a href="tel:+88096000000" class="flex items-start gap-3 p-4 rounded-lg bg-surface border border-line hover:border-line-strong"><span class="text-accent">{ic("phone")}</span><span class="flex-1"><span class="block text-sm font-bold text-ink">Call {VENDOR} support</span>'
            f'<span class="block text-xs text-muted">{VENDOR_PHONE} · business hours. Critical outages: 24/7.</span></span><span class="text-muted">{ic("arrow-r","w-4 h-4")}</span></a></div>')

def support():
    rows = [[f'<button type="button" class="text-left hover:underline" data-toast="{i} opened">{t2(s, i)}</button>', chan(c), badge(p, pt), badge(st, stt), E(by), f'<span class="whitespace-nowrap">{d}</span>']
            for i, s, c, p, pt, st, stt, by, d in [('TCK-2045','AI drafts are slow today','Ticket','P2 · High','warn','Escalated','ai','Farid Hossain','Today'),
                                                   ('CHT-0861','Exporting the matters list','Live chat','P4 · Low','neutral','Resolved','ok','Rahman Kabir','20 Nov')]]
    thread = card('TCK-2045 · AI drafts are slow today', timeline([(f'{VENDOR}: Engineering is working on it. Drafts still complete, but take up to 2 minutes. Next update by 13:00.','Today 11:10 · Farhana Urmi','bg-ai'),
                                                                   ('You: AI assessment drafts are taking several minutes since this morning.','Today 09:35 · Farid Hossain','bg-line-strong')]) +
                  '<div class="mt-4">' + field('Reply','',ph=f'Write to {VENDOR} support…',kind='textarea',id_='fs-reply',hint='Do not include client names, matter details or documents.') + '</div>'
                  f'<div class="mt-3 flex flex-wrap gap-2">{btn("Send","primary","md","arrow-r",toast=f"Reply sent to {VENDOR} support")}{btn("Mark resolved","secondary","md","check",toast="Ticket resolved · thank you")}</div>')
    body = (page_head(f'{VENDOR} support', f'Help from the platform team. {VENDOR} staff cannot see your matters, clients or documents, so describe the problem and share error references.', btn('Platform status','secondary','md','shield',dialog='dlg-pstatus')) +
            note('AI services are running slower than usual. Drafts still work. Updated today 11:10.', 'warn', 'alert') + channels() +
            card('My tickets', table([('Ticket',''),('Channel',''),('Priority',''),('Status',''),('Raised by',''),('Updated','')], rows, '820px') +
                 '<p class="mt-3 text-xs text-muted">Firm admins see every ticket from the firm; other staff see their own.</p>') +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2">{thread}</div>{sla_card()}</div>')
    return shell('support', 'Help & Support', '<a href="#help" class="hover:text-ink hover:underline">Help and support</a> &nbsp;/&nbsp; Platform support', body)

def settings_subscription():
    usage = ''.join(f'<li><div class="flex items-baseline gap-2 mb-1.5"><span class="text-sm font-bold text-ink flex-1">{l}</span><span class="text-xs text-muted tnum">{v}</span></div>{bar(p, "bg-warn" if p >= 80 else "bg-info")}</li>' for l, v, p in [
        ('Staff seats','48 of 60',80),('Storage','182 GB of 500 GB',36),('AI credits this month','6,800 of 10,000',68)])
    content = (f'<div class="grid gap-6 xl:grid-cols-2 items-start">' +
               card('Plan', dl([('Plan','Enterprise · annual'),('Modules','All 8'),('Renews','01 Mar 2027'),('Portal address','sna.legalops.example'),('Data region','Bangladesh')], '110px') +
                    f'<div class="mt-4 flex flex-wrap gap-2">{btn("Request a change","secondary","sm","edit",dialog="dlg-ticket")}{btn("Add seats","secondary","sm","plus",dialog="dlg-ticket")}</div>') +
               card('Usage', f'<ul class="flex flex-col gap-4">{usage}</ul>') + '</div>' +
               card('Invoices', table([('Invoice',''),('Period',''),('Amount',''),('Status','')], [[t1('INV-2026-0132'),'Q4 2026','<span class="tnum">BDT 6,30,000</span>',badge('Paid','ok')],[t1('INV-2026-0097'),'Q3 2026','<span class="tnum">BDT 6,30,000</span>',badge('Paid','ok')]], '520px')) +
               card('Your data', f'<p class="text-sm text-muted">Your firm owns its data. {VENDOR} cannot open it. You can download a full export at any time; it is prepared inside your portal and only firm admins can download it.</p>'
                    f'<div class="mt-3">{btn("Request full data export","secondary","md","download",dialog="dlg-export-data")}</div>'))
    return settings_page('settings-subscription', 'Subscription', f'Your plan, usage and invoices with {VENDOR}, the platform provider. Only firm administrators see this page.', content, 'Subscription')
