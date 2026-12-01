"""Flow completion: intake journey, matters board, matter workspace tabs, close/archive, AI start, tasks, knowledge record."""
from kit import *
from screens_a import matter_shell, intake_steps, conf

IN_CRUMB = '<a href="#intake-queue" class="hover:text-ink hover:underline">Intake</a> &nbsp;/&nbsp; INT-2026-0388'

# ---------------- Intake journey ----------------
SRC_TONE = {'WhatsApp screenshot':'ok','Pasted email':'info','Client portal':'accent','Voice note':'ai','Manual':'neutral','Document upload':'neutral'}
NO_LINK = ('There is no connection to WhatsApp or any mailbox. Staff upload screenshots or paste the email; '
           'the screenshot or pasted text is kept unchanged as the original source.')

def intake_queue():
    k = '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(170px,1fr))]">' + ''.join(kpi(*x, href='#intake-queue') for x in [
        ('gold','New today','6','2 WhatsApp screenshots, 1 pasted email','inbox'),('sky','AI extraction ready','4','Waiting for review','sparkles'),
        ('red','Older than 2 days','3','Oldest 5 days','clock'),('green','Converted this month','22','Median 1.6 days','check')]) + '</div>'
    rows = [[f'<a href="{h}" class="hover:underline">{t2(t,i)}</a>', badge(s, SRC_TONE[s], False), m, badge(st,stt), person(a,n), f'<span class="tnum whitespace-nowrap">{age}</span>']
            for t,i,s,m,st,stt,a,n,age,h in [
        ('Shareholder dispute — share transfer','INT-2026-0388','WhatsApp screenshot','Meghna Agro · 92% match','AI review','ai','FH','F. Hossain','1 day','#intake'),
        ('Unpaid invoices — distributor','INT-2026-0391','Pasted email','Rahim Agro · 88% match','AI review','ai','FH','F. Hossain','3 h','#intake-email'),
        ('Factory licence query','INT-2026-0390','Client portal','Padma Textiles · confirmed','Details to verify','warn','FA','F. Akter','6 h','#intake-verify'),
        ('Wrongful dismissal complaint','INT-2026-0386','Voice note','No match · new client?','Needs client','bad','FH','F. Hossain','2 days','#intake'),
        ('JV term sheet review','INT-2026-0384','Manual','Karnaphuli Shipping · confirmed','Ready to create','ok','TA','T. Ahmed','3 days','#intake-review'),
        ('Possible duplicate — share transfer','INT-2026-0381','WhatsApp screenshot','Meghna Agro · 92% match','Possible duplicate','warn','FH','F. Hossain','5 days','#intake')]]
    tbl = (f'<section class="bg-surface border border-line rounded-lg p-4"><div class="flex flex-wrap items-center gap-2 mb-4"><h2 class="text-base font-bold text-ink mr-auto">Incoming requests</h2>'
           f'{filt("Source",["All sources"] + list(SRC_TONE),"iq-src")}{filt("Captured by",["Anyone","Me","F. Hossain","F. Akter"],"iq-by")}</div>'
           + table([('Request',''),('Source',''),('Client match',''),('Status',''),('Captured by',''),('Age','')], rows, '960px') + '</section>')
    body = (page_head('Intake', 'Every new request waits here until it becomes a matter or is rejected with a reason. Nothing is merged automatically.',
                      btn('New intake','primary','md','plus','#intake-start'))
            + k + note(NO_LINK, 'info', 'link') + pills(['Open · 14','AI review · 4','Needs client · 2','Ready to create · 3','Converted','Rejected']) + tbl)
    return shell('intake-queue', 'Intake', 'Intake &nbsp;/&nbsp; Queue', body)

def filerow(icon, name, meta, status, tone, removable=True):
    rm = (f'<button type="button" aria-label="Remove {E(name)}" data-toast="{E(name)} removed" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-hover">{ic("x","w-4 h-4")}</button>' if removable else '')
    return (f'<li class="flex items-center gap-3 p-3 rounded-md bg-raised"><span class="text-muted">{ic(icon,"w-4 h-4")}</span><span class="flex-1 min-w-0"><span class="block text-sm font-bold text-ink truncate">{E(name)}</span>'
            f'<span class="block text-xs text-muted">{E(meta)}</span></span>{badge(status,tone)}{rm}</li>')

def shot(label):
    """Placeholder thumbnail of an uploaded chat screenshot (sample)."""
    lines = ''.join(f'<span class="block h-2 rounded {w} {c}"></span>' for w, c in [('w-3/4','bg-line-strong'),('w-1/2 ml-auto','bg-ok-bg'),('w-2/3','bg-line-strong'),('w-5/6','bg-line-strong')])
    return (f'<figure class="w-28 shrink-0"><div class="h-44 rounded-md border border-line-strong bg-canvas p-2 flex flex-col gap-2" role="img" aria-label="{E(label)}">{lines}</div>'
            f'<figcaption class="mt-1 text-xs text-muted">{E(label)}</figcaption></figure>')

EMAIL_SAMPLE = ('From: Arif Rahim <arif@rahimagro.example>\nSent: Monday, 30 November 2026 16:42\nTo: Farid Hossain\nSubject: Unpaid invoices from our distributor\n\n'
                'Dear Farid,\n\nOur distributor Sonali Traders has not paid 14 invoices since June (about BDT 1.2 crore). They stopped replying last month. '
                'The distribution agreement and the invoices are attached. Can the firm send a legal notice?\n\nRegards,\nArif Rahim\nRahim Agro Ltd.')

def channel_panel(key, active, body):
    return f'<div data-panel-of="in-channel" data-panel-key="{key}" {"" if key == active else "hidden"} class="flex flex-col gap-4">{body}</div>'

