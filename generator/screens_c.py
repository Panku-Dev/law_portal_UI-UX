from kit import *

def phone(title, inner, tab='Home'):
    tabs_ = ''.join(f'<a href="#portal" class="flex flex-col items-center gap-1 min-w-[56px] min-h-[44px] text-[11px] font-bold {"text-accent-text" if l==tab else "text-muted"}" {"aria-current=page" if l==tab else ""}>{ic(i,"w-[22px] h-[22px]")}{l}</a>'
                    for i, l in [('home','Home'),('briefcase','Matters'),('file','Documents'),('message','Messages'),('user','Profile')])
    return (f'<figure class="flex flex-col items-center gap-3"><div class="w-[360px] max-w-full h-[760px] rounded-[40px] border-[10px] border-[#1C2F45] bg-canvas overflow-hidden flex flex-col shadow-2xl">'
            f'<div class="flex justify-between px-6 pt-3 pb-1 text-xs font-bold text-ink"><span>9:41</span><span>5G</span></div>'
            f'<div class="flex-1 overflow-y-auto">{inner}</div><nav aria-label="Portal" class="flex justify-around border-t border-line bg-surface px-2 pt-2 pb-5">{tabs_}</nav></div>'
            f'<figcaption class="text-sm text-muted">{title}</figcaption></figure>')

