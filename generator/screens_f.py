"""Client portal — responsive web app. Every screen shows only client-visible, approved content.

Layout
- < 768 px (phones): compact brand header + bottom tab bar (max 5), 48 px controls, single column.
- ≥ 768 px (tablet, desktop): sticky top bar with brand, horizontal navigation, notifications and account;
  content up to 1152 px wide in 2–3 column layouts. No phone frames."""
from kit import *
from screens_c import proto_bar

PTABS = [('home','Home','portal-home'),('briefcase','Matters','portal-matters'),('file','Documents','portal-docs'),('message','Messages','portal-messages'),('user','Profile','portal-profile')]
WRAP = 'w-full max-w-6xl mx-auto px-4 md:px-6'

def portal_brand(sub='Client portal', compact=False):
    return (f'<a href="#portal-home" class="flex items-center gap-3 min-h-[44px]"><span class="inline-flex items-center justify-center w-9 h-9 rounded-md border border-accent text-accent bg-side-active" data-firm-logo>{ic("scale","w-5 h-5")}</span>'
            f'<span class="min-w-0 {"md:hidden lg:block" if compact else ""}"><span class="block font-display text-lg leading-5 font-semibold text-white whitespace-nowrap" data-firm-name>Your Firm</span><span class="block text-xs text-side-muted whitespace-nowrap">{sub}</span></span></a>')

def pscreen(sid, inner, tab=None, chrome=True):
    """Responsive portal shell. chrome=False for signed-out screens (no navigation)."""
    top = ''.join(f'<a href="#{t}" class="shrink-0 inline-flex items-center gap-2.5 h-11 px-2.5 xl:px-3.5 rounded-md text-sm whitespace-nowrap {"bg-side-active text-side-active-ink font-bold" if l==tab else "text-side-ink hover:bg-white/5"}" {"aria-current=page" if l==tab else ""}><span class="hidden xl:inline-flex shrink-0">{ic(i,"w-4 h-4")}</span>{l}</a>' for i, l, t in PTABS)
    bottom = ''.join(f'<a href="#{t}" class="flex flex-col items-center justify-center gap-1.5 flex-1 min-h-[56px] text-xs font-bold {"text-accent-text" if l==tab else "text-muted"}" {"aria-current=page" if l==tab else ""}>{ic(i,"w-[22px] h-[22px]")}{l}</a>' for i, l, t in PTABS)
    proto = f'<div class="hidden md:block bg-canvas"><div class="{WRAP} pt-3">{proto_bar()}</div></div>'
    if chrome:
        head = (f'<header class="sticky top-0 z-30 bg-side border-b border-side-line"><div class="{WRAP} h-16 flex items-center gap-3 lg:gap-4"><span class="shrink-0">{portal_brand(compact=True)}</span>'
                f'<nav aria-label="Portal sections" class="hidden md:flex items-center gap-0.5 lg:gap-1 ml-1 lg:ml-4">{top}</nav>'
                f'<div class="ml-auto flex items-center gap-2"><button type="button" data-dialog="dlg-p-org" aria-haspopup="dialog" aria-label="Switch organisation. Current: Meghna Agro Industries" class="hidden md:inline-flex shrink-0 items-center gap-1.5 h-11 px-3 rounded-md bg-white/10 text-white hover:bg-white/15 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent" title="Switch organisation">{ic("building","w-4 h-4")}{ic("chev-d","w-4 h-4")}</button><a href="#portal-updates" aria-label="Notifications, 2 new" class="relative w-11 h-11 rounded-md bg-white/10 inline-flex items-center justify-center text-white">{ic("bell")}<span class="absolute top-2.5 right-2.5 w-2 h-2 rounded-full bg-bad" aria-hidden="true"></span></a>'
                f'<a href="#portal-profile" class="hidden md:inline-flex shrink-0 items-center gap-2.5 h-11 px-1.5 xl:pr-3 rounded-md hover:bg-white/5" aria-label="Profile: Mahbub Kabir, Meghna Agro Industries">{avatar("MK")}<span class="hidden xl:block text-left whitespace-nowrap"><span class="block text-sm font-bold text-white">Mahbub Kabir</span><span class="block text-xs text-side-muted">Meghna Agro Industries</span></span></a></div></div></header>')
        nav = f'<nav aria-label="Portal sections" class="md:hidden fixed bottom-0 inset-x-0 z-30 flex bg-surface border-t border-line px-1 pt-1 pb-[max(8px,env(safe-area-inset-bottom))]">{bottom}</nav>'
        main = f'<main class="flex-1 {WRAP} pt-5 md:pt-8 pb-28 md:pb-16 flex flex-col gap-5 md:gap-6">{inner}</main>'
    else:
        head, nav, main = '', '', f'<main class="flex-1 flex">{inner}</main>'
    return f'<section class="screen" id="screen-{sid}" data-screen="{sid}" hidden><div class="min-h-screen flex flex-col bg-canvas">{proto}{head}{main}{nav}</div></section>'

def ptop(title, back=None, back_label='Back', sub=None, actions=''):
    b = f'<a href="#{back}" class="inline-flex items-center gap-1 min-h-[44px] text-sm font-bold text-accent-text hover:underline">{ic("chev-l","w-4 h-4")}{back_label}</a>' if back else ''
    s = f'<p class="mt-1 text-sm md:text-[15px] text-muted max-w-2xl">{E(sub)}</p>' if sub else ''
    a = f'<div class="flex flex-wrap items-center gap-2">{actions}</div>' if actions else ''
    return (f'<div class="flex flex-col gap-1">{b}<div class="flex flex-wrap items-end justify-between gap-4"><div><h1 class="font-display text-[26px] leading-8 md:text-[32px] md:leading-10 font-semibold text-ink">{E(title)}</h1>{s}</div>{a}</div></div>')

def pbtn(label, href=None, v='primary', icon=None, full=True, **kw):
    """48 px CTA; full width on phones, natural width from md up unless full=True on a narrow column."""
    return btn(label, v, 'md', icon, href, extra=f'h-12 text-[15px] {"w-full" if full else "w-full md:w-auto"}', **kw)

def pcard(body, extra='', title=None, action=None, href=None):
    a = f'<a href="{href}" class="text-sm font-bold text-accent-text hover:underline min-h-[44px] inline-flex items-center">{E(action)}</a>' if action else ''
    h = f'<div class="flex items-center justify-between gap-3 mb-3"><h2 class="text-base font-bold text-ink">{E(title)}</h2>{a}</div>' if title else ''
    return f'<section class="bg-surface border border-line rounded-lg p-4 md:p-5 {extra}">{h}{body}</section>'