def intake_start():
    chans = [('wa','message','WhatsApp screenshot','Upload screenshots of the chat. AI reads the text.'),('email','inbox','Pasted email','Paste the email text and add its attachments.'),
             ('doc','upload','Document upload','Letters, notices, agreements'),('voice','mic','Voice note','Recorded audio, transcribed and editable'),
             ('portal','phone','Client portal request','Submitted by an authorised client user'),('manual','edit','Manual entry','Typed by a lawyer or operations')]
    ch = ''.join(f'<label class="relative flex items-start gap-3 p-4 rounded-lg border border-line bg-raised cursor-pointer has-[:checked]:border-accent has-[:checked]:bg-accent-subtle">'
                 f'<input type="radio" name="in-channel" value="{k}" data-panel class="mt-1 accent-[var(--accent)]" {"checked" if k=="wa" else ""}><span class="text-accent">{ic(ic_)}</span>'
                 f'<span><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{d}</span></span></label>' for k, ic_, t, d in chans)
    left = card('1. How did the request arrive?', f'<fieldset><legend class="sr-only">Source channel</legend><div class="grid gap-3 sm:grid-cols-2">{ch}</div></fieldset>' +
                f'<div class="mt-4">{note(NO_LINK, "info", "link")}</div>')
    client = field('Client (if known)','',ph='Search existing clients',icon='search',id_='is-client',hint='Leave blank if new. AI suggests a match; you confirm it in the next step.')
    wa = channel_panel('wa', 'wa',
        dropzone('Upload WhatsApp screenshots','PNG or JPG · add every screenshot of the conversation, in order · up to 10', 'is-shots') +
        '<div class="flex gap-3 scroll pb-1">' + shot('Screenshot 1 · 12 Oct 10:58') + shot('Screenshot 2 · 12 Oct 11:01') + '</div>' +
        '<div class="grid gap-4 sm:grid-cols-2">' + field('Sender shown on screenshot','Mahbub Kabir · +880 17XX-XXXXXX',id_='is-wa-from',hint='Read by AI. Correct it if needed.',ai=True) +
        field('Date and time shown','12 Oct 2026, 10:58',id_='is-wa-when',ai=True) + '</div>' +
        '<p class="text-xs font-bold uppercase tracking-wider text-muted">Files the client sent in the chat</p>'
        '<p class="text-xs text-muted -mt-3">Save them from WhatsApp on your phone or computer, then add them here.</p>' + dropzone('Add chat attachments', id_='is-wa-files') +
        '<ul class="flex flex-col gap-2">' + filerow('file','Share transfer deed.pdf','1.2 MB · scanned','Received','neutral') + filerow('file','Memorandum & Articles.pdf','3.4 MB','Received','neutral') + '</ul>')
    em = channel_panel('email', 'wa',
        field('Paste the email *', EMAIL_SAMPLE, kind='textarea', id_='is-email', hint='Include the From, Sent and Subject lines. Paste replies in the same box, newest first.').replace('rows="4"', 'rows="12"') +
        '<div class="p-3 rounded-md bg-raised">' + f'<div class="flex items-center gap-2 mb-2">{badge("Read by AI","ai",False)}<span class="text-xs text-muted">Check these before you continue.</span></div>' +
        dl([('From','Arif Rahim · arif@rahimagro.example'),('Sent','30 Nov 2026, 16:42'),('Subject','Unpaid invoices from our distributor')], '70px') + '</div>' +
        '<p class="text-xs font-bold uppercase tracking-wider text-muted">Email attachments</p><p class="text-xs text-muted -mt-3">Download them from the email first, then add them here.</p>' +
        dropzone('Add email attachments', id_='is-em-files') + '<ul class="flex flex-col gap-2">' + filerow('file','Distribution agreement 2024.pdf','2.0 MB','Received','neutral') + filerow('file','Invoices Jun–Nov.xlsx','180 KB','Received','neutral') + '</ul>')
    doc = channel_panel('doc', 'wa', dropzone(id_='is-docs') + field('What is the request about?','',ph='One or two lines for the reviewer',kind='textarea',id_='is-doc-text'))
    voice = channel_panel('voice', 'wa', dropzone('Upload the voice note','M4A, MP3 or WAV · up to 50 MB','is-voice') + '<ul class="flex flex-col gap-2">' + filerow('mic','Voice note 2:14.m4a','Transcribing…','Processing','ai') + '</ul>')
    portal = channel_panel('portal', 'wa', note('Portal requests arrive in the queue on their own, with the client user and files attached. Open one from the intake queue instead.', 'info', 'phone') +
                           btn('Open intake queue','secondary','md','arrow-r','#intake-queue'))
    manual = channel_panel('manual', 'wa', field('Request *','',ph='Type what the client asked for',kind='textarea',id_='is-manual') + field('How did it arrive?','',kind='select',opts=['Phone call','Meeting','Letter','Other'],id_='is-how'))
    right = card('2. Capture the request', f'<div class="flex flex-col gap-4">{client}{wa}{em}{doc}{voice}{portal}{manual}</div>')
    foot = (f'<div class="flex flex-wrap items-center justify-between gap-3 p-4 rounded-lg bg-surface border border-line"><p class="text-sm text-muted flex-1 min-w-[220px]">AI reads only what you added here to suggest the client, matter type, practice area, urgency and key dates. You review every suggestion next.</p>'
            f'<div class="flex flex-wrap gap-2">{btn("Cancel","secondary","md",None,"#intake-queue")}{btn("Save draft","secondary",toast="Intake saved as draft INT-2026-0388")}{btn("Extract with AI and continue","primary","md","sparkles","#intake",toast="AI extraction finished · 2 screenshots and 2 files read")}</div></div>')
    body = page_head('New matter intake', 'Capture the request and its documents. AI prepares a first draft of the matter; a lawyer confirms it.') + intake_steps(0, 'Add the source') + \
           f'<div class="grid gap-6 xl:grid-cols-2 items-start">{left}{right}</div>' + foot
    return shell('intake-start', 'Intake', IN_CRUMB.replace('INT-2026-0388', 'New intake'), body)

