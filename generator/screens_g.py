"""Flow completion: sign-in, clients, notifications, search, help, team allocation, settings, screen states."""
from kit import *

# ---------------- Sign-in (firm workspace) ----------------
def auth_shell(sid, title, sub, inner, width='max-w-sm'):
    return (f'<section class="screen" id="screen-{sid}" data-screen="{sid}" hidden><div class="min-h-screen grid lg:grid-cols-2">'
            f'<div class="hidden lg:flex flex-col justify-between bg-side p-10">{brand_block()}<div><p class="font-display text-[34px] leading-10 font-semibold text-white max-w-md">Every request, matter, deadline and client update in one place.</p>'
            '<p class="mt-3 text-sm text-side-ink max-w-md">Sign-in is protected with multi-factor authentication. Activity is recorded in the audit log.</p></div><p class="text-xs text-side-muted">Sample data · prototype</p></div>'
            f'<main class="flex items-center justify-center px-4 py-10"><div class="w-full {width} flex flex-col gap-6"><div class="lg:hidden bg-side rounded-lg p-4">{brand_block()}</div>'
            f'<div><h1 class="font-display text-[30px] leading-9 font-semibold text-ink">{E(title)}</h1><p class="mt-1 text-sm text-muted">{E(sub)}</p></div>{inner}</div></main></div></section>')

def pw(f):
    return f.replace('<input ', '<input type="password" autocomplete="current-password" ')

def signin():
    inner = ('<form class="flex flex-col gap-4" onsubmit="return false">' + field('Work email','',ph='name@yourfirm.example',id_='si-email') + pw(field('Password','',ph='••••••••',id_='si-pass')) +
             '<div class="flex items-center justify-between"><label class="inline-flex items-center gap-2 text-sm text-muted min-h-[44px]"><input type="checkbox" class="w-4 h-4 accent-[var(--accent)]">Keep me signed in on this device</label>'
             '<a href="#forgot" class="text-sm font-bold text-accent-text hover:underline min-h-[44px] inline-flex items-center">Forgot password?</a></div>' +
             btn('Sign in','primary','md','arrow-r','#mfa',extra='w-full h-11') + btn('Sign in with your firm’s SSO','secondary','md','key','#mfa',extra='w-full h-11') +
             '<p class="text-xs text-muted">Wrong details show one message: “Email or password is incorrect.” Accounts lock after repeated failures.</p></form>')
    return auth_shell('signin', 'Sign in', 'Firm workspace for lawyers and staff.', inner)

def mfa():
    boxes = ''.join(f'<input inputmode="numeric" maxlength="1" aria-label="Digit {i+1}" class="w-12 h-14 rounded-md bg-raised border border-line-strong text-center text-xl font-bold text-ink tnum" {"autocomplete=one-time-code" if i==0 else ""}>' for i in range(6))
    inner = ('<form class="flex flex-col gap-4" onsubmit="return false"><fieldset><legend class="text-xs font-bold text-muted mb-2">6-digit code from your authenticator app</legend>'
             f'<div class="flex gap-2 justify-between">{boxes}</div></fieldset>' + btn('Verify and continue','primary','md','check','#dashboard',extra='w-full h-11') +
             '<div class="flex flex-wrap justify-between gap-2">' + btn('Use a backup code','ghost','sm',dialog='dlg-backup') + btn('Back to sign in','ghost','sm',None,'#signin') + '</div></form>')
    return auth_shell('mfa', 'Check it’s you', 'Enter the code from your authenticator app. Codes change every 30 seconds.', inner)

def forgot():
    inner = ('<form class="flex flex-col gap-4" onsubmit="return false">' + field('Work email','',ph='name@yourfirm.example',id_='fg-email') +
             btn('Send reset link','primary','md',None,'#signin',toast='If an account exists for that email, a reset link is on its way.',extra='w-full h-11') +
             btn('Back to sign in','ghost','sm','chev-l','#signin') + '<p class="text-xs text-muted">We show the same message whether or not the email is registered.</p></form>')
    return auth_shell('forgot', 'Reset password', 'We will email you a link that works for 30 minutes.', inner)

def invite_accept():
    st = stepper([('Set password','now','',None),('Multi-factor sign-in','','',None),('Your profile','','',None)])
    num = lambda n, t: f'<h2 class="flex items-center gap-2 text-base font-bold text-ink"><span class="w-7 h-7 rounded-full bg-accent-subtle text-accent-text text-sm inline-flex items-center justify-center tnum">{n}</span>{t}</h2>'
    boxes = ''.join(f'<input inputmode="numeric" maxlength="1" aria-label="Digit {i+1}" class="w-11 h-12 rounded-md bg-raised border border-line-strong text-center text-lg font-bold text-ink tnum" {"autocomplete=one-time-code" if i==0 else ""}>' for i in range(6))
    s1 = (card(None, num(1, 'Set your password') + '<div class="mt-4 flex flex-col gap-4">' + field('Work email','shirin@yourfirm.example',id_='ia-e') +
          pw(field('New password *','',ph='At least 12 characters',id_='ia-p1')).replace('current-password','new-password') + pw(field('Repeat password *','',id_='ia-p2')).replace('current-password','new-password') +
          '<ul class="text-xs text-muted flex flex-col gap-1"><li>At least 12 characters</li><li>Not a password you use elsewhere</li></ul></div>'))
    s2 = card(None, num(2, 'Turn on multi-factor sign-in') + '<div class="mt-4 grid gap-4 sm:grid-cols-[140px_1fr] items-start">'
          f'<div class="w-[140px] h-[140px] rounded-md bg-raised border border-line flex flex-col items-center justify-center gap-1 text-muted" role="img" aria-label="QR code for your authenticator app">{ic("grid","w-10 h-10")}<span class="text-xs">QR code</span></div>'
          '<div class="flex flex-col gap-3"><p class="text-sm text-ink">Scan with an authenticator app (Microsoft or Google Authenticator), then enter the 6-digit code.</p>'
          f'<fieldset><legend class="sr-only">6-digit code</legend><div class="flex gap-1.5">{boxes}</div></fieldset>'
          f'<p class="text-xs text-muted">Can’t scan? Enter key <span class="tnum font-bold text-ink">JBSW Y3DP EHPK 3PXP</span>. Save your backup codes on the next screen.</p></div></div>')
    s3 = card(None, num(3, 'Your profile') + '<p class="mt-1 text-xs text-muted">Pre-filled by your administrator. It helps the firm suggest the right matters for you; it is never a performance rating.</p>' +
          '<div class="mt-4 grid gap-4 sm:grid-cols-2">' + field('Designation','Associate',id_='ia-d') + field('Practice area','Employment',id_='ia-pa') +
          field('Phone or extension','',ph='Ext. 2xx',id_='ia-ph') + field('Languages','Bangla, English',id_='ia-l') + '</div>' +
          '<div class="mt-4 flex flex-col gap-4">' + field('Expertise','',ph='e.g. Labour Court, wrongful termination, employment contracts',kind='textarea',id_='ia-x') +
          field('Prior experience','',ph='Past roles and the kinds of matters you handled',kind='textarea',id_='ia-pe') + '</div>')
    acts = (f'<div class="flex flex-col gap-2">{btn("Finish and open the workspace","primary","md","arrow-r","#dashboard",toast="Welcome · your account is ready",extra="w-full h-11")}'
            '<p class="text-xs text-muted">You can finish your profile later from your account menu. Activity is recorded in the audit log.</p></div>')
    return auth_shell('invite-accept', 'Welcome to the firm workspace', 'Shirin, you were invited by Rahman Kabir as an Associate. Three quick steps to get started.', st + s1 + s2 + s3 + acts, width='max-w-2xl')