def mrow(ini, t, sub, s, tn, nxt, href='#portal-matter', p=None):
    pr = f'<span class="block mt-3">{bar(p,"bg-accent")}</span>' if p is not None else ''
    return (f'<a href="{href}" class="flex flex-col bg-surface border border-line rounded-lg p-4 min-h-[44px] hover:border-line-strong"><span class="flex items-start gap-3"><span class="w-11 h-11 rounded-md bg-accent-subtle text-accent-text font-display font-semibold inline-flex items-center justify-center shrink-0" aria-hidden="true">{ini}</span>'
            f'<span class="flex-1 min-w-0"><span class="block text-[15px] font-bold text-ink">{t}</span><span class="block text-xs text-muted">{sub}</span></span>{badge(s, tn)}</span>{pr}<span class="block mt-2 text-xs text-muted">{nxt}</span></a>')

def lawyer_card():
    return pcard(f'<div class="flex items-center gap-3">{avatar("NJ","w-11 h-11 text-sm")}<span class="flex-1"><span class="block text-xs text-muted">Your lawyer</span><span class="block text-[15px] font-bold text-ink">Nusrat Jahan</span><span class="block text-xs text-muted">Usually replies within 1 business day</span></span></div>'
                 f'<div class="mt-3 grid grid-cols-2 gap-2">{btn("Message","secondary","md","message","#portal-messages",extra="h-12")}{btn("Book a call","secondary","md","phone",dialog="dlg-p-call",extra="h-12")}</div>')

# ---------------- Signed out ----------------
def auth(title, sub, form):
    return (f'<div class="w-full grid md:grid-cols-2"><div class="bg-side px-5 md:px-12 pt-8 pb-10 md:py-12 flex flex-col justify-between gap-8">{portal_brand("Client portal · secure sign-in")}'
            '<div class="hidden md:block"><p class="font-display text-[34px] leading-10 font-semibold text-white max-w-md">Your matters, documents and lawyer in one place.</p>'
            '<p class="mt-3 text-sm text-side-ink max-w-md">See progress, answer requests and share documents securely, from any device.</p></div>'
            '<p class="hidden md:block text-xs text-side-muted">Sample data · prototype</p></div>'
            f'<div class="flex items-start md:items-center justify-center px-4 py-8 md:py-12"><div class="w-full max-w-sm flex flex-col gap-6">'
            f'<div><h1 class="font-display text-[28px] leading-9 font-semibold text-ink">{E(title)}</h1><p class="mt-1 text-sm text-muted">{E(sub)}</p></div>{form}</div></div></div>')

def portal_signin():
    form = ('<form class="flex flex-col gap-4" onsubmit="return false">' +
            field('Email','',ph='you@company.com',id_='ps-email').replace('h-10','h-12') + field('Password','',ph='••••••••',id_='ps-pass').replace('h-10','h-12').replace('<input ','<input type="password" ') +
            pbtn('Sign in', '#portal-mfa', icon='arrow-r') +
            '<a href="#portal-forgot" class="text-center text-sm font-bold text-accent-text min-h-[44px] inline-flex items-center justify-center hover:underline">Forgot password?</a>'
            '<p class="text-xs text-muted text-center">Wrong details show one message without saying which part. Accounts lock after repeated attempts. Client administrators confirm a code next.</p></form>')
    return pscreen('portal-signin', auth('Sign in', 'Use the email your firm invited.', form), chrome=False)

def portal_forgot():
    form = ('<form class="flex flex-col gap-4" onsubmit="return false">' + field('Email','',ph='you@company.com',id_='pf-email').replace('h-10','h-12') +
            pbtn('Send reset link', '#portal-signin', toast='If an account exists for that email, a reset link is on its way.') +
            f'<a href="#portal-signin" class="inline-flex items-center justify-center gap-1 min-h-[44px] text-sm font-bold text-accent-text hover:underline">{ic("chev-l","w-4 h-4")}Back to sign in</a></form>')
    return pscreen('portal-forgot', auth('Reset your password', 'If the email matches an account, we send a reset link. The message is the same either way.', form), chrome=False)

# ---------------- Signed in ----------------
def portal_home():
    hero = (f'<section class="rounded-xl bg-side border border-side-line px-5 py-6 md:px-8 md:py-8 flex flex-wrap items-end justify-between gap-4"><div><button type="button" data-dialog="dlg-p-org" aria-haspopup="dialog" class="inline-flex items-center gap-1.5 min-h-[44px] -my-2 text-sm text-side-ink hover:text-white"><span>Meghna Agro Industries Ltd.</span><span class="underline">Switch</span>{ic("chev-d","w-4 h-4")}</button>'
            '<h1 class="font-display text-[28px] leading-9 md:text-[34px] md:leading-10 font-semibold text-white">Hello, Mr. Kabir</h1><p class="mt-1 text-sm text-side-ink">You have 5 actions to do (1 overdue) and a hearing on 8 December.</p></div>'
            f'<div class="hidden md:flex gap-2">{btn("Message my lawyer","secondary","md","message","#portal-messages")}</div></section>')
    todo = [a for a in PACTIONS if a['st'][0] in ('Overdue','To do')]
    action = (f'<section class="flex flex-col gap-2"><div class="flex items-center justify-between"><h2 class="font-display text-xl font-semibold text-ink">Your actions · {len(todo)}</h2>'
              f'<a href="#portal-actions" class="text-sm font-bold text-accent-text min-h-[44px] inline-flex items-center hover:underline">See all</a></div>' + ''.join(paction(a) for a in todo[:3]) + '</section>')
    counts = '<div class="grid grid-cols-3 gap-2 md:gap-3">' + ''.join(f'<a href="{h}" class="bg-surface border border-line rounded-lg p-3 md:p-4 min-h-[44px] hover:border-line-strong"><span class="block text-[22px] md:text-[28px] font-bold text-ink tnum">{v}</span><span class="block text-xs text-muted">{l}</span></a>'
                                                                       for v, l, h in [('2','Active matters','#portal-matters'),('5','Actions to do','#portal-actions'),('1','Upcoming hearing','#portal-matter')]) + '</div>'
    mats = (f'<section class="flex flex-col gap-3"><div class="flex items-center justify-between"><h2 class="font-display text-xl font-semibold text-ink">My matters</h2><a href="#portal-matters" class="text-sm font-bold text-accent-text min-h-[44px] inline-flex items-center hover:underline">See all</a></div>'
            '<div class="grid gap-3 sm:grid-cols-2">' + mrow('SD','Shareholder dispute','Corporate litigation','In preparation','info','Next: hearing on 8 Dec 2026', p=72) +
            mrow('TL','Trade licence renewal','Compliance','Your action','warn','We need your rental agreement','#portal-action', p=60) + '</div></section>')
    upd = pcard('<ul class="flex flex-col gap-3">' + ''.join(f'<li><a href="{h}" class="block min-h-[44px] hover:underline"><span class="block text-sm text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></a></li>'
                for t, w, h in [('Hearing date confirmed: 8 December','Shareholder dispute · yesterday','#portal-matter'),('Hearing notice shared','Shareholder dispute · 2 h ago','#portal-docs'),('Memorandum & Articles verified','Shareholder dispute · 24 Nov','#portal-docs')]) + '</ul>',
                title='Recent updates', action='All updates', href='#portal-updates')
    body = hero + f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-5 md:gap-6">{action}{counts}{mats}</div><div class="flex flex-col gap-5 md:gap-6">{upd}{lawyer_card()}</div></div>'
    return pscreen('portal-home', body, 'Home')