def portal():
    home = ('<div class="bg-side px-5 pt-4 pb-16 text-white"><div class="flex items-center justify-between"><span class="font-serif text-lg font-semibold" data-firm-name>Your Firm</span>'
            f'<button type="button" aria-label="Notifications, 2 new" class="relative w-11 h-11 rounded-md bg-white/10 inline-flex items-center justify-center">{ic("bell")}<span class="absolute top-2.5 right-2.5 w-2 h-2 rounded-full bg-bad"></span></button></div>'
            '<p class="mt-4 text-sm text-side-ink">Meghna Agro Industries Ltd.</p><p class="font-serif text-[26px] leading-8 font-semibold">Hello, Mr. Kabir</p></div>'
            '<div class="-mt-11 px-4 flex flex-col gap-4 pb-6">'
            f'<section class="bg-surface border border-line rounded-lg p-4 shadow-lg flex flex-col gap-2"><span>{badge("Action needed · due 3 Dec","warn")}</span><p class="text-base font-bold text-ink">Upload signed board resolution</p><p class="text-[13px] text-muted">Shareholder dispute · requested by Nusrat Jahan</p>'
            f'<a href="#portal" class="mt-1 h-12 rounded-md bg-accent text-accent-on font-bold text-[15px] inline-flex items-center justify-center gap-2">{ic("upload","w-4 h-4")}Upload document</a></section>'
            '<div class="flex items-center justify-between"><h2 class="font-serif text-lg font-semibold text-ink">My matters</h2><a href="#portal" class="text-sm font-bold text-accent-text">See all</a></div>' +
            ''.join(f'<a href="#portal" class="block bg-surface border border-line rounded-lg p-4"><span class="flex justify-between gap-2"><span class="text-sm font-bold text-ink">{t}</span>{badge(s,tn)}</span>'
                    f'<span class="block mt-3">{bar(p,"bg-accent")}</span><span class="block mt-2 text-xs text-muted">{n}</span></a>'
                    for t, s, tn, p, n in [('Shareholder dispute','In preparation','info',40,'Next: hearing on 8 Dec 2026'),('Trade licence renewal','Your action','warn',60,'We need your rental agreement')]) +
            '<section class="bg-surface border border-line rounded-lg p-4"><h2 class="text-sm font-bold text-ink mb-3">Recent updates</h2><ul class="flex flex-col gap-3">' +
            ''.join(f'<li><span class="block text-sm text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></li>' for t, w in [('Hearing date confirmed: 8 December','Shareholder dispute · yesterday'),('Memorandum & Articles verified','Shareholder dispute · 24 Nov')]) +
            '</ul></section></div>')
    steps = ''.join(f'<li class="flex gap-3"><span class="mt-0.5 w-5 h-5 rounded-full shrink-0 {c}"></span><span><span class="block text-sm {w}">{t}</span><span class="block text-xs text-muted">{d}</span></span></li>'
                    for t, d, c, w in [('Request received','12 Oct 2026','bg-accent','text-ink'),('Initial review complete','26 Nov 2026','bg-accent','text-ink'),
                                       ('Preparing for hearing','Now · waiting for your document','border-2 border-accent bg-canvas','font-bold text-ink'),('Hearing','8 Dec 2026, High Court Division','border-2 border-line-strong','text-muted'),('Outcome and closure','We will update you here','border-2 border-line-strong','text-muted')])
    mv = (f'<div class="px-4 pt-2 pb-6 flex flex-col gap-4"><a href="#portal" class="inline-flex items-center gap-1 min-h-[44px] text-sm font-bold text-accent-text">{ic("chev-l","w-4 h-4")}Home</a>'
          f'<div><span>{badge("In preparation","info")}</span><h1 class="mt-2 font-serif text-[24px] leading-7 font-semibold text-ink">Shareholder dispute: share transfer validity</h1><p class="text-xs text-muted mt-1">Matter MTR-2026-0142</p></div>'
          f'<section class="bg-surface border border-line rounded-lg p-4 flex items-center gap-3">{avatar("NJ","w-11 h-11 text-sm")}<span class="flex-1"><span class="block text-xs text-muted">Your contact</span><span class="block text-[15px] font-bold text-ink">Nusrat Jahan</span></span>'
          f'<a href="#portal" aria-label="Message Nusrat Jahan" class="w-11 h-11 rounded-md bg-raised border border-line inline-flex items-center justify-center text-ink">{ic("message")}</a></section>'
          f'<section class="bg-surface border border-line rounded-lg p-4"><h2 class="text-sm font-bold text-ink mb-3">Progress</h2><ol class="flex flex-col gap-3">{steps}</ol></section>'
          '<section class="bg-surface border border-line rounded-lg p-4"><h2 class="text-sm font-bold text-ink mb-3">Shared documents</h2>'
          f'<a href="#portal" class="flex items-center gap-3 min-h-[44px] text-sm text-ink">{ic("file","w-4 h-4")}<span class="flex-1">Memorandum & Articles.pdf</span>{badge("Verified","ok")}</a>'
          f'<a href="#portal" class="flex items-center gap-3 min-h-[44px] text-sm text-ink">{ic("file","w-4 h-4")}<span class="flex-1">Hearing notice.pdf</span>{badge("New","info")}</a></section></div>')
    up = (f'<div class="px-4 pt-2 pb-6 flex flex-col gap-4"><a href="#portal" class="inline-flex items-center gap-1 min-h-[44px] text-sm font-bold text-accent-text">{ic("chev-l","w-4 h-4")}Back</a>'
          '<h1 class="font-serif text-[24px] leading-7 font-semibold text-ink">Upload signed board resolution</h1><p class="text-sm text-muted">For: Shareholder dispute. Please upload a clear scan of all signed pages.</p>'
          f'<label class="flex flex-col items-center justify-center gap-2 h-40 rounded-lg border-2 border-dashed border-line-strong bg-surface text-center cursor-pointer"><span class="text-accent">{ic("upload","w-7 h-7")}</span><span class="text-[15px] font-bold text-ink">Choose a file or take a photo</span><span class="text-xs text-muted">PDF, JPG or PNG · up to 20 MB</span><input type="file" class="sr-only" id="p-file"></label>'
          f'<div class="flex items-center gap-3 p-3 rounded-md bg-surface border border-line">{ic("file","w-5 h-5")}<span class="flex-1"><span class="block text-sm font-bold text-ink">Board_resolution_signed.pdf</span><span class="block text-xs text-muted">2.1 MB · ready to send</span></span><button type="button" aria-label="Remove file" class="w-11 h-11 inline-flex items-center justify-center text-muted">{ic("x","w-4 h-4")}</button></div>'
          + field('Note for your lawyer (optional)','All four directors have signed. The original is with our company secretary.',kind='textarea',id_='p-note') +
          '<button type="button" class="h-12 rounded-md bg-accent text-accent-on font-bold text-[15px]">Send to <span data-firm-name>Your Firm</span></button>'
          '<p class="text-xs text-muted text-center">Your lawyer will check the document. It shows as “Received” until it is verified.</p></div>')
    body = (page_head('Client portal','Mobile-first web portal for client users. Clients only see what the firm has approved for them.') +
            '<div class="flex flex-wrap gap-8 justify-center xl:justify-start">' + phone('Home', home) + phone('Matter view', mv, 'Matters') + phone('Upload a requested document', up, 'Matters') + '</div>')
    return (f'<section class="screen" id="screen-portal" data-screen="portal" hidden><div class="min-h-screen px-4 md:px-8 pt-6 pb-24 flex flex-col gap-6 max-w-[1320px]">{proto_bar()}{body}</div></section>')

def proto_bar():
    return (f'<div data-proto class="flex flex-wrap items-center gap-3 p-3 rounded-lg bg-surface border border-line"><span class="text-sm text-muted flex-1">Prototype views outside the firm workspace</span>'
            f'{btn("Firm workspace","secondary","sm","home","#dashboard")}{btn("Client portal","secondary","sm","phone","#portal")}{btn("Platform console","secondary","sm","globe","#platform")}</div>')