# ---------------- Clients (CRM index) ----------------
def clients():
    rows = [[f'<a href="#client" class="inline-flex items-center gap-3 hover:underline">{avatar(i,"w-9 h-9 text-xs")}{t2(n, cid)}</a>', E(ind), f'<span class="tnum">{m}</span>', f'<span class="tnum">{o}</span>', E(li), person(a, rp), badge(s, st)]
            for i, n, cid, ind, m, o, li, a, rp, s, st in [
        ('MA','Meghna Agro Industries Ltd.','CL-0412','Agro-processing','3','5','2 days ago','SR','S. Rahman','Active','ok'),('PT','Padma Textiles Ltd.','CL-0388','Textiles','2','3','Yesterday','RK','R. Kabir','Active','ok'),
        ('KS','Karnaphuli Shipping','CL-0301','Shipping','1','2','1 week ago','RK','R. Kabir','Active','ok'),('RF','Rupsha Foods PLC','CL-0455','Food','1','1','Today','SR','S. Rahman','Active','ok'),
        ('DT','Delta Technologies','CL-0219','Technology','2','4','3 weeks ago','SR','S. Rahman','Follow-up due','warn'),('RA','Rahim Agro Ltd.','CL-0177','Agriculture','1','0','2 months ago','RK','R. Kabir','Dormant','neutral')]]
    body = (page_head('Clients', '64 active clients. Every client links to its matters, contacts, interactions and obligations.', btn('Export','secondary','md','download',dialog='dlg-export') + btn('Add client','primary','md','plus',dialog='dlg-client')) +
            f'<div class="flex flex-wrap items-end gap-2"><div class="w-full sm:w-72">{field("Search clients","",ph="Name, ID or contact",icon="search",id_="q-clients")}</div>'
            f'<div class="flex flex-wrap gap-2">{filt("Relationship partner",["Partner: Anyone","S. Rahman","R. Kabir"],"cl-own")}{filt("Industry",["Industry: All","Agro-processing","Textiles","Shipping"],"cl-ind")}{filt("Status",["Status: All","Active","Follow-up due","Dormant"],"cl-st")}</div></div>' +
            card(None, table([('Client',''),('Industry',''),('Active matters',''),('Open obligations',''),('Last interaction',''),('Relationship partner',''),('Status','')], rows, '1000px') + f'<p class="mt-3 text-xs text-muted inline-flex items-center gap-1.5">{ic("lock","w-3.5 h-3.5")}You see clients you own or work for. Management sees every client, subject to ethical walls. Counts include only matters you may open.</p>', pad='p-4'))
    return shell('clients', 'Clients', 'Clients', body)

# ---------------- Notifications ----------------
def notifications():
    groups = [('Today', [('alert','Hearing moved to 15 Jan','Jamuna Holdings · title suit · 5 min ago','Needs acknowledgement','bad',True,'#matter-hearings'),
                         ('upload','Client uploaded board resolution','Meghna Agro · shareholder dispute · 1 h ago','Verify','info',False,'#documents'),
                         ('user','You were assigned as lead','Rupsha Foods · employment claim · 2 h ago','Assignment','accent',False,'#matter-team')]),
              ('Earlier', [('shield','Trade licence renewal overdue','Meghna Agro · escalated to management · yesterday','Needs acknowledgement','bad',True,'#compliance'),
                           ('sparkles','AI assessment ready for review','Shareholder dispute · v3 · yesterday','Review','ai',False,'#ai'),
                           ('message','Client replied to a request','Padma Textiles · 2 days ago','Client action','info',False,'#matter-updates')])]
    html = ''.join(card(g, '<ul class="flex flex-col gap-2.5">' + ''.join(
        f'<li class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-raised"><span class="text-accent">{ic(i)}</span><a href="{h}" class="flex-1 min-w-[200px] hover:underline"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></a>{badge(s, tn)}'
        + (btn('Acknowledge','primary','sm','check',toast='Acknowledged · recorded with your name and time') if ack else '') + '</li>' for i, t, w, s, tn, ack, h in items) + '</ul>') for g, items in groups)
    body = (page_head('Notifications', 'Critical alerts stay here until someone acknowledges them.', btn('Mark all read','secondary','md','check',toast='All non-critical notifications marked as read') + btn('Preferences','secondary','md','settings',dialog='dlg-account')) +
            pills(['All · 12','Needs acknowledgement · 2','Assignments · 1','Client actions · 3','Deadlines · 4']) + html)
    return shell('notifications', 'Dashboard', 'Notifications', body)

# ---------------- Search ----------------
def search():
    grp = [('Matters', [('Shareholder dispute — share transfer validity','MTR-2026-0142 · Meghna Agro · Preparation','#matter')]),
           ('Clients', [('Meghna Agro Industries Ltd.','CL-0412 · Agro-processing','#client')]),
           ('Documents', [('Share transfer deed.pdf','Shareholder dispute · v2 · Internal','#matter-docs'),('Board_resolution_signed.pdf','Shareholder dispute · Received','#documents')]),
           ('Obligations', [('Trade licence renewal','Meghna Agro · overdue 2 days','#compliance')]),
           ('Knowledge', [('MTR-2024-0087 · Share transfer dispute','Archived matter · settled','#knowledge-record')])]
    html = ''.join(card(f'{g} · {len(it)}', '<ul class="flex flex-col gap-2">' + ''.join(f'<li><a href="{h}" class="flex flex-col p-3 rounded-md bg-raised hover:bg-hover"><span class="text-sm font-bold text-ink">{t}</span><span class="text-xs text-muted">{d}</span></a></li>' for t, d, h in it) + '</ul>') for g, it in grp)
    body = (page_head('Search results', '7 results for “share transfer”. Results only include records you are allowed to open.') +
            f'<div class="flex flex-wrap gap-2">{pills(["All · 7","Matters · 1","Clients · 1","Documents · 2","Obligations · 1","Knowledge · 1"])}{filt("Sort",["Most relevant","Newest first"],"s-sort")}</div>' +
            f'<div class="grid gap-6 xl:grid-cols-2 items-start">{html}</div>')
    return shell('search', 'Dashboard', 'Search', body)