def portal_matters():
    search = ('<label class="relative block w-full md:w-80"><span class="sr-only">Search matters</span><span class="absolute left-3 top-1/2 -translate-y-1/2 text-muted">' + ic('search','w-4 h-4') +
              '</span><input type="search" placeholder="Search matters" class="h-12 w-full rounded-md bg-surface border border-line pl-9 pr-3 text-[15px] text-ink placeholder:text-muted"></label>')
    body = (ptop('My matters', sub='Matters your organisation has authorised you to see.') +
            f'<div class="flex flex-col md:flex-row md:items-center gap-3">{search}{pills(["All · 3","Active · 2","Needs action · 1","Completed · 1"], touch=True)}</div>' +
            '<div class="grid gap-3 md:gap-4 sm:grid-cols-2 lg:grid-cols-3">' +
            mrow('SD','Shareholder dispute','MTR-2026-0142 · Corporate','In preparation','info','Next date 8 Dec 2026', p=72) +
            mrow('TL','Trade licence renewal','MTR-2026-0109 · Compliance','Your action','warn','Due 27 Nov · overdue','#portal-action', p=60) +
            mrow('LA','Land acquisition advisory','MTR-2025-0311 · Property','Completed','ok','Closed 14 Aug 2026', p=100) + '</div>')
    return pscreen('portal-matters', body, 'Matters')

def portal_matter():
    steps = ''.join(f'<li class="flex items-start gap-3"><span class="mt-0.5 w-5 h-5 rounded-full shrink-0 {c}" aria-hidden="true"></span><span class="flex-1"><span class="block text-sm {w}">{t}</span><span class="block text-xs text-muted">{d}</span></span>{badge(s,tn,False)}</li>'
                    for t, d, c, w, s, tn in [('Request received','12 Oct 2026','bg-accent','text-ink','Done','ok'),('Initial review complete','26 Nov 2026','bg-accent','text-ink','Done','ok'),
                                              ('Preparing for hearing','Now · waiting for your document','border-2 border-accent bg-canvas','font-bold text-ink','In progress','info'),('Hearing','8 Dec 2026, High Court Division','border-2 border-line-strong','text-muted','Upcoming','neutral'),('Outcome and closure','We will update you here','border-2 border-line-strong','text-muted','Upcoming','neutral')])
    head = (f'<div class="flex flex-col gap-1"><a href="#portal-matters" class="inline-flex items-center gap-1 min-h-[44px] text-sm font-bold text-accent-text hover:underline">{ic("chev-l","w-4 h-4")}My matters</a>'
            f'<div class="flex flex-wrap gap-2">{badge("In preparation","info")}{badge("Next date 8 Dec 2026","accent",False)}</div>'
            '<h1 class="mt-2 font-display text-[26px] leading-8 md:text-[32px] md:leading-10 font-semibold text-ink">Shareholder dispute: share transfer validity</h1>'
            f'<p class="text-xs text-muted">Matter MTR-2026-0142 · progress 72%</p><div class="mt-2 max-w-xl">{bar(72,"bg-accent")}</div></div>')
    action = (f'<a href="#portal-actions" class="flex items-start gap-3 p-4 md:p-5 rounded-lg bg-warn-bg border border-warn"><span class="text-warn">{ic("alert")}</span><span class="flex-1"><span class="block text-sm md:text-base font-bold text-ink">4 actions for this matter · next: upload signed board resolution</span>'
              f'<span class="block text-xs text-muted">Before 3 Dec so we can prepare for the hearing</span></span><span class="text-ink">{ic("chev-r","w-4 h-4")}</span></a>')
    prog = pcard(f'<ol class="flex flex-col gap-3">{steps}</ol>', title='Progress')
    upd = pcard('<p class="text-sm text-ink leading-6">The hearing is fixed for 8 December at 10:30. Please upload the signed board resolution by 3 December.</p><p class="mt-1 text-xs text-muted">Nusrat Jahan · yesterday</p>', title='Latest update from your lawyer', action='All updates', href='#portal-updates')
    docs = pcard(''.join(f'<a href="#portal-docs" class="flex items-center gap-3 min-h-[44px] text-sm text-ink hover:underline">{ic("file","w-4 h-4")}<span class="flex-1">{n}</span>{badge(s,tn)}</a>' for n, s, tn in [('Memorandum & Articles.pdf','Verified','ok'),('Hearing notice.pdf','New','info')]),
                 title='Shared documents', action='All', href='#portal-docs')
    body = head + f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-5 md:gap-6">{action}{prog}{upd}</div><div class="flex flex-col gap-5 md:gap-6">{lawyer_card()}{docs}{pbtn("Ask a question about this matter","#portal-messages","secondary","message")}</div></div>'
    return pscreen('portal-matter', body, 'Matters')

def portal_action():
    chk = ''.join(f'<li class="flex gap-3 items-start"><span class="{c}">{ic(i,"w-5 h-5")}</span><span class="flex-1"><span class="block text-sm text-ink">{t}</span><span class="block text-xs text-muted">{d}</span></span>{badge(s,tn,False)}</li>' for t, d, i, c, s, tn in [
        ('Review draft agreement','12 Nov','check','text-ok','Done','ok'),('Share comments with your lawyer','20 Nov','check','text-ok','Done','ok'),('Upload signed board resolution','Before 3 Dec','clock','text-warn','To do','warn'),('Confirm hearing attendance','Before 6 Dec','clock','text-muted','Upcoming','neutral')])
    req = ('<section class="p-4 md:p-5 rounded-lg bg-warn-bg border border-warn"><p class="text-xs font-bold uppercase tracking-wider text-warn">Action required</p><p class="mt-1 text-base md:text-lg font-bold text-ink">Upload the signed board resolution before 3 Dec 2026</p>'
           '<p class="mt-1 text-sm text-muted">We need it to prepare for the hearing on 8 December.</p></section>')
    side = (pcard('<p class="text-sm text-muted">After you upload, your lawyer checks the document. It shows as “Received” until it is verified.</p>', title='What happens next?') +
            '<div class="flex flex-col gap-2">' + pbtn('Upload document', '#portal-upload', icon='upload') + pbtn('Message my lawyer', '#portal-messages', 'secondary', 'message') + '</div>')
    body = ptop('Next action', 'portal-matter', 'Shareholder dispute') + f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-5 md:gap-6">{req}{pcard(f"<ul class=\"flex flex-col gap-3\">{chk}</ul>", title="Your checklist")}</div><div class="flex flex-col gap-5 md:gap-6">{side}</div></div>'
    return pscreen('portal-action', body, 'Matters')