def intake_ai(kind):
    """Step 2 · Review AI extraction. kind: 'wa' (WhatsApp screenshots) or 'email' (pasted email)."""
    wa = kind == 'wa'
    sid, iid = ('intake', 'INT-2026-0388') if wa else ('intake-email', 'INT-2026-0391')
    st = intake_steps(1, 'Confirm what AI extracted')
    dup = note('Possible duplicate: an open intake from the same client arrived on 10 Oct (INT-2026-0381). <button type="button" class="underline font-bold min-h-[24px]" data-dialog="dlg-compare" aria-haspopup="dialog">Compare</button> before continuing. Records are never merged automatically.') if wa else ''
    if wa:
        orig = ('<div class="flex flex-wrap items-center justify-between gap-2 mb-3">' + badge('WhatsApp screenshot','ok') + '<span class="text-xs text-muted">2 images · uploaded by Farid Hossain · 12 Oct, 11:04</span></div>'
                '<div class="flex gap-3 scroll pb-1">' + shot('Screenshot 1 · 12 Oct 10:58') + shot('Screenshot 2 · 12 Oct 11:01') + '</div>'
                f'<div class="mt-2 flex flex-wrap gap-2">{btn("View full size","secondary","sm","eye",dialog="dlg-shot")}{btn("Add screenshot","ghost","sm","plus",dialog="dlg-upload")}</div>'
                f'<div class="mt-5 flex flex-wrap items-center justify-between gap-2"><p class="text-xs font-bold uppercase tracking-wider text-muted">Text read from the screenshots</p>{badge("Read by AI · editable","ai",False)}</div>'
                '<div class="mt-2">' + field('Message text','[12 Oct, 10:58] Mahbub Kabir: Assalamu alaikum. Our company shares were transferred to Mr. Hasan without proper board approval. We have the deed and the Articles. A hearing notice may come soon. Please advise urgently.\n[12 Oct, 11:01] Mahbub Kabir: The managing director was abroad. Only two directors signed.',
                                         kind='textarea',id_='in-ocr',hint='Check names, dates and amounts against the screenshot. Corrections are saved; the screenshot is never changed.').replace('rows="4"','rows="7"') + '</div>'
                + dl([('Sender','Mahbub Kabir · +880 17XX-XXXXXX ' + conf('High')),('Sent','12 Oct 2026, 10:58 ' + conf('Medium'))], '70px'))
        files = [('Share transfer deed.pdf','1.2 MB · scanned · saved from the chat'),('Memorandum & Articles.pdf','3.4 MB · saved from the chat')]
    else:
        orig = ('<div class="flex flex-wrap items-center justify-between gap-2 mb-3">' + badge('Pasted email','info') + '<span class="text-xs text-muted">Pasted by Farid Hossain · 30 Nov, 17:05</span></div>'
                f'<pre class="p-4 rounded-md bg-raised border border-line text-[13px] leading-6 text-ink whitespace-pre-wrap font-sans max-h-72 overflow-y-auto" tabindex="0" aria-label="Pasted email, original text">{E(EMAIL_SAMPLE)}</pre>'
                f'<div class="mt-4 flex flex-wrap items-center justify-between gap-2"><p class="text-xs font-bold uppercase tracking-wider text-muted">Read from the email</p>{badge("Read by AI · editable","ai",False)}</div>'
                '<div class="mt-2 grid gap-4 sm:grid-cols-2">' + field('From','Arif Rahim · arif@rahimagro.example',id_='ie-from') + field('Sent','30 Nov 2026, 16:42',id_='ie-sent') + '</div>'
                '<div class="mt-4">' + field('Subject','Unpaid invoices from our distributor',id_='ie-subj') + '</div>'
                '<p class="mt-3 text-xs text-muted">The pasted text is stored exactly as pasted. Your corrections are saved separately.</p>')
        files = [('Distribution agreement 2024.pdf','2.0 MB · downloaded from the email'),('Invoices Jun–Nov.xlsx','180 KB · downloaded from the email')]
    source = card('Original source', orig + f'<p class="mt-5 mb-2 text-xs font-bold uppercase tracking-wider text-muted">Attachments ({len(files)})</p><ul class="flex flex-col gap-2">' +
                  ''.join(filerow('file', n, m, 'Received', 'neutral', False) for n, m in files) + '</ul>'
                  f'<p class="mt-3 text-xs text-muted">{NO_LINK}</p>')
    summ = ('The client reports that 12,000 shares were transferred to a non-member after the March 2026 board meeting, signed by only two directors while the managing director was abroad. The client wants the transfer cancelled and the register rectified. A hearing notice is expected.'
            if wa else 'The client’s distributor, Sonali Traders, has not paid 14 invoices since June 2026 (about BDT 1.2 crore) and has stopped responding. The client asks the firm to send a legal notice under the distribution agreement.')
    pts = (['Transfer without valid board approval','Articles restrict transfers to non-members','Remedy sought: rectification of the register'] if wa
           else ['14 unpaid invoices, June–November 2026','Distribution agreement 2024 attached','Requested action: legal notice for recovery'])
    aisum = card(None, f'<div class="flex flex-wrap items-center gap-2 mb-3"><span class="text-ai">{ic("sparkles")}</span><h2 class="text-base font-bold text-ink mr-auto">AI-extracted summary</h2>{badge("AI suggested","ai",False)}</div>'
                 f'<p class="text-sm leading-6 text-ink">{summ}</p><p class="mt-3 mb-2 text-xs font-bold uppercase tracking-wider text-muted">Key points</p><ul class="list-disc pl-5 text-sm text-ink flex flex-col gap-1">' + ''.join(f'<li>{x}</li>' for x in pts) + '</ul>')
    lab = lambda f, lvl: f.replace('</label>', ' ' + conf(lvl) + '</label>', 1)
    v = (dict(client='Meghna Agro Industries Ltd. (CL-0412) · 92% match', title='Shareholder dispute — share transfer validity', types=['Litigation','Advisory','Compliance','Transaction'], prac=['Corporate','Banking','Employment','Property'],
              urg=['High','Normal','Low'], forum='High Court Division, Company Bench', opp='Mr. Hasan (transferee)', date='Hearing notice expected', ndocs='2', miss='3') if wa else
         dict(client='Rahim Agro Ltd. (CL-0177) · 88% match', title='Recovery of unpaid invoices — Sonali Traders', types=['Advisory','Litigation','Compliance','Transaction'], prac=['Commercial','Banking','Corporate'],
              urg=['Normal','High','Low'], forum='Not yet — pre-litigation notice', opp='Sonali Traders (distributor)', date='Notice to be sent', ndocs='2', miss='2'))
    details = card('AI-extracted fields', (
        '<div class="flex flex-col gap-4">' + lab(field('Client','',kind='select',opts=[v['client'],'Create a new client'],ai=True,id_=f'{sid}-client'),'High') +
        field('Matter title', v['title'], id_=f'{sid}-title') +
        '<div class="grid gap-4 sm:grid-cols-2">' + lab(field('Matter type','',kind='select',opts=v['types'],ai=True,id_=f'{sid}-type'),'High') +
        lab(field('Practice area','',kind='select',opts=v['prac'],ai=True,id_=f'{sid}-prac'),'High') +
        lab(field('Urgency','',kind='select',opts=v['urg'],ai=True,id_=f'{sid}-urg'),'Medium') +
        lab(field('Court or forum', v['forum'], id_=f'{sid}-forum', ai=True),'Medium') +
        lab(field('Opposing party', v['opp'], id_=f'{sid}-opp', ai=True),'Medium') +
        lab(field('Key date', v['date'], id_=f'{sid}-date', ai=True),'Low') + '</div>' +
        f'<div class="grid grid-cols-2 gap-3"><div class="p-3 rounded-md bg-ok-bg"><p class="text-xs font-bold text-ok">Documents received</p><p class="text-[28px] leading-8 font-bold text-ink tnum">{v["ndocs"]}</p></div><div class="p-3 rounded-md bg-bad-bg"><p class="text-xs font-bold text-bad">Likely missing</p><p class="text-[28px] leading-8 font-bold text-ink tnum">{v["miss"]}</p></div></div>'
        f'<div class="flex flex-wrap justify-between gap-2">{btn("Back","secondary","md","chev-l","#intake-start")}<div class="flex flex-wrap gap-2">{btn("Save draft","secondary",toast="Intake saved as draft")}{btn("Reject intake","danger",dialog="dlg-reject-intake")}{btn("Continue to verify","primary","md","arrow-r","#intake-verify")}</div></div></div>'))
    when = 'received 12 Oct 2026, 10:58 · captured 11:04 by Farid Hossain' if wa else 'email sent 30 Nov 2026, 16:42 · pasted 17:05 by Farid Hossain'
    body = (page_head('Review AI extraction', f'{iid} · {when}. Check each suggested field; you can change any of them.', '') + st + dup +
            f'<div class="grid gap-6 xl:grid-cols-2 items-start"><div class="flex flex-col gap-6">{source}{aisum}</div>{details}</div>')
    return shell(sid, 'Intake', f'<a href="#intake-queue" class="hover:text-ink hover:underline">Intake</a> &nbsp;/&nbsp; {iid}', body)

def intake():
    return intake_ai('wa')

def intake_email():
    return intake_ai('email')