# ---------------- Help ----------------
def help_():
    from screens_h import channels
    body = (page_head('Help and support', f'Guides, your firm’s administrators, and {VENDOR} platform support.', btn('Report a problem to my firm admin','secondary','md','alert',dialog='dlg-problem') + btn('My support tickets','primary','md','inbox','#support')) +
            card(f'Contact {VENDOR} platform support', channels() + f'<p class="mt-3 text-xs text-muted">{VENDOR} provides this platform to your firm. Their staff cannot see your matters, clients or documents. Your clients never contact {VENDOR}; they contact your firm.</p>', 'Platform status', dialog='dlg-pstatus') +
            '<div class="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">' + linkcard('inbox','Turn a request into a matter','Intake: source, AI review, verify, create','#intake-start') +
            linkcard('sparkles','Use AI safely','Drafts, sources and approval','#ai-start') + linkcard('users','Assign a team','Recommendations and capacity','#team-assign') +
            linkcard('message','Send a client update','Approval before anything reaches a client','#matter-updates') + linkcard('shield','Track a renewal','Register, reminders, evidence','#compliance') +
            linkcard('settings','Administer the firm','Branding, users, rules, audit','#branding') + '</div>' +
            card('Keyboard shortcuts', dl([('⌘K / Ctrl K','Search everything'),('G then M','Go to Matters'),('N','New intake'),('Esc','Close a dialog')], '140px')))
    return shell('help', 'Help & Support', 'Help and support', body)

# ---------------- Team allocation ----------------
def team_assign():
    st = stepper([('Select matter','done','','#team'),('Review recommendations','now','AI suggested · you decide'),('Confirm team','','')])
    m = card(None, f'<div class="flex flex-wrap items-center gap-4"><span class="w-12 h-12 rounded-md bg-accent-subtle text-accent inline-flex items-center justify-center">{ic("briefcase")}</span>'
             '<div class="flex-1 min-w-[200px]"><p class="text-base font-bold text-ink">Employment termination claim · Rupsha Foods PLC</p><p class="text-xs text-muted">MTR-2026-0163 · Litigation · Employment · Labour Court, Dhaka</p></div>' +
             badge('High priority','bad') + badge('Unassigned 2 days','bad') + btn('Open matter','ghost','sm','arrow-r','#matter') + '</div>')
    people = [('AC','Arif Chowdhury','Associate · Regulatory',48,'4 employment matters; knows the client from 2024','Strong fit','ok'),('TA','Tanvir Ahmed','Counsel · Commercial',86,'Senior employment experience; supervise only','Good fit','info'),
              ('MK','Mehnaz Karim','Associate · Corporate',71,'Labour Court drafting; available next week','Possible','neutral'),('LS','Labiba Sultana','Researcher',35,'Employment precedent research','Support role','neutral')]
    rec = '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="flex flex-wrap items-center gap-3 p-4 rounded-md bg-raised">{person(a,n,r)}<span class="flex-1 min-w-[200px] text-[13px] text-muted">{w}</span>'
        f'<span class="w-28">{bar(l, "bg-bad" if l>100 else "bg-warn" if l>=80 else "bg-info")}<span class="block mt-1 text-xs text-muted tnum">Capacity {l}%</span></span>{badge(f_, tn, False)}'
        f'{btn("Add","secondary","sm","plus",toast=n + " added to the proposed team")}</li>' for a, n, r, l, w, f_, tn in people) + '</ul>'
    recs = card('Recommended people', f'<div class="flex flex-wrap items-center gap-2 mb-3">{badge("AI suggested","ai",False)}<span class="text-xs text-muted flex-1">Expertise, past matters, client familiarity, urgency and workload.</span>{filt("Sort",["Best fit","Most capacity","Seniority"],"ta-sort")}</div>{rec}')
    sel = card('Proposed team', '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="flex items-center gap-3">{person(a,n,r)}<span class="ml-auto">{field_sel}</span></li>' for a, n, r, field_sel in [
        ('AC','Arif Chowdhury','Capacity 48% → 61%', badge('Lead','accent',False)),('TA','Tanvir Ahmed','Capacity 86% → 89%', badge('Support','info',False))]) + '</ul>' +
        '<div class="mt-4 flex flex-col gap-4">' + field('Lead *','',kind='select',opts=['Arif Chowdhury','Tanvir Ahmed'],id_='ta-owner',hint='The accountable owner. Everyone else on the team is Support.') +
        field('Reason for this assignment *','Employment experience and available capacity; Tanvir supervises given seniority.',kind='textarea',id_='ta-reason',hint='Recorded with your name and time. Visible in the matter’s team history.') + '</div>' +
        f'<div class="mt-4 flex flex-col gap-2">{btn("Confirm team assignment","primary","md","check","#matter-team",toast="Team assigned · Arif Chowdhury is the Lead",extra="w-full")}{btn("Save as draft","secondary","md",None,toast="Proposed team saved",extra="w-full")}</div>'
        '<p class="mt-3 text-xs text-muted">AI never assigns on its own. Capacity is an operational indicator, not a performance rating.</p>')
    body = page_head('Assign team to matter', 'Pick the right people with recommendations and live capacity. Management confirms every assignment.', btn('Back','secondary','md','chev-l','#team')) + st + m + \
           f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2">{recs}</div>{sel}</div>'
    return shell('team-assign', 'Team & Capacity', '<a href="#team" class="hover:text-ink hover:underline">Team and capacity</a> &nbsp;/&nbsp; Assign team', body)