def portal_upload():
    drop = (f'<label for="p-file" class="flex flex-col items-center justify-center gap-2 h-40 md:h-56 rounded-lg border-2 border-dashed border-line-strong bg-surface text-center cursor-pointer hover:border-accent px-4"><span class="text-accent">{ic("upload","w-7 h-7")}</span>'
            '<span class="text-[15px] font-bold text-ink"><span class="md:hidden">Choose a file or take a photo</span><span class="hidden md:inline">Drag a file here, or choose one</span></span><span class="text-xs text-muted">PDF, JPG or PNG · up to 20 MB</span>'
            '<input type="file" accept=".pdf,image/*" capture="environment" class="sr-only" id="p-file"></label>')
    form = (drop + f'<div class="flex items-center gap-3 p-3 rounded-md bg-surface border border-line">{ic("file","w-5 h-5")}<span class="flex-1"><span class="block text-sm font-bold text-ink">Board_resolution_signed.pdf</span><span class="block text-xs text-muted">2.1 MB · ready to send</span></span>'
            f'<button type="button" aria-label="Remove file" data-toast="File removed" class="w-11 h-11 inline-flex items-center justify-center text-muted rounded-md hover:bg-raised">{ic("x","w-4 h-4")}</button></div>' +
            ''.join(f'<div class="p-3 rounded-md bg-bad-bg border border-bad" role="group" aria-describedby="{eid}"><div class="flex items-center gap-3"><span class="text-bad">{ic("alert","w-5 h-5")}</span>'
                    f'<span class="flex-1"><span class="block text-sm font-bold text-ink">{n}</span><span id="{eid}" class="block text-xs text-ink">{msg}</span></span>'
                    f'<button type="button" aria-label="Remove {n}" data-toast="File removed" class="w-11 h-11 inline-flex items-center justify-center text-muted rounded-md hover:bg-raised">{ic("x","w-4 h-4")}</button></div>'
                    f'<label for="p-file" class="mt-2 ml-8 inline-flex items-center min-h-[44px] text-sm font-bold text-accent-text cursor-pointer hover:underline">{fix}</label></div>' for n, eid, msg, fix in [
                ('Board_minutes_scan.pdf','pu-e1','This file is 24 MB. The limit is 20 MB. Scan at a lower resolution or split it into two files.','Choose a smaller file'),
                ('Resolution.docx','pu-e2','Word files can’t be uploaded here. Save it as a PDF, or take a photo of the signed pages.','Choose a PDF or photo')]) +
            field('Note for your lawyer (optional)','All four directors have signed. The original is with our company secretary.',kind='textarea',id_='p-note') +
            '<div class="flex flex-col md:flex-row-reverse md:items-center gap-2">' +
            f'<a href="#portal-sent" class="h-12 px-6 rounded-md bg-accent text-accent-on font-bold text-[15px] inline-flex items-center justify-center gap-2 hover:bg-accent-hover">{ic("upload","w-4 h-4")}Send to&nbsp;<span data-firm-name>Your Firm</span></a>' +
            btn('Cancel','ghost','md',None,'#portal-action',extra='h-12') + '<p class="md:mr-auto text-xs text-muted text-center md:text-left">Files are scanned for viruses before anyone opens them.</p></div>')
    req = pcard(dl([('Matter','Shareholder dispute'),('Requested by','Nusrat Jahan'),('Due', badge('3 Dec 2026','warn')),('Visible to','You and your legal team')], '100px'), title='Request')
    body = ptop('Upload signed board resolution', 'portal-action', 'Back', 'Please upload a clear scan of all signed pages.') + \
           f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-4">{form}</div>{req}</div>'
    return pscreen('portal-upload', body, 'Matters')

def portal_sent():
    body = ('<div class="w-full max-w-lg mx-auto flex flex-col items-center text-center gap-4 pt-4 md:pt-10">' +
            f'<span class="w-16 h-16 rounded-full bg-ok-bg text-ok inline-flex items-center justify-center" role="img" aria-label="Sent">{ic("check","w-8 h-8")}</span>'
            '<h1 class="font-display text-[28px] leading-9 font-semibold text-ink">Document sent</h1><p class="text-sm text-muted">Board_resolution_signed.pdf was sent to Nusrat Jahan. It shows as <strong class="text-ink">Received</strong> until your lawyer verifies it. We will notify you.</p>' +
            pcard(dl([('Matter','Shareholder dispute'),('Status', badge('Received')),('Sent','Today, 14:05'),('Reference','DOC-88412')], '90px'), 'w-full text-left') +
            '<div class="w-full grid gap-2 sm:grid-cols-2">' + pbtn('Back to matter', '#portal-matter') + pbtn('Go to home', '#portal-home', 'secondary') + '</div></div>')
    return pscreen('portal-sent', body, 'Matters')

def portal_docs():
    rows = ''.join(f'<li><a href="{h}" class="flex flex-wrap md:flex-nowrap items-center gap-x-3 gap-y-1 p-3 md:px-4 rounded-lg bg-surface border border-line min-h-[44px] hover:border-line-strong"><span class="text-muted">{ic("file","w-5 h-5")}</span>'
                   f'<span class="flex-1 min-w-[160px]"><span class="block text-sm font-bold text-ink">{n}</span><span class="block text-xs text-muted md:hidden">{m} · {by} · {d}</span></span>'
                   f'<span class="hidden md:block w-48 text-sm text-muted">{m}</span><span class="hidden md:block w-36 text-sm text-muted">{by}</span><span class="hidden md:block w-20 text-sm text-muted">{d}</span>{badge(s,tn)}</a></li>'
                   for n, m, by, d, s, tn, h in [('Board_resolution_signed.pdf','Shareholder dispute','You','Today','Received','neutral','#portal-docs'),('Hearing notice.pdf','Shareholder dispute','Shared by firm','Today','New','info','#portal-docs'),
                                                 ('Memorandum & Articles.pdf','Shareholder dispute','You','24 Nov','Verified','ok','#portal-docs'),('Rental_agreement.pdf','Trade licence renewal','You','28 Nov','Please re-upload','warn','#portal-upload'),('Invoice_bundle.zip','Distribution dispute','You','28 Nov','Not accepted · send a clean copy','bad','#portal-upload')])
    head = ('<div class="hidden md:flex items-center gap-3 px-4 text-xs font-bold uppercase tracking-wide text-muted"><span class="w-5"></span><span class="flex-1">Document</span><span class="w-48">Matter</span><span class="w-36">From</span><span class="w-20">Date</span><span class="w-28">Status</span></div>')
    reqs = pcard(''.join(f'<a href="{h}" class="flex items-start gap-3 p-3 rounded-md bg-accent-subtle mb-2 last:mb-0 hover:brightness-110"><span class="text-accent">{ic("upload")}</span><span class="flex-1"><span class="block text-xs font-bold text-accent-text">{d}</span><span class="block text-sm font-bold text-ink">{t}</span></span></a>'
                         for t, d, h in [('Signed board resolution','Shareholder dispute · due 3 Dec','#portal-upload'),('Rental agreement (new version)','Trade licence · overdue','#portal-upload')]), title='Requested from you')
    body = (ptop('Documents', sub='Files shared by the firm and files you uploaded.') + pills(['All · 6','Shared with me · 2','Requested · 2','Uploaded · 4'], touch=True) +
            f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-2">{head}<ul class="flex flex-col gap-2">{rows}</ul>'
            '<p class="text-xs text-muted">Downloads are recorded. Only documents your lawyer approved for you appear here. “Not accepted” means our security check blocked the file; nobody opened it. Please send a clean copy.</p></div>' + reqs + '</div>')
    return pscreen('portal-docs', body, 'Documents')