def intake_verify():
    chk = [('Client confirmed','Meghna Agro Industries Ltd.',True),('Matter type confirmed','Litigation',True),('Practice area confirmed','Corporate',True),
           ('Accountable owner chosen','Required before creating',False),('Key details','Opposing party, forum, priority',True),('At least one document linked','2 documents received',True)]
    vlist = '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="flex items-start gap-3"><span class="{"text-ok" if d else "text-bad"}">{ic("check" if d else "alert","w-5 h-5")}</span><span class="flex-1"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{s}</span></span>{badge("Done","ok",False) if d else badge("Required","bad",False)}</li>' for t, s, d in chk) + '</ul>'
    ver = card('Verification checklist', f'<p class="text-xs text-muted mb-3">5 of 6 complete · mandatory fields are set by the firm for litigation.</p>{vlist}')
    det = card('Matter details', '<div class="flex flex-col gap-4">' +
               field('Matter title *','Shareholder dispute — share transfer validity',id_='iv-title') +
               '<div class="grid gap-4 sm:grid-cols-2">' + field('Client *','',kind='select',opts=['Meghna Agro Industries Ltd. (CL-0412)'],id_='iv-client') +
               field('Matter type *','',kind='select',opts=['Litigation','Advisory','Compliance','Transaction'],id_='iv-type') +
               field('Practice area *','',kind='select',opts=['Corporate','Banking','Employment','Property'],id_='iv-prac') +
               field('Priority *','',kind='select',opts=['High','Medium','Low'],id_='iv-prio') +
               field('Opposing party','Mr. Hasan (transferee)',id_='iv-opp') + field('Court or authority','High Court Division, Company Bench',id_='iv-forum') +
               field('Key date','',ph='DD MMM YYYY',id_='iv-date',hint='Add when the hearing notice arrives.') +
               field('Confidentiality *','',kind='select',opts=['Confidential','Standard','Restricted (ethical wall)'],id_='iv-conf') + '</div>' +
               field('Internal notes','Client wants the transfer cancelled and the register rectified. Managing director was abroad on the board date.',kind='textarea',id_='iv-notes',hint='Internal only. Never shown to the client.') +
               '<div class="flex flex-col gap-1.5"><span class="text-xs font-bold text-muted">Issue tags</span><div class="flex flex-wrap gap-2">' + ''.join(badge(t,'neutral',False) for t in ['Share transfer','Board authority','Rectification']) +
               btn('Add tag','ghost','sm','plus',dialog='dlg-tag') + '</div></div></div>')
    law = '<ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-raised">{person(a,n,r)}<span class="flex-1 min-w-[160px] text-xs text-muted">{w}</span>'
        f'<label class="inline-flex items-center gap-2 text-sm font-bold text-ink min-h-[44px]"><input type="radio" name="iv-owner" {"checked" if i==0 else ""} class="accent-[var(--accent)]">Make owner</label></li>'
        for i, (a, n, r, w) in enumerate([('NJ','Nusrat Jahan','Senior Counsel · Corporate','Company Bench experience · capacity 112%'),('MK','Mehnaz Karim','Associate · Corporate','Knows the client · capacity 71%'),('TA','Tanvir Ahmed','Counsel · Commercial','Capacity 86%')])) + '</ul>'
    sug = card('Accountable owner', f'<div class="flex items-center gap-2 mb-3">{badge("AI suggested","ai",False)}<span class="text-xs text-muted">Management confirms. AI never assigns on its own.</span></div>{law}'
               f'<div class="mt-3">{btn("Compare capacity","ghost","sm","arrow-r","#team")}</div>')
    snap = card('Source snapshot', dl([('Channel', badge('WhatsApp screenshot','ok',False)),('From','+880 17XX-XXXXXX (as shown)'),('Received','12 Oct 2026, 10:58'),('Captured by','Farid Hossain'),('Files','2 screenshots · 2 documents')]) +
                f'<div class="mt-3">{btn("View original","secondary","sm","eye","#intake")}</div>')
    foot = f'<div class="flex flex-wrap justify-between gap-2">{btn("Back","secondary","md","chev-l","#intake")}<div class="flex flex-wrap gap-2">{btn("Save draft","secondary",toast="Intake saved as draft")}{btn("Continue to readiness review","primary","md","arrow-r","#intake-review")}</div></div>'
    body = (page_head('Complete details and verify', 'Fill in what the firm needs before a matter can exist. Fields marked * are mandatory for litigation.') + intake_steps(2, 'Mandatory fields') +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{det}{sug}</div><div class="flex flex-col gap-6">{ver}{snap}</div></div>' + foot)
    return shell('intake-verify', 'Intake', IN_CRUMB, body)

def ring(p, label='Ready'):
    c = 'text-ok' if p >= 70 else 'text-warn' if p >= 50 else 'text-bad'
    return (f'<div class="relative w-36 h-36 shrink-0" role="meter" aria-valuenow="{p}" aria-valuemin="0" aria-valuemax="100" aria-label="Readiness {p} percent">'
            f'<svg viewBox="0 0 36 36" class="w-36 h-36 -rotate-90" aria-hidden="true"><circle cx="18" cy="18" r="15.9" fill="none" stroke="var(--raised)" stroke-width="3"/>'
            f'<circle cx="18" cy="18" r="15.9" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-dasharray="{p} 100" class="{c}"/></svg>'
            f'<span class="absolute inset-0 flex flex-col items-center justify-center"><span class="font-serif text-[34px] leading-9 font-semibold text-ink tnum">{p}%</span><span class="text-xs text-muted">{label}</span></span></div>')

def intake_review():
    over = ('<section class="bg-surface border border-line rounded-lg p-6 flex flex-wrap items-center gap-6">' + ring(72) +
            '<div class="flex-1 min-w-[220px]"><h2 class="text-base font-bold text-ink">Almost ready</h2><p class="mt-1 text-sm text-muted">Mandatory fields are complete. Three supporting documents are still missing; you can create the matter now and request them from the client.</p>'
            '<div class="mt-4 grid grid-cols-3 gap-3 max-w-sm">' + ''.join(f'<div class="p-3 rounded-md {bg}"><p class="text-[28px] leading-8 font-bold text-ink tnum">{v}</p><p class="text-xs {fg} font-bold">{l}</p></div>' for v, l, bg, fg in [('8','Received','bg-ok-bg','text-ok'),('3','Missing','bg-warn-bg','text-warn'),('11','Required','bg-raised','text-muted')]) +
            '</div><p class="mt-3 text-xs text-muted">Readiness is operational completeness, not a likelihood of success.</p></div></section>')
    ev_ = card('Required evidence checklist', '<ul class="flex flex-col gap-3">' + ''.join(checkrow(t, s, d, badge('Received','neutral',False) if d else badge('Missing','bad',False)) for t, s, d in [
        ('Certificate of incorporation','Received 12 Oct',True),('Memorandum & Articles','Received 12 Oct',True),('Share transfer deed','Received 12 Oct · execution date unclear',True),
        ('Signed board resolution (March 2026)','Client to provide',False),('Register of members extract','Client to provide',False),('Trade licence 2025','Client to provide',False)]) + '</ul>')
    issues = card('Possible legal issues', f'<div class="flex items-center gap-2 mb-3">{badge("AI suggested · draft","ai",False)}</div><ul class="flex flex-col gap-3">' + ''.join(
        f'<li class="p-3 rounded-md bg-raised"><div class="flex items-center gap-2"><span class="text-sm font-bold text-ink flex-1">{t}</span>{badge(r,tn,False)}</div><p class="mt-1 text-xs text-muted">{d}</p></li>' for t, d, r, tn in [
        ('Validity of the share transfer','Articles require board consent for non-members.','High','bad'),('Board authority and quorum','Only two directors signed.','Medium','warn'),('Limitation and urgency','Hearing notice expected soon.','Medium','warn')]) + '</ul>')
    acts = card('Actions', '<div class="flex flex-col gap-2">' + btn('Request missing documents','secondary','md','message',dialog='dlg-request',extra='w-full justify-start') +
                btn('Run AI assessment after creating','secondary','md','sparkles',toast='AI assessment will start when the matter is created',extra='w-full justify-start') +
                btn('Assign team later','secondary','md','user',toast='Owner stays Nusrat Jahan · team can be added later',extra='w-full justify-start') +
                btn('Create matter','primary','md','check','#intake-created',toast='Matter MTR-2026-0142 created',extra='w-full') + '</div>'
                '<p class="mt-3 text-xs text-muted">Creating the matter keeps the original intake, files and AI versions for audit.</p>')
    summ = card('Summary', dl([('Client','Meghna Agro Industries Ltd.'),('Title','Shareholder dispute — share transfer validity'),('Type','Litigation · Corporate'),('Priority',badge('High','bad')),('Owner','Nusrat Jahan'),('Confidentiality',badge('Confidential','accent')),('Forum','High Court Division, Company Bench')], '120px') +
                f'<div class="mt-3">{btn("Edit details","ghost","sm","edit","#intake-verify")}</div>')
    body = (page_head('Readiness review and create', 'Check completeness one last time. You can still go back to any step.') + intake_steps(3, 'Final check') +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{over}{ev_}{issues}</div><div class="flex flex-col gap-6">{acts}{summ}</div></div>' +
            f'<div class="flex flex-wrap justify-between gap-2">{btn("Back","secondary","md","chev-l","#intake-verify")}{btn("Reject intake","danger",dialog="dlg-reject-intake")}</div>')
    return shell('intake-review', 'Intake', IN_CRUMB, body)

def intake_created():
    ok = (f'<section class="flex flex-wrap items-center gap-4 p-5 rounded-lg bg-ok-bg border border-ok" role="status"><span class="w-12 h-12 rounded-full bg-ok text-canvas inline-flex items-center justify-center">{ic("check","w-6 h-6")}</span>'
          '<div class="flex-1 min-w-[220px]"><p class="text-base font-bold text-ink">Matter MTR-2026-0142 created</p><p class="text-sm text-muted">Status set to Intake → Assessment. The intake, files and AI draft are linked as the source.</p></div>'
          f'{btn("Open matter workspace","primary","md","arrow-r","#matter")}</section>')
    ov = card('Matter overview', f'<div class="flex flex-wrap gap-6">' + ''.join(f'<div><p class="text-xs text-muted">{k}</p><p class="text-sm font-bold text-ink">{v}</p></div>' for k, v in [
        ('Client','Meghna Agro Industries Ltd.'),('Matter ID','MTR-2026-0142'),('Practice area','Corporate'),('Priority','High'),('Owner','Nusrat Jahan'),('Created by','Farid Hossain · today')]) + '</div>')
    nxt = '<div class="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">' + linkcard('users','Assign team','Confirm the recommended team and roles.','#team-assign') + \
          linkcard('briefcase','Open matter workspace','Tasks, documents, hearings and activity.','#matter') + linkcard('calendar','Schedule hearing or key date','Adds preparation tasks and reminders.',dialog='dlg-event') + \
          linkcard('upload','Upload more documents','Added to Documents & evidence as Internal.',dialog='dlg-upload') + linkcard('message','Send client acknowledgement','Drafted for lawyer approval before sending.','#matter-updates') + \
          linkcard('sparkles','Run AI assessment','Summary, references, missing items. Draft only.','#ai-start') + '</div>'
    act_ = card('Recent activity', timeline([('Matter created from INT-2026-0388','Today 10:30 · Farid Hossain','bg-ok'),('Initial documents linked (2)','Today 10:28','bg-accent'),('Fields extracted by AI and confirmed','Today 10:27 · Farid Hossain','bg-ai'),('Intake captured from 2 WhatsApp screenshots','12 Oct 11:04 · Farid Hossain','bg-line-strong')]), 'Full activity', '#matter-activity')
    cl = card('Client', person('MK','Mahbub Kabir','Managing Director · portal admin') + '<p class="mt-3 text-[13px] text-muted">Prefers WhatsApp for quick updates, email for documents.</p>', 'Open Client 360°', '#client')
    body = ok + page_head('What would you like to do next?', 'Common next steps for a new litigation matter.') + ov + nxt + f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2">{act_}</div>{cl}</div>'
    return shell('intake-created', 'Intake', IN_CRUMB.replace('INT-2026-0388', 'Matter created'), body)

# ---------------- Matters board ----------------
def matters_board():
    cols = [('Intake','neutral',[('Distribution agreement','Rahim Agro',None,'Low')]),('Assessment','neutral',[('Employment termination claim','Rupsha Foods',None,'High')]),
            ('Preparation','info',[('Shareholder dispute','Meghna Agro','NJ','High'),('Recovery of dues','Delta Technologies','RH','Medium')]),
            ('Awaiting client','warn',[('Loan recovery suit','Padma Textiles','RH','High')]),('Hearing scheduled','accent',[('Land title rectification','Jamuna Holdings','NJ','Medium')]),
            ('Active','ok',[('JV agreement review','Karnaphuli Shipping','TA','Medium'),('Tax appeal — VAT','BRB Cables','RH','Medium'),('Trade licence and RJSC','Delta Technologies','FA','Low')])]
    pr = {'High':'bad','Medium':'warn','Low':'neutral'}
    html = ''.join(f'<section class="flex flex-col gap-3 min-w-[230px] flex-1 bg-surface border border-line rounded-lg p-3" aria-label="{c}, {len(it)} matters"><div class="flex items-center gap-2 px-1">{badge(c,tn)}<span class="text-xs text-muted tnum ml-auto">{len(it)}</span></div>' +
                   ''.join(f'<a href="#matter" class="block p-3 rounded-md bg-raised border border-line hover:border-line-strong"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{cl}</span>'
                           f'<span class="mt-2 flex items-center gap-2">{avatar(a) if a else badge("Unassigned","bad")}{badge(p, pr[p], False)}</span></a>' for t, cl, a, p in it) + '</section>' for c, tn, it in cols)
    body = (page_head('Matters', 'Board view by stage. Moving a matter between stages asks for a reason and follows the firm’s allowed transitions.',
                      btn('List view','secondary','md','menu','#matters') + btn('New matter','primary','md','plus','#intake-start')) +
            f'<div class="flex flex-wrap gap-2">{filt("Group by",["Group by: Stage","Group by: Lead","Group by: Practice area"],"mb-group")}{filt("Lead lawyer",["Lead: Anyone","N. Jahan","R. Hasan"],"mb-lead")}</div>'
            f'<div class="scroll pb-2"><div class="flex gap-4" style="min-width:1440px">{html}</div></div>')
    return shell('matters-board', 'Matters', '<a href="#matters" class="hover:text-ink hover:underline">Matters</a> &nbsp;/&nbsp; Board', body)

# ---------------- Matter workspace tabs ----------------
def kpis4(items, href):
    return '<div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(160px,1fr))]">' + ''.join(kpi(*x, href=href) for x in items) + '</div>'

def matter_tasks():
    pr = {'High':'bad','Medium':'warn','Low':'neutral'}
    rows = [[f'<input type="checkbox" {"checked" if s=="Completed" else ""} class="w-4 h-4 accent-[var(--accent)]" aria-label="Complete: {t}" data-toast="Task status updated">', t2(t, d), badge(p, pr[p]), person(a, n), f'<span class="tnum whitespace-nowrap">{due}</span>', badge(s, st), E(dep), cs]
            for t, d, p, a, n, due, s, st, dep, cs in [
        ('Draft written statement','Uses AI brief v3','High','MK','M. Karim','02 Dec','In progress','info','—','No'),
        ('Review share transfer deed','Check execution date','High','NJ','N. Jahan','30 Nov','Under review','ai','—','No'),
        ('Obtain register of members extract','From RJSC','High','FH','F. Hossain','28 Nov','Overdue','bad','—','No'),
        ('Collect signed board resolution','Client action','Medium','MK','Client','03 Dec','Awaiting client','warn','—','Yes'),
        ('Prepare hearing bundle','Index and pagination','Medium','LS','L. Sultana','06 Dec','Blocked','bad','Board resolution','No'),
        ('File vakalatnama','Company Bench','Low','FH','F. Hossain','20 Nov','Completed','ok','—','No')]]
    tbl = (f'<section class="bg-surface border border-line rounded-lg p-4"><div class="flex flex-wrap items-center gap-2 mb-4"><h2 class="text-base font-bold text-ink mr-auto">Task list</h2>'
           f'{filt("Owner",["All owners","Me","M. Karim","N. Jahan","F. Hossain"],"mt-owner")}{filt("Status",["All statuses","Open","Overdue","Awaiting client","Completed"],"mt-status")}{btn("Add task","primary","sm","plus",dialog="dlg-task")}</div>'
           + table([('','w-10'),('Task',''),('Priority',''),('Owner',''),('Due',''),('Status',''),('Depends on',''),('Client sees','')], rows, '980px') + '</section>')
    prep = card('Hearing preparation · 08 Dec', '<ul class="flex flex-col gap-3">' + ''.join(checkrow(t, s, d) for t, s, d in [
        ('Statement of claim filed','Done 20 Nov',True),('Written arguments draft','In progress',False),('Case law compilation','Done 25 Nov',True),('Witness statement (client)','Awaiting client',False),
        ('Document bundle and index','Blocked by board resolution',False),('Court fees and filing confirmation','Done 21 Nov',True),('Brief counsel','Done 26 Nov',True)]) + '</ul>', 'Open hearings', '#matter-hearings')
    body = kpis4([('gold','Total tasks','12','2 new this week','check'),('blue','In progress','7','58% of open','refresh'),('green','Completed','3','25% this month','check'),('red','Overdue','2','Needs attention','alert')], '#matter-tasks') + \
           f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2">{tbl}</div>{prep}</div>'
    return matter_shell('matter-tasks', 1, 'Tasks', body)

def matter_docs():
    f_ = lambda i, n: f'<span class="inline-flex items-center gap-2 font-medium text-ink">{ic(i,"w-4 h-4")}{n}</span>'
    rows = [[f_(i, n), E(ty), v, badge(s, st), badge(vi, vt), person(a, u), f'<button type="button" aria-label="Actions for {n}" data-dialog="dlg-docact" aria-haspopup="dialog" class="w-10 h-10 inline-flex items-center justify-center rounded-md text-muted hover:bg-raised">{ic("more","w-4 h-4")}</button>']
            for i, n, ty, v, s, st, vi, vt, a, u in [
        ('file','Share transfer deed.pdf','Evidence','v2','Received','neutral','Internal','neutral','FH','F. Hossain'),
        ('file','Memorandum & Articles.pdf','Constitutional','v1','Verified','ok','Client visible','info','MK','M. Kabir (client)'),
        ('file','Legal opinion draft.docx','Opinion','v3','Under review','ai','Internal','neutral','NJ','N. Jahan'),
        ('lock','Witness statement.pdf','Witness statement','v1','Verified','ok','Restricted','bad','NJ','N. Jahan'),
        ('file','Hearing notice.pdf','Court document','v1','Verified','ok','Client visible','info','FH','F. Hossain'),
        ('file','Board_resolution_signed.pdf','Board resolution','v1','Received','neutral','Client visible','info','MK','M. Kabir (client)')]]
    tbl = (f'<section class="bg-surface border border-line rounded-lg p-4"><div class="flex flex-wrap items-center gap-2 mb-4"><h2 class="text-base font-bold text-ink mr-auto">Documents and evidence</h2>'
           f'{filt("Type",["All types","Evidence","Court document","Opinion","Witness statement"],"md-type")}{filt("Visibility",["All visibility","Internal","Client visible","Restricted"],"md-vis")}{btn("Upload","primary","sm","upload",dialog="dlg-upload")}</div>'
           + table([('Document',''),('Type',''),('Ver.',''),('Status',''),('Visibility',''),('Uploaded by',''),('','w-12')], rows, '960px') + '</section>')
    req = card('Requested from client', '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="flex items-center gap-3"><span class="flex-1"><span class="block text-sm text-ink">{t}</span><span class="block text-xs text-muted">{d}</span></span>{badge(s, tn)}</li>' for t, d, s, tn in [
        ('Signed board resolution','Requested 26 Nov · due 03 Dec','Viewed','info'),('Register of members extract','Requested 26 Nov · due 03 Dec','Overdue','bad'),('Trade licence 2025','Requested 28 Nov','Sent','info')]) + '</ul>', 'New request', dialog='dlg-request')
    miss = card('Missing items', f'<div class="mb-3">{badge("AI suggested","ai",False)}</div><ul class="flex flex-col gap-2.5">' + ''.join(f'<li class="flex items-center gap-3"><span class="flex-1 text-sm text-ink">{t}</span>{badge(p, tn, False)}</li>' for t, p, tn in [
        ('Board minutes, March 2026','High','bad'),('Share certificates','Medium','warn'),('Director attendance record','Medium','warn')]) + f'</ul><div class="mt-3">{btn("Add to client request","secondary","sm","plus",dialog="dlg-request")}</div>')
    body = kpis4([('gold','Total documents','18','3 this week','file'),('green','Verified','11','61%','check'),('sky','Under review','3','By 2 reviewers','eye'),('red','Missing','3','From AI checklist','alert')], '#matter-docs') + \
           f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2">{tbl}</div><div class="flex flex-col gap-6">{req}{miss}</div></div>' + \
           '<p class="text-xs text-muted">Client uploads stay “Received” until someone at the firm verifies them. Sharing and downloads are recorded in the audit trail.</p>'
    return matter_shell('matter-docs', 2, 'Documents', body)