def platform():
    side = ('<aside class="hidden lg:flex flex-col gap-6 w-[248px] shrink-0 bg-side border-r border-side-line px-4 py-5 sticky top-0 h-screen">'
            f'<div class="flex items-center gap-3 px-1"><span class="inline-flex items-center justify-center w-10 h-10 rounded-md bg-white/10 text-white">{ic("globe")}</span><span><span class="block text-base font-bold text-white">Platform console</span><span class="block text-xs text-side-muted">Product owner</span></span></div>'
            '<nav aria-label="Platform" class="flex flex-col gap-0.5">' +
            ''.join(f'<a href="#platform" class="flex items-center gap-3 h-10 px-3 rounded-md text-sm {"bg-white/10 text-white font-bold" if l=="Law firms" else "text-side-ink hover:bg-white/5"}">{ic(i)}{l}</a>' for i, l in [('building','Law firms'),('grid','Plans and modules'),('chart','Usage'),('shield','Audit log'),('settings','Platform settings')]) +
            '</nav></aside>')
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*x, href='#platform') for x in [
        ('gold','Law firms','4','1 onboarding','building'),('blue','Active users','212','+18 this month','users'),('green','Matters opened this month','1,284','+9% vs October','briefcase'),('sky','Client portal users','590','71% active','phone')]) + '</div>'
    rows = [[t2(n,d), badge(s,st), E(p), f'<span class="tnum">{u}</span>', f'<span class="tnum">{m}</span>', f'<span class="whitespace-nowrap">{c}</span>',
             f'<button type="button" aria-label="Open {n}" class="w-8 h-8 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("chev-r","w-4 h-4")}</button>']
            for n, d, s, st, p, u, m, c in [('SN&A Legal','sna.yourplatform.example','Live','ok','All 8 modules','48','128','Mar 2026'),('Rahman & Partners','rahman.yourplatform.example','Live','ok','Core + Portal','31','64','Jun 2026'),
                                             ('Chowdhury Law Chambers','chowdhury.yourplatform.example','Onboarding','warn','Core','6','0','Nov 2026'),('Dhaka Corporate Counsel','dcc.yourplatform.example','Trial · 14 days left','info','All 8 modules','12','9','Nov 2026')]]
    tbl = '<section class="bg-surface border border-line rounded-lg p-4">' + table([('Firm',''),('Status',''),('Plan',''),('Users',''),('Active matters',''),('Since',''),('','w-12')], rows, '820px') + '</section>'
    mods = ''.join(f'<li class="flex items-center gap-3 py-2 border-b border-line last:border-0"><span class="flex-1 text-sm text-ink">{m}</span>'
                   f'<button type="button" role="switch" aria-checked="{"true" if on else "false"}" aria-label="{m}" class="w-11 h-6 rounded-full p-0.5 {"bg-accent" if on else "bg-line-strong"}"><span class="block w-5 h-5 rounded-full bg-white {"translate-x-5" if on else ""}"></span></button></li>'
                   for m, on in [('Client 360 and intake',True),('Matter management',True),('AI legal intelligence',False),('Knowledge and archive',False),('Resource and capacity',True),('Client portal',True),('Compliance and renewals',True),('Reports and dashboards',True)])
    det = (f'<section class="bg-surface border border-line rounded-lg p-5 flex flex-col gap-4"><div class="flex items-start justify-between gap-3"><div><p class="text-xs font-bold uppercase tracking-wider text-muted">Selected firm</p><h2 class="mt-1 font-serif text-[22px] font-semibold text-ink">Chowdhury Law Chambers</h2><p class="text-[13px] text-muted">Firm admin: Tasnim Chowdhury</p></div>{badge("Onboarding","warn")}</div>'
           '<ol class="flex flex-col gap-2 text-sm">' + ''.join(f'<li class="flex items-center gap-2"><span class="{c}">{ic(i,"w-4 h-4")}</span><span class="text-ink">{t}</span></li>' for t, i, c in [('Firm workspace created','check','text-ok'),('Admin invited and signed in','check','text-ok'),('Branding uploaded','clock','text-warn'),('Practice areas and statuses configured','clock','text-warn'),('First matters imported','clock','text-muted')]) + '</ol>'
           f'<div><p class="mb-1 text-xs font-bold uppercase tracking-wider text-muted">Enabled modules</p><ul>{mods}</ul></div>'
           f'<div class="flex flex-wrap gap-2">{btn("Open as support (audited)","secondary","sm","eye")}{btn("Save modules","primary","sm","check")}</div>'
           '<p class="text-xs text-muted">Support access to a firm’s workspace is time-limited, needs the firm’s approval and is logged. Platform staff cannot read legal content by default.</p></section>')
    body = (page_head('Law firms','Each firm gets its own isolated workspace, branding, users and settings.', badge('Phase 3 · multi-firm','accent',False) + btn('Onboard a firm','primary','md','plus')) + k +
            f'<div class="grid gap-6 2xl:grid-cols-3 items-start"><div class="2xl:col-span-2">{tbl}</div>{det}</div>')
    return (f'<section class="screen" id="screen-platform" data-screen="platform" hidden><div class="lg:flex min-h-screen">{side}<div class="flex-1 min-w-0 flex flex-col">'
            f'<header class="flex flex-wrap items-center gap-3 px-4 md:px-8 py-4 border-b border-line"><p class="text-sm text-muted flex-1">Platform console &nbsp;/&nbsp; Law firms</p>{iconbtn("bell","Notifications")}{person("PA","Platform Admin","Product owner")}</header>'
            f'<main class="flex-1 px-4 md:px-8 pt-6 pb-24 flex flex-col gap-6 max-w-[1320px] w-full">{proto_bar()}{body}</main></div></div></section>')