def portal_messages():
    msgs = [('them','Nusrat Jahan','10:12','We have shared the hearing notice in your Documents. Please read it before our call.'),
            ('me','You','11:08','Thank you. Our company secretary has the original resolution; we will scan the signed copy today.'),
            ('them','Nusrat Jahan','13:24','Thank you. Please upload it from the request so it is linked to the matter.')]
    bub = ''.join(f'<li class="flex {"justify-end" if w=="me" else ""}"><div class="max-w-[85%] md:max-w-[70%] rounded-lg px-3 py-2 {"bg-accent-subtle" if w=="me" else "bg-raised"}"><p class="text-xs text-muted">{n} · {t}</p><p class="text-sm text-ink leading-6">{m}</p></div></li>' for w, n, t, m in msgs)
    threads = ''.join(f'<li><a href="#portal-messages" class="flex items-start gap-3 p-3 rounded-md min-h-[44px] {"bg-accent-subtle" if a else "hover:bg-raised"}" {"aria-current=true" if a else ""}>{avatar(i)}<span class="flex-1 min-w-0"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted truncate">{p}</span></span>{badge("1 new","info") if nw else ""}</a></li>'
                      for i, t, p, a, nw in [('NJ','Shareholder dispute','Nusrat Jahan: Thank you. Please upload it…',True,False),('FA','Trade licence renewal','Farhana Akter: We still need the rental agreement',False,True)])
    convo = (f'<section class="bg-surface border border-line rounded-lg flex flex-col min-h-[60vh]"><div class="flex items-center gap-3 p-4 border-b border-line">{avatar("NJ","w-10 h-10 text-sm")}<span class="flex-1"><span class="block text-[15px] font-bold text-ink">Nusrat Jahan</span><span class="block text-xs text-muted">Shareholder dispute · usually replies within 1 business day</span></span></div>'
             f'<ol class="flex-1 flex flex-col gap-3 p-4" aria-label="Conversation">{bub}</ol>'
             '<form class="flex items-end gap-2 p-3 border-t border-line" onsubmit="return false"><label class="flex-1"><span class="sr-only">Message</span><textarea rows="2" placeholder="Write a message" class="w-full rounded-md bg-raised border border-line px-3 py-2 text-[15px] text-ink placeholder:text-muted"></textarea></label>'
             f'<button type="button" aria-label="Attach a file" data-toast="Choose a file to attach" class="w-12 h-12 rounded-md bg-raised border border-line inline-flex items-center justify-center text-ink">{ic("upload","w-5 h-5")}</button>'
             f'<button type="button" aria-label="Send message" data-toast="Message sent to Nusrat Jahan" class="w-12 h-12 rounded-md bg-accent text-accent-on inline-flex items-center justify-center">{ic("arrow-r","w-5 h-5")}</button></form></section>')
    body = (ptop('Messages', sub='Secure messages with your legal team, kept with each matter.') +
            f'<div class="grid gap-5 md:gap-6 md:grid-cols-[280px_1fr] items-start"><nav aria-label="Conversations" class="bg-surface border border-line rounded-lg p-2"><ul class="flex md:flex-col gap-1 scroll">{threads}</ul></nav><div class="flex flex-col gap-2">{convo}'
            '<p class="text-xs text-muted">For urgent court matters, call your lawyer’s number in Profile and support.</p></div></div>')
    return pscreen('portal-messages', body, 'Messages')

def portal_updates():
    items = [('Today',[('file','New document shared','Hearing notice.pdf · Shareholder dispute','2 h ago',True,'#portal-docs'),('calendar','Hearing date confirmed','8 Dec 2026, 10:30','4 h ago',True,'#portal-matter')]),
             ('Earlier',[('shield','Compliance reminder','Trade licence renewal is overdue — please upload your rental agreement','1 day ago',False,'#portal-action'),('check','Document verified','Memorandum & Articles.pdf','24 Nov',False,'#portal-docs'),('refresh','Matter update','Initial review complete','26 Nov',False,'#portal-matter')])]
    html = ''.join(f'<h2 class="mt-2 text-sm font-bold text-muted">{g}</h2><ul class="flex flex-col gap-2">' + ''.join(
        f'<li><a href="{h}" class="flex items-start gap-3 p-3 md:p-4 rounded-lg bg-surface border border-line min-h-[44px] hover:border-line-strong"><span class="w-9 h-9 rounded-md bg-raised inline-flex items-center justify-center text-accent shrink-0">{ic(i,"w-4 h-4")}</span><span class="flex-1"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{d}</span></span><span class="flex flex-col items-end gap-1"><span class="text-xs text-muted whitespace-nowrap">{w}</span>{badge("New","info") if new else ""}</span></a></li>'
        for i, t, d, w, new, h in its) + '</ul>' for g, its in items)
    body = (ptop('Updates', 'portal-home', 'Home', 'Everything your lawyers shared with you.', btn('Mark all as read','secondary','md','check',toast='All updates marked as read',extra='h-11')) +
            f'<div class="w-full max-w-3xl flex flex-col gap-2">{html}<a href="#portal-profile" class="mt-2 text-sm font-bold text-accent-text min-h-[44px] inline-flex items-center hover:underline">Notification preferences</a></div>')
    return pscreen('portal-updates', body, None)