def matter_hearings():
    up = ''.join(f'<li class="flex flex-wrap gap-4 p-4 rounded-lg bg-raised border {"border-accent" if i==0 else "border-line"}"><span class="flex flex-col items-center justify-center w-[56px] h-[60px] rounded-md bg-accent-subtle shrink-0"><span class="text-xs font-bold text-accent-text">{m}</span><span class="font-serif text-xl font-semibold text-ink leading-6">{d}</span></span>'
                 f'<span class="flex-1 min-w-[200px]"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{w}</span><span class="mt-2 inline-flex flex-wrap gap-2">{badge(p, pt)}{badge(kind,"accent",False)}</span></span>'
                 f'<span class="flex flex-wrap gap-2 items-start">{btn("Hearing brief","secondary","sm","sparkles","#ai")}{btn("Reschedule","secondary","sm","calendar",dialog="dlg-reschedule")}{btn("Record outcome","primary","sm","edit",dialog="dlg-outcome")}</span></li>'
                 for i, (m, d, t, w, p, pt, kind) in enumerate([('DEC','08','Hearing — interim relief','10:30 · High Court Division, Company Bench · Court 12','Preparation 4 of 7','warn','Hearing'),
                                                                ('JAN','14','Mention — directions','10:00 · Company Bench','Not started','neutral','Mention')]))
    past = card('Past hearings', table([('Date',''),('Type',''),('Outcome',''),('Next step','')], [
        ['<span class="tnum">20 Nov 2026</span>', 'Filing', badge('Completed','ok'), 'Notice served on respondents'], ['<span class="tnum">05 Nov 2026</span>', 'Mention', badge('Adjourned','neutral'), 'Fixed for 08 Dec']], '560px'))
    court = card('Court information', dl([('Court','High Court Division, Company Bench'),('Case no.','Company Matter 214 of 2026'),('Bench','Justice (sample)'),('Counsel','Nusrat Jahan'),('Client notified',badge('Yes · via portal','ok',False))], '120px'))
    body = (f'<div class="flex flex-wrap justify-end gap-2">{btn("Add hearing or deadline","primary","md","plus",dialog="dlg-event")}</div>' +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">' + card('Upcoming hearings', f'<ul class="flex flex-col gap-3">{up}</ul>') + past + '</div><div class="flex flex-col gap-6">' + court +
            card('Rescheduling', '<p class="text-sm text-muted">Rescheduling a hearing moves its preparation tasks, updates reminders and notifies the team. The client is told only after a lawyer approves the update.</p>') + '</div></div>')
    return matter_shell('matter-hearings', 3, 'Hearings', body)