# Lawyer profiles (sample). Key = lower-case initials; Nusrat Jahan keeps the original #team-member id.
PEOPLE = {
 'nj': dict(name='Nusrat Jahan', init='NJ', title='Senior Counsel · Corporate', email='nusrat@yourfirm.example', ext='Ext. 214', joined='2017', langs='Bangla, English',
            cap=112, status=[('Over capacity','bad',True),('Available for supervision only','warn',False)], load=[('Active matters','8'),('Open tasks','14'),('Hearings · 7 days','3'),('Leave','None planned')],
            matters=[('Shareholder dispute','Meghna Agro','Lead','08 Dec','Preparation','info'),('Land title rectification','Jamuna Holdings','Lead','03 Dec','Hearing scheduled','accent'),('Supply agreement renewal','Meghna Agro','Lead','18 Dec','Client review','warn')],
            week=['Client meeting','—','—','Hearing','Drafting'], skills=['Corporate litigation','Company Bench','Shareholder disputes','Banking recovery','Contract drafting'],
            exp=[('Share transfer set aside — board quorum not met','2024 · Lead · Closed, won'),('Rectification of register after disputed transfer','2023 · Lead · Closed, settled')]),
 'mk': dict(name='Mehnaz Karim', init='MK', title='Associate · Corporate', email='mehnaz@yourfirm.example', ext='Ext. 231', joined='2021', langs='Bangla, English',
            cap=71, status=[('Available','ok',True)], load=[('Active matters','5'),('Open tasks','9'),('Hearings · 7 days','1'),('Leave','None planned')],
            matters=[('Supply agreement renewal','Meghna Agro','Support','18 Dec','Client review','warn'),('Annual return filing','Meghna Agro','Lead','12 Dec','Preparation','info'),('Board resolution review','Padma Textiles','Support','10 Dec','Active','ok')],
            week=['Drafting','Drafting','Client meeting','—','—'], skills=['Corporate advisory','Company secretarial','Contract drafting','Client relationship · Meghna Agro'],
            exp=[('Minority shareholder relief against board conduct','2022 · Support · Closed, settled')]),
 'rh': dict(name='Rafiq Hasan', init='RH', title='Senior Associate · Corporate', email='rafiq@yourfirm.example', ext='Ext. 226', joined='2019', langs='Bangla, English',
            cap=104, status=[('Over capacity','bad',True)], load=[('Active matters','7'),('Open tasks','12'),('Hearings · 7 days','2'),('Leave','None planned')],
            matters=[('Register rectification','Surma Holdings','Lead','05 Dec','Hearing scheduled','accent'),('Debt recovery suit','Karnaphuli Bank','Support','11 Dec','Preparation','info'),('Share pledge enforcement','Rupsha Foods','Lead','16 Dec','Awaiting client','warn')],
            week=['Drafting','Hearing','Hearing','—','Research'], skills=['Rectification of register','Company Bench','Banking recovery','Legal research'],
            exp=[('Rectification of register after disputed transfer','2023 · Support · Closed, settled')]),
 'ta': dict(name='Tanvir Ahmed', init='TA', title='Counsel · Commercial', email='tanvir@yourfirm.example', ext='Ext. 219', joined='2018', langs='Bangla, English, Hindi',
            cap=86, status=[('Near capacity','warn',True)], load=[('Active matters','6'),('Open tasks','10'),('Hearings · 7 days','1'),('Leave','Fri 4 Dec')],
            matters=[('Distribution agreement dispute','Rahim Agro','Lead','09 Dec','Preparation','info'),('Articles amendment advice','Padma Textiles','Lead','14 Dec','Client review','warn')],
            week=['Client meeting','Drafting','—','—','Leave'], skills=['Board authority','Articles of association','Commercial contracts','Arbitration'],
            exp=[('Transfer to a non-member under the pre-emption clause','2021 · Lead · Closed, won')]),
}

PEOPLE['ac'] = dict(name='Arif Chowdhury', init='AC', title='Associate · Regulatory', email='arif@yourfirm.example', ext='Ext. 238', joined='2022', langs='Bangla, English',
    cap=48, status=[('Available','ok',True)], load=[('Active matters','3'),('Open tasks','6'),('Hearings · 7 days','0'),('Leave','None planned')],
    matters=[('Factory licence renewal','Padma Textiles','Lead','13 Dec','Preparation','info'),('Fire licence renewal','Padma Textiles','Lead','02 Feb','Active','ok'),('Regulatory advisory','Rupsha Foods','Support','10 Dec','Client review','warn')],
    week=['—','Research','—','—','—'], skills=['Employment law','Labour Court practice','Regulatory licensing','Compliance filings'],
    exp=[('Wrongful termination claim, Labour Court','2025 · Lead · Closed, settled')])
PEOPLE['ls'] = dict(name='Labiba Sultana', init='LS', title='Researcher · Litigation support', email='labiba@yourfirm.example', ext='Ext. 245', joined='2024', langs='Bangla, English',
    cap=35, status=[('Available','ok',True)], load=[('Active matters','2'),('Open tasks','7'),('Hearings · 7 days','0'),('Leave','None planned')],
    matters=[('Shareholder dispute','Meghna Agro','Support','06 Dec','Preparation','info'),('Title suit','Jamuna Holdings','Support','03 Dec','Hearing scheduled','accent')],
    week=['Research','Research','—','Drafting','—'], skills=['Legal research','Case law compilation','Hearing bundles'],
    exp=[('Precedent research: share transfers','2025 · Support · Knowledge item')])

def profile_id(key):
    """Screen id of a lawyer profile."""
    return 'team-member' if key == 'nj' else f'team-member-{key}'

def team_member_for(key):
    p = PEOPLE[key]
    tone = 'text-bad' if p['cap'] > 100 else 'text-warn' if p['cap'] >= 80 else 'text-ink'
    head = (f'<div class="flex flex-wrap items-center gap-4">{avatar(p["init"],"w-16 h-16 text-xl")}<div class="flex-1 min-w-[200px]"><h1 class="font-display text-[30px] leading-9 font-semibold text-ink">{E(p["name"])}</h1>'
            f'<p class="text-[13px] text-muted">{E(p["title"])} · {E(p["email"])}</p><div class="mt-2 flex flex-wrap gap-2">' + ''.join(badge(t, tn, d) for t, tn, d in p['status']) + '</div></div>'
            f'<div class="flex flex-wrap gap-2">{btn("Back","secondary","md","chev-l","#team")}{btn("Rebalance work","primary","md","refresh",dialog="dlg-rebalance")}</div></div>')
    about = card('Profile', dl([('Role', E(p['title'])), ('Seniority', E(p['title'].split(' · ')[0]) + f' · at the firm since {p["joined"]}'), ('Email', E(p['email'])), ('Phone', E(p['ext'])), ('At the firm since', p['joined']), ('Languages', E(p['langs']))], '130px'))
    load = card('Current workload', f'<div class="flex flex-wrap items-center gap-6"><div><p class="font-display text-[40px] leading-[48px] font-semibold {tone} tnum">{p["cap"]}%</p><p class="text-xs text-muted">of configured capacity</p></div>'
                + dl(p['load'], '130px') + '</div><p class="mt-3 text-xs text-muted">Calculated from matters, tasks and hearings using the firm’s weights. Operational indicator only — never a performance score.</p>')
    mats = card('Active matters', table([('Matter',''),('Role',''),('Next date',''),('Stage','')], [
        [f'<a href="#matter" class="hover:underline">{t2(m, c)}</a>', r, d, badge(st, tn)] for m, c, r, d, st, tn in p['matters']], '560px'), f'All {p["load"][0][1]}', '#matters')
    exp = card('Relevant past matters', '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="p-3 rounded-md bg-raised"><a href="#knowledge-record" class="text-sm font-bold text-ink hover:underline">{E(t)}</a><span class="block text-xs text-muted">{E(s)}</span></li>' for t, s in p['exp']) + '</ul>'
        '<p class="mt-3 text-xs text-muted">Closed matters you may see. Experience only, not a quality score.</p>', 'Knowledge', '#knowledge')
    bgs = {'Hearing':'bg-accent-subtle','Client meeting':'bg-info-bg','Leave':'bg-warn-bg'}
    wk = card('This week', '<div class="grid grid-cols-5 gap-2 text-center">' + ''.join(f'<div class="p-2 rounded-md {bgs.get(t,"bg-raised")}"><p class="text-xs font-bold text-ink">{d}</p><p class="text-xs text-muted">{t}</p></div>' for d, t in zip(
        ['Mon','Tue','Wed','Thu','Fri'], p['week'])) + '</div>', 'Team calendar', '#team-calendar')
    sk = card('Skills and expertise', '<div class="flex flex-wrap gap-2">' + ''.join(badge(x,'neutral',False) for x in p['skills']) + '</div><p class="mt-3 text-xs text-muted">Maintained by the lawyer and practice head. Used for recommendations.</p>', 'Edit', dialog='dlg-skills')
    body = head + f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{load}{mats}{exp}</div><div class="flex flex-col gap-6">{about}{wk}{sk}</div></div>'
    return shell(profile_id(key), 'Team & Capacity', f'<a href="#team" class="hover:text-ink hover:underline">Team and capacity</a> &nbsp;/&nbsp; {E(p["name"])}', body)