def portal_profile():
    sw = lambda label, on: (f'<li class="flex items-center gap-3 min-h-[48px]"><span class="flex-1 text-sm text-ink" id="ps-{label[:6].replace(" ","")}">{label}</span>'
                            f'<button type="button" role="switch" aria-checked="{"true" if on else "false"}" aria-labelledby="ps-{label[:6].replace(" ","")}" class="w-14 h-11 -mr-1.5 inline-flex items-center justify-center rounded-md">'
                            f'<span data-track class="w-11 h-6 rounded-full p-0.5 {"bg-accent" if on else "bg-line-strong"}"><span class="block w-5 h-5 rounded-full bg-white {"translate-x-5" if on else ""}"></span></span></button></li>')
    me = pcard(f'<div class="flex items-center gap-3">{avatar("MK","w-12 h-12 text-sm")}<span class="flex-1"><span class="block text-[15px] font-bold text-ink">Mahbub Kabir</span><span class="block text-xs text-muted">Managing Director · Meghna Agro Industries Ltd.</span></span>{badge("Client admin","accent",False)}</div>')
    partner = pcard(f'{person("SR","Sadia Rahman","Partner · Corporate")}<div class="mt-3 grid grid-cols-2 gap-2">{btn("Message","secondary","md","message","#portal-messages",extra="h-12")}{btn("Book a call","secondary","md","phone",dialog="dlg-p-call",extra="h-12")}</div>', title='Your relationship partner')
    notif = pcard('<ul class="flex flex-col">' + sw('Matter updates', True) + sw('Hearing reminders', True) + sw('Document requests', True) + '</ul><p class="text-xs text-muted mt-1">Some legal notices are always sent by email, as your firm requires.</p>', title='Notifications')
    links = pcard('<ul class="flex flex-col">' + ''.join(f'<li><a href="{h}" class="flex items-center gap-3 min-h-[48px] text-sm text-ink hover:underline">{ic(i,"w-4 h-4")}<span class="flex-1">{t}</span>{ic("chev-r","w-4 h-4")}</a></li>' for i, t, h in [
        ('users','Manage colleagues’ access','#portal-users'),('key','Password and sign-in','#portal-forgot'),('help','Help and FAQs','#portal-help'),('lock','Sign out','#portal-signin')]) + '</ul>', title='Account and support')
    body = ptop('Profile and support') + f'<div class="grid gap-5 md:gap-6 lg:grid-cols-2 items-start"><div class="flex flex-col gap-5 md:gap-6">{me}{partner}</div><div class="flex flex-col gap-5 md:gap-6">{notif}{links}</div></div>'
    return pscreen('portal-profile', body, 'Profile')

def portal_users():
    rows = ''.join(f'<li class="flex flex-wrap items-center gap-3 p-3 md:p-4 rounded-lg bg-surface border border-line">{person(a,n,r)}<span class="ml-auto">{badge(s,tn,False)}</span></li>' for a, n, r, s, tn in [
        ('MK','Mahbub Kabir','All matters','Client admin','accent'),('NR','Nusrat Rahman','Shareholder dispute, Trade licence','Active','ok'),('SH','Shafiq Hossain','Invited 28 Nov','Invite pending','warn')])
    body = (ptop('Colleagues', 'portal-profile', 'Profile', 'People at Meghna Agro who can use this portal.', '<div class="hidden md:block">' + btn('Invite a colleague','primary','md','plus',dialog='dlg-p-invite',extra='h-11') + '</div>') +
            f'<div class="w-full max-w-3xl flex flex-col gap-3"><ul class="flex flex-col gap-3">{rows}</ul><div class="md:hidden">' + pbtn('Invite a colleague', icon='plus', dialog='dlg-p-invite') + '</div>'
            '<p class="text-xs text-muted">You can give colleagues access to your organisation’s matters only. The firm may need to approve new users.</p></div>')
    return pscreen('portal-users', body, 'Profile')

def portal_help():
    faq = ''.join(f'<details class="p-3 md:p-4 rounded-lg bg-surface border border-line"><summary class="text-sm font-bold text-ink cursor-pointer min-h-[44px] flex items-center">{q}</summary><p class="mt-1 text-sm text-muted">{a}</p></details>' for q, a in [
        ('Why does my upload say “Received”?','Your lawyer checks every document. It changes to Verified, or we ask for a new version.'),('Who can see my messages?','Your legal team on this matter. Messages are kept with the matter record.'),
        ('How do I add a colleague?','Client admins can invite colleagues from Profile → Manage colleagues’ access.'),('Can I use the portal on my phone?','Yes. The portal works in any modern browser on phones, tablets and computers.')])
    contact = pcard('<p class="text-sm text-muted">Business hours, Sunday–Thursday. Messages are answered within 1 business day.</p><div class="mt-3">' + pbtn('Message the firm', '#portal-messages', icon='message') + '</div>', title='Still need help?')
    body = ptop('Help and support', 'portal-profile', 'Profile') + f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-3">{faq}</div>{contact}</div>'
    return pscreen('portal-help', body, 'Profile')


# ---------------- Client actions (SRS FR-066, §6.2 client action states) ----------------
# kind: upload | acknowledge | approve | answer. state tone follows DESIGN_GUIDE §5.1 (Overdue = bad, Under review = ai, Completed = ok).
PACTIONS = [
    dict(t='Upload the new rental agreement', m='Trade licence renewal', kind='upload', due='Due 27 Nov · 4 days overdue', st=('Overdue','bad'), href='#portal-upload'),
    dict(t='Upload signed board resolution', m='Shareholder dispute', kind='upload', due='Due 3 Dec', st=('To do','warn'), href='#portal-upload'),
    dict(t='Confirm you have read the hearing notice', m='Shareholder dispute', kind='acknowledge', due='Due 6 Dec', st=('To do','warn'), href='#portal-ack'),
    dict(t='Approve the reply to the company, or ask for changes', m='Shareholder dispute', kind='approve', due='Due 5 Dec', st=('To do','warn'), href='#portal-approve'),
    dict(t='Answer 2 questions about loan payments', m='Shareholder dispute', kind='answer', due='Due 7 Dec', st=('To do','warn'), href='#portal-answer'),
    dict(t='Memorandum & Articles', m='Shareholder dispute', kind='upload', due='Sent 24 Nov · your lawyer is checking it', st=('Under review','ai'), href='#portal-docs'),
    dict(t='Review draft agreement', m='Supply agreement', kind='approve', due='Approved 12 Nov', st=('Completed','ok'), href='#portal-matter'),
    dict(t='Upload 2024 bank statements', m='Shareholder dispute', kind='upload', due='Cancelled 20 Nov · no longer needed', st=('Cancelled','neutral'), href='#portal-matter'),
]
KIND = {'upload':('upload','Upload'),'acknowledge':('check','Confirm you have read'),'approve':('edit','Approve or ask for changes'),'answer':('message','Answer questions')}

def paction(a, compact=False):
    i, k = KIND[a['kind']]
    tone = {'Overdue':'border-bad','To do':'border-line'}.get(a['st'][0], 'border-line')
    return (f'<a href="{a["href"]}" class="flex items-start gap-3 p-4 rounded-lg bg-surface border {tone} min-h-[44px] hover:border-line-strong">'
            f'<span class="w-10 h-10 rounded-md bg-raised text-muted inline-flex items-center justify-center shrink-0">{ic(i,"w-5 h-5")}</span>'
            f'<span class="flex-1 min-w-0"><span class="block text-xs text-muted">{E(k)} · {E(a["m"])}</span><span class="block text-[15px] font-bold text-ink">{E(a["t"])}</span>'
            f'<span class="block text-xs {"text-bad font-bold" if a["st"][0] == "Overdue" else "text-muted"}">{E(a["due"])}</span></span>{badge(*a["st"])}</a>')