def matter_team():
    cur = '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-raised">{person(a, n, r)}<span class="ml-auto flex items-center gap-2">{badge(ro, tn, False)}{btn("Change","ghost","sm",dialog="dlg-reassign")}</span></li>'
          for a, n, r, ro, tn in [('NJ','Nusrat Jahan','Senior Counsel · since 12 Oct','Lead · accountable','accent'),('MK','Mehnaz Karim','Associate · since 14 Oct','Drafting','info'),('LS','Labiba Sultana','Researcher · since 20 Nov','Research','neutral'),('FH','Farid Hossain','Legal operations','Coordinator','neutral')]) + '</ul>'
    hist = card('Involvement history', table([('Person',''),('Role',''),('Period',''),('Reason','')], [
        [t1('Nusrat Jahan'), 'Lead', '12 Oct – now', 'Corporate litigation, Company Bench'], [t1('Mehnaz Karim'), 'Associate', '14 Oct – now', 'Drafting support'],
        [t1('Rafiq Hasan'), 'Lead (interim)', '12 – 13 Oct', 'Covered until assignment confirmed'], [t1('Labiba Sultana'), 'Researcher', '20 Nov – now', 'Precedent research']], '620px'))
    acc = card('Access list', '<p class="text-sm text-muted mb-3">This matter is Confidential. Only the people below and management can open it. Restricted documents need their own access.</p>' +
               '<div class="flex flex-wrap gap-2">' + ''.join(badge(x, 'neutral', False) for x in ['Matter team (4)','Management','Sadia Rahman · relationship partner']) + '</div>' +
               f'<div class="mt-3">{btn("Edit access","secondary","sm","key",dialog="dlg-access-edit")}</div>')
    body = (f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">' +
            card('Current team', cur + f'<div class="mt-4 flex flex-wrap gap-2">{btn("Add member","secondary","sm","plus","#team-assign")}{btn("Check capacity","ghost","sm","arrow-r","#team")}</div>') + hist +
            '</div><div class="flex flex-col gap-6">' + acc + card('Client contacts', person('MK','Mahbub Kabir','Managing Director · primary') + '<p class="mt-3 text-xs text-muted">Sees this matter in the client portal.</p>', 'Open Client 360°', '#client') + '</div></div>')
    return matter_shell('matter-team', 5, 'Team', body)