def team_member():
    return team_member_for('nj')

def team_calendar():
    days = ['Mon 30','Tue 1','Wed 2','Thu 3','Fri 4']
    ppl = [('NJ','Nusrat Jahan',112,['Meeting','—','—','Hearing','Drafting']),('RH','Rafiq Hasan',104,['Drafting','Hearing','Hearing','—','Research']),('TA','Tanvir Ahmed',86,['Meeting','Drafting','—','—','Leave']),
           ('MK','Mehnaz Karim',71,['Drafting','Drafting','Meeting','—','—']),('AC','Arif Chowdhury',48,['—','Research','—','—','—'])]
    tone = {'Hearing':'bg-accent-subtle text-accent-text','Meeting':'bg-info-bg text-info','Drafting':'bg-raised text-ink','Research':'bg-ai-bg text-ai','Leave':'bg-warn-bg text-warn','—':'text-muted'}
    rows = [[f'<a href="#{profile_id(a.lower())}" class="hover:underline">{person(a, n, f"Capacity {l}%")}</a>'] + [f'<span class="inline-block px-2 py-1 rounded text-xs font-bold {tone[c]}">{"Free" if c=="—" else c}</span>' for c in cs] for a, n, l, cs in ppl]
    un = card('Unassigned matters', '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="p-3 rounded-md bg-raised flex flex-col gap-2"><span class="text-sm font-bold text-ink">{t}</span><span class="text-xs text-muted">{s}</span><span>{btn("Assign","primary","sm","user","#team-assign")}</span></li>' for t, s in [
        ('Employment termination claim','Rupsha Foods · High · 2 days unassigned'),('Distribution agreement drafting','Rahim Agro · Low · new today')]) + '</ul>')
    body = (page_head('Team calendar', 'Commitments and availability before you allocate work. Leave comes from the HR calendar when connected.', btn('Back','secondary','md','chev-l','#team') + btn('Allocate matter','primary','md','plus','#team-assign')) +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2">' + card('30 Nov – 4 Dec 2026', table([('Lawyer','')] + [(d, '') for d in days], rows, '760px')) + f'</div>{un}</div>')
    return shell('team-calendar', 'Team & Capacity', '<a href="#team" class="hover:text-ink hover:underline">Team and capacity</a> &nbsp;/&nbsp; Calendar', body)

# ---------------- Settings ----------------
def settings_matters():
    areas = card('Practice areas and matter types', table([('Practice area',''),('Matter types',''),('Mandatory fields',''),('','w-12')], [
        [t1(a), E(t), E(m), f'<button type="button" aria-label="Edit {a}" data-dialog="dlg-config" aria-haspopup="dialog" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("edit","w-4 h-4")}</button>'] for a, t, m in [
        ('Corporate','Litigation, Advisory, Transaction','Forum, owner, confidentiality'),('Banking','Recovery suit, Advisory','Forum, owner, claim amount'),('Employment','Litigation, Advisory','Forum, owner'),('Regulatory','Compliance, Licensing','Authority, due date')]], '720px'), 'Add practice area', dialog='dlg-config')
    sts = [('Intake','neutral','Assessment, Cancelled'),('Assessment','neutral','Preparation, On hold, Cancelled'),('Preparation','info','Active, Awaiting client, Hearing scheduled, On hold'),('Awaiting client','warn','Preparation, Active, On hold'),
           ('Hearing scheduled','accent','Active, Preparation'),('Active','ok','Completed, On hold'),('On hold','neutral','Previous status (with reason)'),('Completed','ok','Closed'),('Closed','neutral','Reopen (management only)')]
    stat = card('Matter statuses and allowed next steps', table([('Status',''),('Can move to',''),('Reason required','')], [[badge(s, t), E(n), 'Yes'] for s, t, n in sts], '720px') +
                '<p class="mt-3 text-xs text-muted">Every status change records who, when and why. Closing requires an outcome.</p>', 'Edit statuses', dialog='dlg-config')
    dv = card('Default visibility by document type', table([('Document type',''),('Default visibility',''),('Rule',''),('','w-12')], [
        [t1(t), vis_badge(v), E(r), f'<button type="button" aria-label="Edit default for {t}" data-dialog="dlg-config" aria-haspopup="dialog" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("edit","w-4 h-4")}</button>'] for t, v, r in [
        ('Evidence','Internal','Staff can share it per document'),('Court document','Client visible','Notices and orders the client should see'),('Opinion','Internal','Sharing with the client needs lawyer approval'),
        ('Correspondence','Internal','Staff can share it per document'),('Witness statement','Restricted','Access list set when uploading'),('Client upload (portal)','Client visible','The client always sees what they uploaded'),
        ('AI-generated draft','Internal','Fixed: AI content cannot default to Client visible')]], '760px') +
        '<p class="mt-3 text-xs text-muted">Applied when a document is uploaded. Staff can change it per document from Document actions, with a reason; every change is audited.</p>', 'Add document type', dialog='dlg-config')
    edit = lambda n: f'<button type="button" aria-label="Edit {E(n)}" data-dialog="dlg-config" aria-haspopup="dialog" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("edit","w-4 h-4")}</button>'
    pri = card('Priorities', table([('Priority',''),('Meaning',''),('Shown as',''),('','w-12')], [
        [t1(p), E(m), badge(p, t), edit(p)] for p, m, t in [('High','Hearing or deadline within 14 days, or client at risk','bad'),('Medium','Normal work','warn'),('Low','No date pressure','neutral')]], '640px') +
        '<p class="mt-3 text-xs text-muted">Used for matters, tasks and intake. Each priority keeps its label and colour; never colour alone.</p>', 'Add priority', dialog='dlg-config')
    ctypes = card('Compliance obligation types', table([('Type',''),('Authority',''),('Recurrence',''),('Checklist',''),('Reminders',''),('','w-12')], [
        [t1(n), E(a), E(r), E(c), E(rm), edit(n)] for n, a, r, c, rm in [
        ('Trade licence renewal','City Corporation','Yearly','Trade licence renewal v2','T-90 … T-1'),('RJSC annual return','RJSC','Yearly','RJSC annual return v1','T-60 … T-1'),
        ('Factory licence','DIFE','Yearly','Factory licence v1','T-90 … T-1'),('IRC renewal','CCI&E','Yearly','IRC renewal v1','T-60 … T-1'),('Agreement expiry','Contract','One-time','None','T-90, T-30, T-7')]], '820px') +
        '<p class="mt-3 text-xs text-muted">The types offered in Add obligation. Reminder timing per type is set in Alert rules.</p>', 'Add obligation type', dialog='dlg-config')
    return settings_page('settings-matters', 'Matter setup', 'Practice areas, matter types, priorities, the status workflow, default document visibility and compliance obligation types (SRS FR-120).', areas + stat + pri + dv + ctypes, 'Matter setup')

def settings_templates():
    rows = [[t1(n), E(k), f'v{v}', badge(s, st), E(u)] for n, k, v, s, st, u in [
        ('Litigation — hearing preparation','Checklist',4,'Approved','ok','12 Nov · N. Jahan'),('Trade licence renewal','Compliance checklist',2,'Approved','ok','01 Oct · F. Akter'),
        ('Client information request','Letter template',3,'Approved','ok','20 Sep · S. Rahman'),('Matter closing letter','Letter template',1,'Draft','warn','Today · R. Kabir')]]
    return settings_page('settings-templates', 'Checklists and templates', 'Versioned checklists and approved templates. Only approved versions can be used on matters.',
                         card(None, table([('Name',''),('Type',''),('Version',''),('Status',''),('Last change','')], rows, '760px'), pad='p-4'), 'Checklists and templates', btn('New template','primary','md','plus',dialog='dlg-config'))

def settings_alerts():
    offs = ''.join(f'<label class="inline-flex items-center gap-2 h-10 px-3 rounded-md bg-raised border border-line text-sm text-ink"><input type="checkbox" {"checked" if c else ""} class="w-4 h-4 accent-[var(--accent)]">T-{d}</label>' for d, c in [(90,True),(60,True),(30,True),(14,True),(7,True),(3,False),(1,True)])
    rule = card('Compliance reminders · Trade licence renewal', f'<fieldset><legend class="text-xs font-bold text-muted mb-2">Remind before the due date (days)</legend><div class="flex flex-wrap gap-2">{offs}</div></fieldset>'
                '<div class="mt-4 grid gap-4 sm:grid-cols-2">' + field('Remind','',kind='select',opts=['Owner and client contact','Owner only'],id_='ar-who') + field('Escalate when overdue to','',kind='select',opts=['Relationship partner, then management','Management'],id_='ar-esc') + '</div>'
                f'<div class="mt-4 flex justify-end">{btn("Save rule","primary","md","check",toast="Alert rule saved · audited")}</div>')
    others = card('Other rules', table([('Rule',''),('Trigger',''),('Recipients',''),('Channel','')], [
        [t1('Hearing preparation'),'T-7, T-3, T-1 before hearing','Matter team','In-app, email'],[t1('Overdue task'),'1 day overdue','Owner, then lead after 3 days','In-app'],
        [t1('Unassigned matter'),'Unassigned for 24 h','Management','In-app, email'],[t1('Client action overdue'),'Due date passed','Lead, client contact','In-app, email, portal']], '760px'), 'Add rule', dialog='dlg-config')
    esc = card('Escalation rules by risk, client or owner', table([('Applies to',''),('When',''),('Escalate to',''),('Channel',''),('','w-12')], [
        [t1(a), E(w), E(t), E(c), f'<button type="button" aria-label="Edit rule: {a}" data-dialog="dlg-esc-rule" aria-haspopup="dialog" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("edit","w-4 h-4")}</button>'] for a, w, t, c in [
        ('Risk: High','14 days before due','Relationship partner','In-app, email'),('Risk: High','1 day overdue','Management','In-app, email'),
        ('Client: Meghna Agro Industries','7 days before due','Sadia Rahman (relationship partner)','In-app, email'),('Owner: anyone on leave','On the due date','Owner’s manager','In-app')]], '760px') +
        '<p class="mt-3 text-xs text-muted">These add to the reminder rules per obligation type. When several rules match, the earliest escalation wins.</p>', 'Add escalation rule', dialog='dlg-esc-rule')
    return settings_page('settings-alerts', 'Alert rules', 'Reminder offsets, recipients and escalation for deadlines and obligations.', rule + esc + others, 'Alert rules')

def settings_capacity():
    num = lambda v, fid, lab: f'<label class="inline-flex items-center gap-2"><span class="sr-only">{lab}</span><input id="{fid}" value="{v}" inputmode="numeric" class="h-10 w-20 rounded-md bg-raised border border-line px-3 text-sm text-ink text-right tnum"></label>'
    w = card('Workload weights', table([('Counts towards workload',''),('Points',''),('Example','')], [
        [t1(a), num(p, f'cw-{i}', a + ' points'), E(e)] for i, (a, p, e) in enumerate([
        ('Active matter as Lead','10','Nusrat leads 8 matters = 80 points'),('Active matter as Support','5','—'),('Open task','1','Per task assigned to the person'),
        ('Hearing in the next 7 days','4','Preparation load'),('Client meeting in the next 7 days','1','—')])], '640px') +
        '<p class="mt-3 text-xs text-muted">Workload % = points ÷ the person’s configured capacity. Default capacity is 100 points; set part-time or reduced capacity per person in Users and roles.</p>')
    th = card('Thresholds', '<div class="grid gap-4 sm:grid-cols-2">' + field('“Busy” from (%)','80',id_='ct-b') + field('“Over capacity” from (%)','100',id_='ct-o') + '</div>' +
        f'<div class="mt-4 flex flex-wrap items-center gap-3 text-xs text-muted"><span class="inline-flex items-center gap-1.5"><span class="w-3 h-3 rounded-sm bg-info"></span>Under 80%</span><span class="inline-flex items-center gap-1.5"><span class="w-3 h-3 rounded-sm bg-warn"></span>Busy</span><span class="inline-flex items-center gap-1.5"><span class="w-3 h-3 rounded-sm bg-bad"></span>Over capacity</span></div>')
    rules = card(None, note('Capacity is an operational indicator for planning work. It is never a performance rating, and it is not shown to clients.', 'info', 'users') +
        f'<div class="mt-4 flex flex-wrap justify-end gap-2">{btn("Reset to defaults","secondary","md",None,toast="Defaults restored · not saved yet")}{btn("Save","primary","md","check",toast="Capacity settings saved · recalculated for everyone · audited")}</div>', pad='p-4')
    return settings_page('settings-capacity', 'Capacity', 'How workload is calculated and when someone shows as busy or over capacity (SRS FR-060).', w + th + rules, 'Capacity')

def settings_audit():
    rows = [[f'<span class="whitespace-nowrap tnum">{w}</span>', person(a, n), E(ac), E(en), badge(r, tn, False)] for w, a, n, ac, en, r, tn in [
        ('Today 09:40','NJ','Nusrat Jahan','Approved AI assessment v3','MTR-2026-0142','AI','ai'),('Today 09:02','RK','Rahman Kabir','Changed role: Mehnaz Karim → Associate','User','Access','bad'),
        ('Yesterday 18:12','MK','Mahbub Kabir (client)','Downloaded Hearing notice.pdf','MTR-2026-0142','Sharing','info'),('24 Nov 11:16','FA','Farhana Akter','Visibility → Client visible: Memorandum & Articles.pdf','MTR-2026-0142','Sharing','info'),
        ('24 Nov 08:30','IT','IT Administrator','Updated alert rule: Trade licence renewal','Configuration','Config','neutral'),('23 Nov 21:04','—','Unknown','Failed sign-in (3 attempts)','rahman@yourfirm.example','Security','bad')]]
    content = (f'<div class="flex flex-wrap gap-2">{filt("Actor",["Any actor","Nusrat Jahan","Rahman Kabir","Clients"],"au-a")}{filt("Entity",["Any entity","Matters","Users","Documents","Configuration"],"au-e")}{filt("Action",["Any action","Access","AI","Sharing","Security","Config"],"au-c")}{filt("Date",["Last 7 days","Last 30 days","Custom range"],"au-d")}</div>' +
               card(None, table([('When',''),('Actor',''),('Action',''),('Record',''),('Category','')], rows, '900px'), pad='p-4') + '<p class="text-xs text-muted">Read-only and append-only. Exports are themselves recorded.</p>')
    return settings_page('settings-audit', 'Audit log', 'Security, access, sharing, AI approval and configuration events.', content, 'Audit log', btn('Export','secondary','md','download',dialog='dlg-export'))

# ---------------- States (DESIGN_GUIDE 5.2) ----------------
def states():
    body = (page_head('Screen states', 'Loading, empty, error, AI working and no-permission patterns. Every list and detail screen uses these.') +
            '<div class="grid gap-6 xl:grid-cols-2 items-start">' +
            card('Loading · Matters table', state_loading()) +
            card('Empty · Matters filtered view', state_empty('No matters match these filters', 'Try removing a filter, or start a new intake.', btn('New intake','primary','md','plus','#intake-start'))) +
            card('Error · AI job failed', state_error('The missing-documents checklist could not be generated', 'The source file Payroll_register_Q3.xlsx could not be read. Nothing was changed.',
                 btn('Retry','primary','sm','refresh',toast='Retrying AI job…') + btn('Use the manual checklist','secondary','sm','check','#matter-docs'))) +
            card('AI working · page stays usable', state_working('Generating assessment v4', 'Started 20 s ago. You can keep working; we will notify you.', '#ai')) +
            card('No permission · restricted matter', state_denied()) +
            card('Inline field error', '<div class="flex flex-col gap-1.5"><label for="st-err" class="text-xs font-bold text-muted">Accountable owner *</label><select id="st-err" aria-invalid="true" aria-describedby="st-err-m" class="h-10 w-full rounded-md bg-raised border border-bad px-3 text-sm text-ink"><option>Choose…</option></select>'
                 f'<p id="st-err-m" class="text-xs text-bad inline-flex items-center gap-1.5">{ic("alert","w-3.5 h-3.5")}Choose an owner before creating the matter.</p></div>') + '</div>')
    return shell('states', 'Dashboard', 'Design system &nbsp;/&nbsp; Screen states', body)

def denied():
    return shell('denied', 'Matters', 'Matters &nbsp;/&nbsp; Restricted', card(None, state_denied('#matters')))

# ---------------- Settings: security, notifications & portal, integrations, retention ----------------
def save_bar(toast):
    return f'<div class="flex flex-wrap justify-end gap-2">{btn("Discard changes","secondary","md",None,toast="Changes discarded")}{btn("Save","primary","md","check",toast=toast)}</div>'

def settings_security():
    mfa = card('Multi-factor sign-in', '<ul class="flex flex-col divide-y divide-line">' + ''.join(switch_row(t, d, on) for t, d, on in [
        ('Required for everyone','All staff use an authenticator app or the firm’s SSO with MFA.',True),
        ('Required for client portal admins','Client organisation admins confirm a code at sign-in.',True),
        ('Allow backup codes','10 single-use codes per person, for a lost phone.',True)]) + '</ul>')
    sso = card('Single sign-on (SSO)', '<div class="grid gap-4 sm:grid-cols-2">' + field('Provider','',kind='select',opts=['Microsoft Entra ID (OIDC)','Google Workspace (OIDC)','Other SAML 2.0 provider','Not used'],id_='sec-sso') +
        field('Email domain','yourfirm.example',id_='sec-dom') + '</div>' +
        f'<div class="mt-4 flex flex-wrap items-center gap-2">{badge("Connected","ok")}<span class="text-xs text-muted mr-auto">Last test sign-in today 08:55 · status also shown in Integrations</span>{btn("Test sign-in","secondary","sm","key",toast="Test sign-in succeeded")}</div>' +
        '<ul class="mt-2 flex flex-col divide-y divide-line">' + switch_row('Keep password sign-in as a fallback', 'Only firm administrators can use it when SSO is down. Every use is audited.', True) + '</ul>')
    sess = card('Sessions', '<div class="grid gap-4 sm:grid-cols-3">' + field('Sign out after inactivity','',kind='select',opts=['30 minutes','15 minutes','1 hour','4 hours'],id_='sec-idle') +
        field('Longest session','',kind='select',opts=['12 hours','8 hours','24 hours'],id_='sec-max') + field('“Keep me signed in”','',kind='select',opts=['Up to 14 days on trusted devices','Not allowed'],id_='sec-keep') + '</div>' +
        f'<div class="mt-4 flex flex-wrap items-center gap-3"><p class="text-xs text-muted mr-auto">Use this if a device is lost or someone leaves the firm. It is audited.</p>{btn("Sign everyone out now","secondary","md","lock",toast="All sessions ended · everyone signs in again · audited")}</div>')
    pwd = card('Passwords and lockout', '<div class="grid gap-4 sm:grid-cols-3">' + field('Minimum length','12',id_='sec-len') +
        field('Lock account after','',kind='select',opts=['5 failed attempts','3 failed attempts','10 failed attempts'],id_='sec-lock') + field('Unlock','',kind='select',opts=['After 30 minutes or by an admin','By an admin only'],id_='sec-unl') + '</div>' +
        '<p class="mt-3 text-xs text-muted">Wrong details always show one message (“Email or password is incorrect”). Lockouts and unlocks are recorded in the audit log.</p>')
    return settings_page('settings-security', 'Security and sign-in', 'Multi-factor sign-in, single sign-on, session limits and password rules (SRS SEC-AUTH-002, -007, -008).',
                         mfa + sso + sess + pwd + save_bar('Security settings saved · audited'), 'Security and sign-in')

def settings_notifications():
    tpl = card('Email templates', table([('Email',''),('Sent to',''),('Last change',''),('','w-12')], [
        [t1(n), E(w), E(c), f'<button type="button" aria-label="Edit template: {n}" data-dialog="dlg-config" aria-haspopup="dialog" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("edit","w-4 h-4")}</button>'] for n, w, c in [
        ('Client update approved','Client contacts','12 Nov · v3'),('Document requested','Client contacts','02 Oct · v2'),('Hearing reminder','Matter team','15 Sep · v1'),
        ('Compliance reminder','Owner and client contact','20 Sep · v2'),('Invite to the workspace','New staff','29 Nov · v1')]], '640px') +
        '<p class="mt-3 text-xs text-muted">Templates use the firm’s name, logo and colour. Legal content in client emails always goes through lawyer approval first.</p>', 'Add template', dialog='dlg-config')
    prefs = card('What clients can change', '<ul class="flex flex-col divide-y divide-line">' + ''.join(switch_row(t, d, on) for t, d, on in [
        ('Choose email or portal-only for updates','Legal notices and hearing dates are always sent by email as well.',True),
        ('Set quiet hours','No non-urgent emails during the hours the client chooses.',True),
        ('Turn off reminder emails','Off: clients always get reminders for actions that are due.',False)]) + '</ul>' +
        '<p class="mt-3 text-xs text-muted">Channels are the portal and email only. The platform does not send WhatsApp messages.</p>')
    admin = card('Client portal administration', '<ul class="flex flex-col divide-y divide-line">' + ''.join(switch_row(t, d, on) for t, d, on in [
        ('Client admins can invite colleagues','New client users still need the firm’s approval before they can sign in.',True),
        ('Client admins can remove colleagues','Removal takes effect at once and is audited.',True),
        ('Client admins can choose which matters a colleague sees','Only within the matters their organisation is authorised for.',True)]) + '</ul>')
    return settings_page('settings-notifications', 'Notifications and client portal', 'Email templates, what clients may change, and what client admins may do (SRS FR-069, FR-072, FR-113).',
                         tpl + prefs + admin + save_bar('Notification and portal settings saved · audited'), 'Notifications and client portal')

def settings_integrations():
    rows = [
        ('key','Single sign-on','Microsoft Entra ID','Connected','ok','Today 08:55','Settings → Security and sign-in', btn('Test','secondary','sm',None,toast='Test sign-in succeeded')),
        ('calendar','Calendar sync','Microsoft 365 calendars · 14 people','Connected','ok','Today 09:30','Hearings and deadlines only; legal details stay in the platform', btn('Sync now','secondary','sm','refresh',toast='Calendar sync started')),
        ('message','Email notifications','Firm mail server (SMTP)','Connected','ok','Today 09:41','Outgoing only: reminders, invites, approved client updates', btn('Send test','secondary','sm',None,toast='Test email sent to you')),
        ('search','Search index','Documents and knowledge','Delayed','warn','12 min behind','Search may miss the newest documents; the records themselves are complete', btn('Retry','secondary','sm','refresh',toast='Re-indexing started')),
        ('shield','Malware scanning','Upload scanner','Connected','ok','Scanned 214 files today','1 file quarantined this week', btn('Open Documents','ghost','sm','arrow-r','#documents')),
    ]
    tbl = card('Connections and health', '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-raised"><span class="w-10 h-10 rounded-md bg-surface border border-line inline-flex items-center justify-center text-muted">{ic(i,"w-4 h-4")}</span>'
        f'<span class="flex-1 min-w-[200px]"><span class="block text-sm font-bold text-ink">{n}</span><span class="block text-xs text-muted">{w} · {E(note_)}</span></span>'
        f'<span class="text-right"><span class="block">{badge(st, tn)}</span><span class="block mt-1 text-xs text-muted tnum">{E(last)}</span></span>{act}</li>' for i, n, w, st, tn, last, note_, act in rows) + '</ul>')
    open_ = card('Not connected', '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="flex flex-wrap items-start gap-3 p-3 rounded-md border border-dashed border-line-strong"><span class="text-muted mt-0.5">{ic(i,"w-4 h-4")}</span><span class="flex-1 min-w-[200px]"><span class="block text-sm font-bold text-ink">{n}</span><span class="block text-xs text-muted">{E(d)}</span></span>{badge(b, tn, False)}</li>' for i, n, d, b, tn in [
        ('inbox','Email intake (mailbox)','No mailbox connection. Staff paste the email text into a new intake; the original is kept unchanged.','Open decision · INT-001','warn'),
        ('message','WhatsApp','No WhatsApp connection. Staff upload screenshots into a new intake. A provider may be added later.','Open decision · FR-116','warn'),
        ('file','Billing system','Billing references are entered manually in this phase.','Phase 2 · INT-006','neutral'),
        ('book','Legal research services','Only with a licence that allows it.','Phase 3 · INT-007','neutral')]) + '</ul>')
    return settings_page('settings-integrations', 'Integrations', 'Connections to other systems and their health. Problems show here first; the platform keeps working without them (SRS ERR-004, ERR-010).',
                         note('If a connection fails, work continues: calendar items stay in the platform, emails retry, and search falls back to the records themselves.', 'info', 'alert') + tbl + open_, 'Integrations')