def portal_actions():
    todo = [a for a in PACTIONS if a['st'][0] in ('Overdue','To do')]
    wait = [a for a in PACTIONS if a['st'][0] == 'Under review']
    done = [a for a in PACTIONS if a['st'][0] in ('Completed','Cancelled')]
    sec = lambda t, items, note_='': (f'<section class="flex flex-col gap-2"><h2 class="font-display text-xl font-semibold text-ink">{t} <span class="text-muted text-base font-sans tnum">· {len(items)}</span></h2>{note_}'
                                     + ''.join(paction(a) for a in items) + '</section>')
    body = (ptop('Your actions', sub='Everything your lawyer has asked you to do, most urgent first.') +
            f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-6">'
            + sec('To do', todo) + sec('With your lawyer', wait, '<p class="text-xs text-muted">You have done your part. We will tell you when it is checked.</p>') + sec('Done', done) +
            '</div>' + pcard('<ul class="flex flex-col gap-2 text-sm">' + ''.join(f'<li class="flex items-center gap-2">{badge(s, t)}<span class="text-muted">{d}</span></li>' for s, t, d in [
                ('To do','warn','Waiting for you'),('Overdue','bad','Past the due date; your lawyer is notified'),('Under review','ai','Your lawyer is checking it'),('Completed','ok','Accepted'),('Cancelled','neutral','No longer needed')]) + '</ul>', title='What the labels mean') + '</div>')
    return pscreen('portal-actions', body, 'Home')

def portal_ack():
    doc = pcard('<p class="text-sm text-ink leading-6"><strong>Hearing notice · High Court Division, Company Bench.</strong> The hearing on the interim relief application is fixed for <strong>8 December 2026 at 10:30</strong>, Court 12. A company representative should attend; bring photo ID.</p>'
                f'<div class="mt-3">{btn("Open Hearing notice.pdf","secondary","md","file","#portal-docs",extra="h-12")}</div>', title='What we are asking you to read')
    form = ('<form class="flex flex-col gap-4" onsubmit="return false"><label class="flex items-start gap-3 p-4 rounded-lg bg-surface border border-line cursor-pointer min-h-[44px]">'
            '<input type="checkbox" class="mt-1 w-5 h-5 accent-[var(--accent)]"><span class="text-[15px] text-ink">I have read the hearing notice and understand the date, time and place.</span></label>' +
            field('Anything you want your lawyer to know? (optional)','',ph='e.g. Our director will attend',kind='textarea',id_='pa-note') +
            pbtn('Confirm', '#portal-actions', icon='check', toast='Thank you · your lawyer can see you have read it') + '</form>')
    side = pcard('<p class="text-sm text-muted">Confirming tells your lawyer you have seen it. It does not change anything in your matter. The date and your confirmation are recorded.</p>', title='Why we ask')
    body = ptop('Confirm you have read the hearing notice', 'portal-actions', 'Your actions', 'Shareholder dispute · due 6 Dec 2026') + \
           f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-5">{doc}{form}</div>{side}</div>'
    return pscreen('portal-ack', body, 'Home')

def portal_approve():
    draft = pcard('<div class="text-sm text-ink leading-6 flex flex-col gap-3 max-h-72 overflow-y-auto pr-2"><p>To the Board of Directors, Meghna Agro Industries Ltd.</p>'
                  '<p>We act for Mr. Mahbub Kabir. The transfer of 12,000 shares recorded after the March 2026 board meeting was made without a valid board resolution, as the Articles require. We ask the company to correct the register of members within 14 days.</p>'
                  '<p>Yours faithfully,<br>Nusrat Jahan</p></div>'
                  f'<div class="mt-3 flex flex-wrap items-center gap-2">{badge("Prepared by your lawyer","info",False)}<span class="text-xs text-muted">Version 2 · 30 Nov</span></div>', title='Draft reply to the company')
    choose = ('<fieldset class="flex flex-col gap-2"><legend class="mb-2 text-sm font-bold text-ink">Your decision</legend>' + ''.join(
        f'<label class="flex items-start gap-3 p-4 rounded-lg bg-surface border border-line cursor-pointer min-h-[44px] has-[:checked]:border-accent has-[:checked]:bg-accent-subtle has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-accent">'
        f'<input type="radio" name="pap" value="{v}" data-panel class="mt-1 w-5 h-5 accent-[var(--accent)]" {"checked" if v == "ok" else ""}><span><span class="block text-[15px] font-bold text-ink">{t}</span><span class="block text-xs text-muted">{d}</span></span></label>'
        for v, t, d in [('ok','Approve','Your lawyer can send it as it is.'),('change','Ask for changes','Tell your lawyer what to change. Nothing is sent until you approve a new version.')]) + '</fieldset>'
        '<div data-panel-of="pap" data-panel-key="change" hidden>' + field('What should change? *','',ph='e.g. Please mention the second transfer in April',kind='textarea',id_='pap-c',hint='Required when you ask for changes.') + '</div>')
    form = (f'<form class="flex flex-col gap-4" onsubmit="return false">{choose}{pbtn("Send my decision", "#portal-actions", icon="arrow-r", toast="Decision sent to Nusrat Jahan")}</form>')
    side = pcard('<p class="text-sm text-muted">Approving lets your lawyer send this letter for you. Your decision, the version you saw and the time are recorded.</p>', title='What happens next?')
    body = ptop('Approve the reply, or ask for changes', 'portal-actions', 'Your actions', 'Shareholder dispute · due 5 Dec 2026') + \
           f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-5">{draft}{form}</div>{side}</div>'
    return pscreen('portal-approve', body, 'Home')

def portal_answer():
    qs = ''.join(f'<div class="flex flex-col gap-2"><p class="text-[15px] font-bold text-ink">{n}. {E(q)}</p>' +
                 field(f'Your answer to question {n} *','',ph=ph,kind='textarea',id_=f'pq-{n}') + '</div>' for n, q, ph in [
        (1,'Has the company made any payment to you since January 2026?','e.g. No payments since 15 January'),
        (2,'Which document shows the agreed amount of the loan?','e.g. The sanction letter of 2 March 2024')])
    form = (f'<form class="flex flex-col gap-5" onsubmit="return false">{qs}'
            f'<div class="flex flex-col gap-2">{btn("Attach a file (optional)","secondary","md","upload","#portal-upload",extra="h-12 w-full md:w-auto")}</div>'
            f'{pbtn("Send answers", "#portal-actions", icon="arrow-r", toast="Answers sent to Nusrat Jahan")}</form>')
    side = pcard('<p class="text-sm text-muted">Short answers are fine. Your lawyer may follow up. Answers are saved in your matter and only your legal team sees them.</p>', title='Tips')
    body = ptop('Answer 2 questions', 'portal-actions', 'Your actions', 'Shareholder dispute · from Nusrat Jahan · due 7 Dec 2026') + \
           f'<div class="grid gap-5 md:gap-6 lg:grid-cols-3 items-start"><div class="lg:col-span-2 flex flex-col gap-5">{pcard(form)}</div>{side}</div>'
    return pscreen('portal-answer', body, 'Home')