def matter_notes():
    notes = '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="p-4 rounded-md bg-raised flex gap-3">{avatar(a)}<div class="flex-1"><div class="flex flex-wrap items-center gap-2 mb-1"><span class="text-sm font-bold text-ink">{n}</span><span class="text-xs text-muted mr-auto">{w}</span>{badge(sc, tn, False)}</div><p class="text-sm text-muted leading-6">{t}</p>{x}</div></li>'
            for a, n, w, sc, tn, t, x in [
        ('RK','Rahman Kabir','Today 09:12','Partner only','accent','Lack of a valid board approval is our strongest point. Keep settlement open but do not signal it before the hearing.',''),
        ('NJ','Nusrat Jahan','Yesterday','Matter team','neutral','Client updated the share transfer deed copy. Execution date still unclear; ask for the stamp duty receipt.',''),
        ('AI','AI assistant','Yesterday','Matter team','neutral','Consider the appellate judgment on minority shareholder protection (2024) to strengthen the rectification ground.',
         f'<div class="mt-2 flex flex-wrap items-center gap-2">{badge("AI suggestion · verify before use","ai",False)}{btn("Use in draft","ghost","sm",toast="Added to written arguments draft as unverified")}</div>')]) + '</ul>'
    form = card('Add internal note', '<div class="flex flex-col gap-4">' + field('Note','',ph='Write a note for the matter team…',kind='textarea',id_='mn-note') +
                field('Who can see this','',kind='select',opts=['Matter team','Partner only','Lead and partners','Me only'],id_='mn-scope',hint='Internal notes are never shown to the client.') +
                f'<div class="flex justify-end">{btn("Save note","primary","md","check",toast="Note saved · visible to the matter team")}</div></div>')
    body = note('Internal notes are separate from client updates and never appear in the client portal.', 'info', 'lock') + \
           f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-4">{pills(["All notes · 9","Partner only · 2","Matter team · 6","AI suggestions · 1"])}{notes}</div>{form}</div>'
    return matter_shell('matter-notes', 6, 'Internal notes', body)