def settings_retention():
    rows = card('Retention by record type', table([('Records',''),('Keep for',''),('Then',''),('','w-12')], [
        [t1(r), f'<span class="tnum">{k}</span>', E(t), f'<button type="button" aria-label="Edit retention: {r}" data-dialog="dlg-config" aria-haspopup="dialog" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("edit","w-4 h-4")}</button>'] for r, k, t in [
        ('Closed matters and their documents','10 years after closing','Delete, unless on legal hold'),('Knowledge items','Same as their matter','Removed from search, then deleted'),
        ('Archived documents (uploaded by mistake)','1 year after archiving','Delete'),('Quarantined files','90 days','Delete'),
        ('AI versions and drafts','Same as their matter','Delete'),('Intake requests not converted','2 years','Delete'),
        ('Audit log','7 years','Delete (never edited before then)'),('Client portal users removed','1 year','Anonymise')]], '720px') +
        '<p class="mt-3 text-xs text-muted">Sample periods. The firm sets them from its own retention policy (SRS NFR-018, to be confirmed).</p>')
    hold = card('Legal holds', table([('Matter',''),('Reason',''),('Placed by',''),('Since','')], [
        [f'<a href="#matter" class="hover:underline">{t1("Title suit · Jamuna Holdings")}</a>', 'Related appeal pending', 'Rahman Kabir', '14 Oct 2026']], '620px') +
        '<p class="mt-3 text-xs text-muted">Nothing on legal hold is deleted, whatever the retention period.</p>', 'Add legal hold', dialog='dlg-config')
    run = card('Deletion runs', '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="flex flex-wrap items-center gap-3 text-sm"><span class="flex-1 min-w-[220px] text-ink">{E(t)}</span><span class="text-xs text-muted tnum">{E(w)}</span>{badge(s, tn)}</li>' for t, w, s, tn in [
        ('Monthly run: 3 closed matters past 10 years · 41 quarantined files','Next: 01 Jan 2027','Needs approval','warn'),('December run','01 Dec 2026 · 12 items deleted','Completed','ok')]) + '</ul>' +
        '<p class="mt-3 text-xs text-muted">Each run is listed for approval first, and every deletion is recorded in the audit log with a certificate.</p>', 'Review next run', dialog='dlg-config')
    return settings_page('settings-retention', 'Data retention', 'How long records are kept, legal holds, and approved deletion (SRS SEC-010, DATA-003).',
                         rows + hold + run, 'Data retention')