# ---------------- Sign-in extras: MFA and accept invite ----------------
def portal_mfa():
    form = ('<form class="flex flex-col gap-4" onsubmit="return false">' +
            '<div class="flex flex-col gap-1.5"><label for="pm-code" class="text-xs font-bold text-muted">6-digit code from your authenticator app</label>'
            '<input id="pm-code" inputmode="numeric" autocomplete="one-time-code" maxlength="6" placeholder="123456" class="h-12 w-full rounded-md bg-raised border border-line-strong px-3 text-xl tracking-[0.4em] text-ink tnum">'
            '<span class="text-xs text-muted">You can paste the code. It changes every 30 seconds.</span></div>' +
            '<label class="inline-flex items-center gap-2 text-sm text-ink min-h-[44px]"><input type="checkbox" class="w-5 h-5 accent-[var(--accent)]">Trust this device for 30 days</label>' +
            pbtn('Verify and continue', '#portal-home', icon='check') +
            f'<div class="flex flex-wrap justify-between gap-2">{btn("Use a backup code","ghost","sm",toast="Enter one of your backup codes in the box above")}{btn("Back to sign in","ghost","sm",None,"#portal-signin")}</div>'
            '<p class="text-xs text-muted">Client administrators confirm a code at each sign-in, as your firm requires. Lost your phone? Ask your firm to reset it.</p></form>')
    return pscreen('portal-mfa', auth('Check it’s you', 'Mahbub, enter the code from your authenticator app.', form), chrome=False)

def portal_invite():
    num = lambda n, t: f'<h2 class="flex items-center gap-2 text-base font-bold text-ink"><span class="w-7 h-7 rounded-full bg-accent-subtle text-accent-text text-sm inline-flex items-center justify-center tnum">{n}</span>{t}</h2>'
    pw = lambda f: f.replace('<input ', '<input type="password" autocomplete="new-password" ').replace('h-10','h-12')
    s1 = pcard(num(1,'Create your password') + '<div class="mt-3 flex flex-col gap-4">' + field('Email','shafiq@meghnaagro.example',id_='pi2-e').replace('h-10','h-12') +
               pw(field('New password *','',ph='At least 12 characters',id_='pi2-p')) + pw(field('Repeat password *','',id_='pi2-p2')) + '</div>')
    s2 = pcard(num(2,'Two-step sign-in (recommended)') + '<p class="mt-2 text-sm text-muted">Adds a code from your phone when you sign in. Required if you become a client administrator.</p>'
               f'<ul class="mt-2 flex flex-col divide-y divide-line">{switch_row("Turn on two-step sign-in", "You will scan a QR code with an authenticator app next.", True)}</ul>')
    s3 = pcard(num(3,'How should we tell you about updates?') + '<fieldset class="mt-3 flex flex-col gap-2"><legend class="sr-only">Notification channel</legend>' + ''.join(
        f'<label class="flex items-start gap-3 p-3 rounded-lg border border-line cursor-pointer min-h-[44px] has-[:checked]:border-accent has-[:checked]:bg-accent-subtle"><input type="radio" name="pi2-n" class="mt-1 w-5 h-5 accent-[var(--accent)]" {"checked" if i == 0 else ""}>'
        f'<span><span class="block text-[15px] font-bold text-ink">{t}</span><span class="block text-xs text-muted">{d}</span></span></label>' for i, (t, d) in enumerate([
        ('Portal and email','Recommended. You get an email for each update and request.'),('Portal only','Check the portal yourself. Legal notices and hearing dates still come by email.')])) + '</fieldset>')
    body = (f'<div class="w-full max-w-xl mx-auto px-4 py-8 md:py-12 flex flex-col gap-5"><div class="bg-side rounded-lg p-4">{portal_brand("Client portal · invitation")}</div>' +
            '<div><h1 class="font-display text-[28px] leading-9 font-semibold text-ink">Welcome, Shafiq</h1><p class="mt-1 text-sm text-muted">Mahbub Kabir invited you to see Meghna Agro Industries’ matters. Your firm approved your access. It takes about two minutes.</p></div>'
            + s1 + s2 + s3 + pbtn('Open my portal', '#portal-home', icon='arrow-r', toast='Welcome · your portal is ready') +
            '<p class="text-xs text-muted text-center">This invitation works once and expires on 6 Dec 2026.</p></div>')
    return pscreen('portal-invite', body, chrome=False)

def portal():
    steps = [('portal-invite','Accept invite','Password, two-step sign-in, notifications'),('portal-signin','Sign in','Secure sign-in and password reset'),('portal-mfa','Two-step check','Code for client admins'),('portal-home','Home','Matters, actions, updates'),('portal-matters','My matters','Active and completed'),
             ('portal-matter','Matter view','Status, milestones, lawyer, documents'),('portal-actions','Your actions','To do, with your lawyer, done'),('portal-action','Next action','What the firm needs and by when'),('portal-ack','Confirm you have read','Acknowledge a notice'),('portal-approve','Approve or ask for changes','Decide on a draft'),('portal-answer','Answer questions','Short written answers'),('portal-upload','Upload','Camera or file'),
             ('portal-sent','Sent','Received until verified'),('portal-docs','Documents','Requested, shared, uploaded'),('portal-messages','Messages','Secure chat with the legal team'),
             ('portal-updates','Updates','Approved notifications'),('portal-profile','Profile and support','Preferences, contact, sign out'),('portal-users','Colleagues','Client admin access'),('portal-help','Help','FAQs and support')]
    cards = ''.join(f'<a href="#{i}" class="flex items-start gap-3 p-4 rounded-lg bg-surface border border-line hover:border-line-strong"><span class="w-8 h-8 rounded-full bg-accent-subtle text-accent-text text-xs font-bold inline-flex items-center justify-center shrink-0">{n+1}</span><span><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{d}</span></span></a>' for n, (i, t, d) in enumerate(steps))
    body = (page_head('Client portal', 'Responsive web portal for client users on phones, tablets and computers. Clients only see what the firm has approved for them. Resize the window to see the phone layout (bottom tabs) and the desktop layout (top navigation).', btn('Start the journey','primary','md','arrow-r','#portal-signin')) +
            f'<div class="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">{cards}</div><p class="text-xs text-muted">This overview is a prototype index, not product UI.</p>')
    return (f'<section class="screen" id="screen-portal" data-screen="portal" hidden><div class="min-h-screen px-4 md:px-8 pt-6 pb-24 flex flex-col gap-6 max-w-[1320px]">{proto_bar()}{body}</div></section>')