def matter_updates():
    appr = (f'<section class="bg-surface border border-accent rounded-lg p-5 flex flex-col gap-4"><div class="flex flex-wrap items-center gap-2"><h2 class="text-base font-bold text-ink mr-auto">Waiting for your approval</h2>{badge("Draft · needs lawyer approval","warn")}{badge("AI-assisted","ai",False)}</div>'
            + field('Client update — hearing preparation','Dear Mr. Kabir,\n\nThe hearing is fixed for 8 December at 10:30 at the High Court Division, Company Bench. To prepare, please upload the signed board resolution and the register of members extract by 3 December in your portal.\n\nKind regards,\nNusrat Jahan',kind='textarea',id_='mu-draft')
            + '<div class="grid gap-4 sm:grid-cols-3">' + field('Send to','',kind='select',opts=['Mahbub Kabir (portal + email)','All client portal users on this matter'],id_='mu-to') +
            field('Channel','',kind='select',opts=['Portal and email','Portal only'],id_='mu-ch',hint='The platform does not send WhatsApp messages.') +
            field('Visibility','',kind='select',opts=['Client visible'],id_='mu-vis') + '</div>'
            f'<div class="flex flex-wrap items-center gap-2"><p class="flex-1 min-w-[220px] text-xs text-muted">Drafted by Mehnaz Karim from AI assessment v3. Only an authorised lawyer can approve. The approved text is stored separately from the AI version.</p>'
            f'{btn("Request changes","secondary",dialog="dlg-changes")}{btn("Approve and send","primary","md","check",toast="Update approved by Nusrat Jahan and sent · client will see it in the portal")}</div></section>')
    sent = card('Sent updates', '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-raised"><span class="flex-1 min-w-[200px]"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></span>{badge("Client visible","info",False)}{badge(s, tn)}</li>' for t, w, s, tn in [
        ('Hearing date confirmed: 8 December','25 Nov · approved by N. Jahan · portal + email','Viewed','info'),('Initial review complete','26 Nov · approved by N. Jahan','Responded','ai'),('Request: signed board resolution','26 Nov · client action, due 03 Dec','Overdue','bad')]) + '</ul>')
    pend = card('Client actions', '<ul class="flex flex-col gap-3">' + ''.join(f'<li class="flex items-center gap-3"><span class="flex-1 text-sm text-ink">{t}</span>{badge(s, tn)}</li>' for t, s, tn in [('Upload signed board resolution','Viewed','info'),('Upload register of members extract','Overdue','bad'),('Confirm hearing attendance','Completed','ok')]) +
                f'</ul><div class="mt-3 flex flex-wrap gap-2">{btn("Send reminder","secondary","sm","bell",toast="Reminder sent to Mahbub Kabir")}{btn("New request","secondary","sm","plus",dialog="dlg-request")}</div>')
    prefs = card('Client communication preferences', dl([('Primary','Portal + email'),('WhatsApp','Not connected · log any chat as an interaction'),('Language','English'),('Quiet hours','After 20:00')], '100px'))
    body = (f'<div class="flex flex-wrap justify-end gap-2">{btn("Draft with AI","secondary","md","sparkles","#ai")}{btn("New client update","primary","md","plus",dialog="dlg-update")}</div>' +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{appr}{sent}</div><div class="flex flex-col gap-6">{pend}{prefs}</div></div>')
    return matter_shell('matter-updates', 7, 'Client updates', body)

def matter_activity():
    items = [('Status changed Assessment → Preparation','26 Nov 16:02 · Nusrat Jahan · reason: assessment complete','bg-accent','Status'),
             ('AI assessment v3 approved','Today 09:40 · Nusrat Jahan · model and version recorded','bg-ai','AI'),
             ('Document verified: Memorandum & Articles.pdf','24 Nov 11:15 · Farhana Akter','bg-ok','Documents'),
             ('Visibility changed to Client visible: Memorandum & Articles.pdf','24 Nov 11:16 · Farhana Akter','bg-info','Documents'),
             ('Client viewed request: board resolution','Yesterday 18:12 · Mahbub Kabir (client)','bg-warn','Client'),
             ('Labiba Sultana added as Researcher','20 Nov 10:01 · Rahman Kabir · reason: precedent research','bg-accent','Team'),
             ('Hearing added: 08 Dec, Company Bench','25 Nov 09:30 · Farid Hossain','bg-accent','Status'),
             ('Matter created from intake INT-2026-0388','12 Oct 11:30 · Farid Hossain','bg-line-strong','Status')]
    rows = [[f'<span class="inline-flex items-center gap-2"><span class="w-2 h-2 rounded-full {c}" aria-hidden="true"></span><span class="text-ink">{t}</span></span>', badge(k, 'neutral', False), f'<span class="whitespace-nowrap">{w}</span>'] for t, w, c, k in items]
    body = (f'<div class="flex flex-wrap items-center gap-2">{pills(["All","Status","Documents","Team","AI","Client"])}<span class="ml-auto flex gap-2">{filt("Actor",["Anyone","Nusrat Jahan","Farid Hossain","Client"],"ma-actor")}{btn("Export","secondary","sm","download",dialog="dlg-export")}</span></div>' +
            card(None, table([('Event',''),('Type',''),('Who and when','')], rows, '860px'), pad='p-4') +
            '<p class="text-xs text-muted">The activity log is append-only. Nobody can edit or delete entries; corrections are added as new events.</p>')
    return matter_shell('matter-activity', 8, 'Activity', body)

def matter_close():
    body = (page_head('Close or archive matter', 'Shareholder dispute — share transfer validity · MTR-2026-0142. Matters are never deleted; closing keeps everything for audit and knowledge.') +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">' +
            card('Outcome', '<div class="grid gap-4 sm:grid-cols-2">' + field('Outcome *','',kind='select',opts=['Choose…','Won','Settled','Lost','Withdrawn','Advice delivered'],id_='mc-out') +
                 field('Closure reason *','',kind='select',opts=['Choose…','Matter concluded','Client instruction','Transferred out','Duplicate'],id_='mc-reason') + '</div>' +
                 '<div class="mt-4">' + field('Outcome summary','',ph='What happened and what the client should know',kind='textarea',id_='mc-sum') + '</div>') +
            card('Final documents', '<ul class="flex flex-col gap-3">' + ''.join(checkrow(t, s, d) for t, s, d in [('Final order or judgment uploaded','Required',False),('Closing letter to client approved','Goes through client update approval',False),('All tasks completed or cancelled','2 open tasks',False)]) + '</ul>') +
            '</div><div class="flex flex-col gap-6">' +
            card('Knowledge', '<ul class="flex flex-col gap-3">' + checkrow('Submit to knowledge library','Reviewed before others can search it',True) + '</ul><div class="mt-3 flex flex-wrap gap-2">' + ''.join(badge(t,'neutral',False) for t in ['Share transfer','Rectification','Company Bench']) + '</div>') +
            card('After closing', '<p class="text-sm text-muted">Status becomes Closed. The client sees the outcome only after you approve the closing update. You can reopen with a reason.</p>' +
                 f'<div class="mt-4 flex flex-col gap-2">{btn("Close matter","primary","md","check","#matter",toast="Matter closed · outcome recorded",extra="w-full")}{btn("Archive without outcome","secondary","md",None,"#matters",toast="Matter archived",extra="w-full")}{btn("Cancel","ghost","md",None,"#matter",extra="w-full")}</div>') + '</div></div>')
    return shell('matter-close', 'Matters', '<a href="#matters" class="hover:text-ink hover:underline">Matters</a> &nbsp;/&nbsp; <a href="#matter" class="hover:text-ink hover:underline">MTR-2026-0142</a> &nbsp;/&nbsp; Close', body)

# ---------------- AI start ----------------
def ai_start():
    srcs = '<ul class="flex flex-col gap-3">' + ''.join(checkrow(n, s, True) for n, s in [('WhatsApp screenshots (2), 12 Oct','Intake source · text read by AI and checked'),('Share transfer deed.pdf, v2','Evidence · Received'),('Memorandum & Articles.pdf','Verified'),('Voice note transcript','Edited by Farid Hossain')]) + \
           f'<li class="flex items-start gap-3 opacity-70"><span class="text-muted mt-0.5">{ic("lock","w-4 h-4")}</span><span class="text-sm text-muted">1 restricted document is excluded because you are not on its access list.</span></li></ul>'
    pick = card('1. Choose a matter and what to prepare', '<div class="grid gap-4 sm:grid-cols-2">' +
                field('Matter','',kind='select',opts=['MTR-2026-0142 · Shareholder dispute — Meghna Agro','MTR-2026-0157 · Loan recovery — Padma Textiles','MTR-2026-0163 · Employment claim — Rupsha Foods'],id_='as-matter') +
                field('What do you need?','',kind='select',opts=['Full assessment (summary, references, missing items, risks)','Matter summary only','Missing documents checklist','Hearing brief','Client information request'],id_='as-kind') + '</div>' +
                '<div class="mt-4">' + field('Instructions (optional)','',ph='e.g. Focus on board authority and rectification',kind='textarea',id_='as-instr') + '</div>')
    src = card('2. Sources AI may read', srcs + '<p class="mt-3 text-xs text-muted">AI reads only documents you are allowed to open. Client data is not used to train models.</p>')
    run = (f'<div class="flex flex-wrap items-center justify-end gap-2">{btn("Cancel","secondary","md",None,"#matter")}{btn("Generate assessment","primary","md","sparkles","#ai",toast="Assessment v3 ready · draft, needs lawyer review")}</div>')
    jobs = card('Recent AI jobs', '<div class="flex flex-col gap-3">' + state_working('Generating hearing brief · Padma Textiles', 'Started 1 min ago by Rafiq Hasan. You can keep working; we will notify you.') +
                ''.join(f'<a href="{h}" class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-raised hover:bg-hover"><span class="flex-1 min-w-[200px]"><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></span>{badge(s, tn)}</a>' for t, w, s, tn, h in [
                    ('Assessment v3 · Shareholder dispute','Today 09:12 · Nusrat Jahan','Approved','ok','#ai'),('Assessment v2 · Shareholder dispute','25 Nov · superseded','Superseded','neutral','#ai'),('Missing checklist · Employment claim','Failed · source file unreadable','Failed','bad','#states')]) + '</div>')
    body = (page_head('AI assistant', 'Prepare a first draft from the matter’s own documents. Every output stays a draft until a lawyer approves it.') +
            note('AI prepares, the lawyer decides. Nothing here reaches a client without approval.', 'ai', 'sparkles') +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">{pick}{src}{run}</div>{jobs}</div>')
    return shell('ai-start', 'AI Assistant', 'AI assistant', body)

# ---------------- Firm-wide tasks ----------------
def tasks():
    pr = {'High':'bad','Medium':'warn','Low':'neutral'}
    rows = [[f'<input type="checkbox" class="w-4 h-4 accent-[var(--accent)]" aria-label="Complete: {t}" data-toast="Task status updated">', t1(t), f'<a href="#matter-tasks" class="hover:underline">{t2(m, c)}</a>', badge(p, pr[p]), f'<span class="tnum whitespace-nowrap">{d}</span>', badge(s, st)]
            for t, m, c, p, d, s, st in [
        ('Review draft written statement','Shareholder dispute','Meghna Agro','High','Today','In progress','info'),('Call client about sanction letters','Loan recovery suit','Padma Textiles','High','Today','Overdue','bad'),
        ('Prepare hearing notes','Land title rectification','Jamuna Holdings','Medium','02 Dec','Not started','neutral'),('Verify board resolution upload','Shareholder dispute','Meghna Agro','Low','02 Dec','Under review','ai'),
        ('Collect payroll records','Employment claim','Rupsha Foods','Medium','01 Dec','Awaiting client','warn'),('Send JV term sheet comments','JV agreement review','Karnaphuli Shipping','Medium','04 Dec','In progress','info')]]
    body = (page_head('Tasks', 'Your tasks across every matter you work on. Overdue tasks escalate to the matter lead.', btn('Add task','primary','md','plus',dialog='dlg-task')) +
            f'<div class="flex flex-wrap items-center gap-2">{pills(["My tasks · 14","Due today · 4","Overdue · 2","Team · 61","Completed"])}<span class="sm:ml-auto flex gap-2">{filt("Matter",["All matters","Shareholder dispute","Loan recovery suit"],"tk-m")}{filt("Priority",["Any priority","High","Medium","Low"],"tsk-prio")}</span></div>' +
            card(None, table([('','w-10'),('Task',''),('Matter',''),('Priority',''),('Due',''),('Status','')], rows, '900px'), pad='p-4'))
    return shell('tasks', 'Tasks', 'Tasks', body)

def knowledge_record():
    body = (page_head('MTR-2024-0087 · Share transfer dispute', 'Archived matter · Corporate · High Court Division · Settled · 2024', btn('Back to results','secondary','md','chev-l','#knowledge') + btn('Link to current matter','primary','md','link',dialog='dlg-link')) +
            f'<div class="grid gap-6 xl:grid-cols-3 items-start"><div class="xl:col-span-2 flex flex-col gap-6">' +
            card('Outcome summary', '<p class="text-sm text-ink leading-7">Shares had been transferred to a non-member following a board meeting without a valid resolution. The court accepted that the Articles required board consent; the parties settled and the register was rectified by consent order.</p>') +
            card('Approved documents', '<ul class="flex flex-col gap-2">' + ''.join(f'<li class="flex items-center gap-3 text-sm text-ink">{ic("file","w-4 h-4")}<span class="flex-1">{n}</span>{badge("Approved for reuse","ok",False)}</li>' for n in ['Written arguments (final).docx','Consent order.pdf','Hearing note — 14 Aug 2024.docx']) +
                 f'<li class="flex items-center gap-3 text-sm text-muted">{ic("lock","w-4 h-4")}<span>2 documents are restricted and not shown.</span></li></ul>') +
            '</div><div class="flex flex-col gap-6">' + card('Record', dl([('Lead','Nusrat Jahan'),('Closed','14 Aug 2024'),('Tags','Share transfer · Rectification'),('Reused','6 times')], '90px')) +
            card(None, '<p class="text-xs text-muted">Opening and linking are recorded for knowledge reports. Similarity is a search signal, not a legal outcome.</p>') + '</div></div>')
    return shell('knowledge-record', 'Knowledge', '<a href="#knowledge" class="hover:text-ink hover:underline">Knowledge</a> &nbsp;/&nbsp; MTR-2024-0087', body)
