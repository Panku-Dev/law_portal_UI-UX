"""Every dialog opened by a data-dialog trigger. One copy, rendered once at the end of the page.
Each primary action closes the dialog and confirms with a toast (and navigates where the flow continues)."""
from kit import *

def ok(label, toast, go=None, icon='check', v='primary'):
    return btn(label, v, 'md', icon, toast=toast, go=go, close=True)

def g2(*fs):
    return '<div class="grid gap-4 sm:grid-cols-2">' + ''.join(fs) + '</div>'

def practice_form(p, name='', types=(), mand=(), edit=False):
    """Practice area form: same three parts as the Matter setup table (name, matter types, mandatory fields)."""
    st = field('Status','',kind='select',opts=['Active','Archived'],id_=f'{p}-st',
               hint='Archived areas stay on existing matters but cannot be chosen for new ones. Nothing is deleted.') if edit else ''
    return (field('Practice area name *', name, ph='e.g. Intellectual property', id_=f'{p}-n') +
            checks('Matter types *', MATTER_TYPE_LIB, types, f'{p}-t', hint='Staff choose one of these in New intake when the request is in this practice area.') +
            '<div class="flex flex-col sm:flex-row sm:items-end gap-2"><div class="flex-1">' + field('Add a new matter type', ph='e.g. Arbitration', id_=f'{p}-nt') + '</div>' +
            btn('Add type', 'secondary', 'md', 'plus', toast='Matter type added to the list') + '</div>' +
            checks('Mandatory fields', MANDATORY_FIELDS, mand, f'{p}-m', locked=ALWAYS_MANDATORY,
                   hint=f'Marked * in intake step 4 and required before an intake in this practice area can become a matter. Always required: {CORE_REQUIRED.lower()}.') + st)

PEOPLE = ['Nusrat Jahan','Rafiq Hasan','Tanvir Ahmed','Mehnaz Karim','Arif Chowdhury','Farid Hossain','Farhana Akter']

def all_dialogs():
    d = []
    add = lambda *a, **k: d.append(modal(*a, **k))
    # ---- shell / account
    add('dlg-account', 'Rahman Kabir', '<ul class="flex flex-col">' + ''.join(f'<li><a href="{h}" data-close class="flex items-center gap-3 min-h-[44px] px-2 rounded-md text-sm text-ink hover:bg-raised">{ic(i,"w-4 h-4")}{t}</a></li>' for i, t, h in [
        ('user','My profile and skills','#team-member'),('bell','Notifications','#notifications'),('settings','Firm settings','#branding'),('help','Help and support','#help'),('lock','Sign out','#signin')]) + '</ul>' +
        field('My notification channel','',kind='select',opts=['In-app and email','In-app only'],id_='acc-ch'), sub='Managing Partner · MFA on')
    add('dlg-export', 'Export', field('Format','',kind='select',opts=['Excel (XLSX)','CSV','PDF'],id_='ex-f') + field('Rows','',kind='select',opts=['Current filtered view','Everything I can see'],id_='ex-r') +
        '<p class="text-xs text-muted">Exports contain only records you are allowed to open, and every export is recorded in the audit log.</p>', ok('Export','Export ready · download started','',icon='download'))
    add('dlg-saveview', 'Save view', field('View name','High priority · awaiting client',id_='sv-n') + field('Share with','',kind='select',opts=['Only me','My team','Everyone allowed to see these records'],id_='sv-s'), ok('Save view','View saved to your quick views'))
    # ---- matter
    add('dlg-status', 'Change matter status', field('Current status','Preparation',id_='cs-cur') +
        field('Move to','',kind='select',opts=['Active','On hold'],id_='cs-to',hint='Only the next steps the firm allows are listed. Completed is offered once the matter is Active.') +
        field('Reason *','',ph='Why is the status changing?',kind='textarea',id_='cs-r') +
        '<p class="text-xs text-muted">Stages: Intake → Assessment → Preparation → Active → Completed → Closed. While Active, a matter can also be '
        'Awaiting client, Hearing scheduled or On hold; these show as a badge on the Active step.</p>'
        f'<p class="text-sm text-muted">Legal work done? <a href="#matter-close" data-close class="font-bold text-accent-text hover:underline">Complete and close the matter</a> to record the result and finish the admin.</p>',
        ok('Change status','Status changed · reason recorded in Activity'))
    MATTERS = ['Choose a matter','MTR-2026-0142 · Shareholder dispute · Meghna Agro','MTR-2026-0118 · Loan recovery suit · Padma Textiles',
               'MTR-2026-0097 · Land title rectification · Jamuna Holdings','MTR-2026-0131 · Employment claim · Rupsha Foods','MTR-2026-0125 · JV agreement review · Karnaphuli Shipping']
    def task_form(p, matter=None, task='', owner=None, due='', prio=None, status=False):
        """Task fields. matter=None → Matter dropdown (firm-wide Tasks); a string → fixed matter (inside a matter)."""
        m = (field('Matter *','',kind='select',opts=MATTERS,id_=f'{p}-m',hint='Only matters you work on are listed. The owner must be on the matter team.') if matter is None else
             f'<div class="flex flex-col gap-1.5"><span class="text-xs font-bold text-muted">Matter</span><span class="text-sm text-ink">{E(matter)}</span></div>')
        own = PEOPLE + ['Client']
        if owner: own = [owner] + [x for x in own if x != owner]
        pr = ['Medium','High','Low']
        if prio: pr = [prio] + [x for x in pr if x != prio]
        st = field('Status','',kind='select',opts=['In progress','Not started','Under review','Awaiting client','Blocked','Completed'],id_=f'{p}-s') if status else ''
        return (m + field('Task *',task,ph='What needs doing?',id_=f'{p}-t') + g2(field('Owner *','',kind='select',opts=own,id_=f'{p}-o'), field('Due date *',due,ph='DD MMM YYYY',id_=f'{p}-d'),
                field('Priority','',kind='select',opts=pr,id_=f'{p}-p'), field('Depends on','',kind='select',opts=['Nothing','Collect signed board resolution','Review share transfer deed'],id_=f'{p}-dep')) + st +
                f'<label class="inline-flex items-center gap-2 text-sm text-ink min-h-[44px]"><input type="checkbox" class="w-4 h-4 accent-[var(--accent)]">Show to client as an action (needs approval)</label>')
    add('dlg-task-new', 'Add task', task_form('tn'), ok('Add task','Task added to the matter and owner notified'), sub='Choose the matter this task belongs to.')
    add('dlg-task', 'Add task', task_form('tk', matter='MTR-2026-0142 · Shareholder dispute · Meghna Agro'), ok('Add task','Task added and owner notified'))
    add('dlg-task-edit', 'Edit task', task_form('te', matter='MTR-2026-0142 · Shareholder dispute · Meghna Agro', task='Review draft written statement', owner='Mehnaz Karim', due='02 Dec 2026', prio='High', status=True) +
        '<p class="text-xs text-muted">To move a task to another matter, delete it and add it to the right matter. Changes are recorded in the matter activity and the owner is notified.</p>',
        ok('Save changes','Task updated · owner notified'))
    add('dlg-task-cancel', 'Cancel task?', '<p class="text-sm text-ink">“Review draft written statement” will be marked <strong>Cancelled</strong> in MTR-2026-0142 · Shareholder dispute.</p>' +
        field('Reason *','',ph='Why is this task no longer needed?',kind='textarea',id_='tc-r') +
        note('The task is kept, not deleted: it shows a Cancelled badge and moves out of open task lists (see it with the Cancelled filter). Reminders stop, tasks that depend on it are no longer blocked by it, and the change is recorded in the matter activity with your name and reason. An authorised user can restore it.', 'info', 'alert'),
        ok('Cancel task','Task cancelled · recorded in matter activity',icon='ban'), dismiss='Keep task')
    up_files = ('<ul class="flex flex-col gap-2" aria-label="Files">' +
        f'<li class="flex flex-wrap items-center gap-3 p-3 rounded-md bg-raised"><span class="text-muted">{ic("file","w-4 h-4")}</span><span class="flex-1 min-w-[160px]"><span class="block text-sm font-medium text-ink">Witness_list.docx</span><span class="block text-xs text-muted">48 KB · scanning for malware…</span></span>{badge("Scanning","neutral")}</li>'
        f'<li class="p-3 rounded-md bg-warn-bg"><div class="flex flex-wrap items-center gap-3"><span class="text-warn">{ic("alert","w-4 h-4")}</span><span class="flex-1 min-w-[160px]"><span class="block text-sm font-medium text-ink">Bank_statement_2024.pdf</span><span class="block text-xs text-ink">Same file already uploaded to this matter on 25 Nov (v1, identical checksum).</span></span></div>'
        f'<div class="mt-2 flex flex-wrap gap-2 pl-7">{btn("Skip this file","secondary","sm",None,toast="Skipped · existing v1 kept")}{btn("Upload as new version","ghost","sm","upload",toast="Saved as v2 of Bank_statement_2024.pdf")}</div></li>'
        f'<li class="p-3 rounded-md bg-bad-bg"><div class="flex flex-wrap items-center gap-3"><span class="text-bad">{ic("x","w-4 h-4")}</span><span class="flex-1 min-w-[160px]"><span class="block text-sm font-medium text-ink">Site_photos.zip</span><span class="block text-xs text-ink">Upload failed: the file is 74 MB; the limit is 50 MB. Split it or compress it, then try again.</span></span>{btn("Retry","secondary","sm","refresh",toast="Retrying Site_photos.zip")}</div></li></ul>')
    add('dlg-req-add', 'Add required document', field('Document name *', '', ph='e.g. Board resolution approving the transfer', id_='rq-doc-name') +
        '<p id="rq-doc-err" hidden class="-mt-2 text-xs font-bold text-bad">Enter the document name.</p>' +
        '<p class="text-xs text-muted">Added to this intake only and marked Missing until a matching file is uploaded. It carries over to the matter’s request list. '
        'To change the checklist for every matter of this type, use <a href="#settings-templates" data-close class="font-bold text-accent-text hover:underline">Settings → Checklists and templates</a>.</p>',
        btn('Add document', 'primary', 'md', 'plus', attrs='data-req-add'))
    add('dlg-upload', 'Upload documents', dropzone(id_='up-f') + up_files + g2(field('Matter','',kind='select',opts=['MTR-2026-0142 · Shareholder dispute'],id_='up-m'), field('Document type','',kind='select',opts=['Evidence','Court document','Opinion','Correspondence','Witness statement'],id_='up-t'),
        field('Evidence type','',kind='select',opts=['Not evidence','Documentary evidence','Financial record','Witness statement','Photo or video','Expert report'],id_='up-et',hint='For evidence only.'),
        field('Relevance','',kind='select',opts=['Not set','High','Medium','Low'],id_='up-rel',hint='How important it is to the matter. Can be changed later.'),
        field('Visibility','',kind='select',opts=VIS_OPTS,id_='up-v',hint='Firm default for Evidence: Internal (Settings → Matter setup). Change it later from Document actions.'), field('Status','',kind='select',opts=['Received','Verified'],id_='up-s')) +
        '<p class="text-xs text-muted">Every file is scanned before anyone can open it. The original name, uploader and time are kept with the file.</p>',
        ok('Upload','Uploaded · scanning, then added to Documents & evidence',icon='upload'), wide=True)
    add('dlg-doc-archive', 'Archive document?', '<p class="text-sm text-ink">The document will be marked <strong>Archived</strong>.</p>' +
        field('Reason *','',kind='select',opts=['Uploaded by mistake','Duplicate','Superseded by a newer document','Blocked by malware scan'],id_='da-r') +
        note('Nothing is deleted. The file and its history are kept for the audit, it disappears from matter lists and the client portal, and it can be restored from Archived.', 'info', 'alert'),
        ok('Archive','Document archived · can be restored from Archived',icon='x'), dismiss='Keep document')
    add('dlg-evidence', 'Evidence details', g2(field('Evidence type','',kind='select',opts=['Documentary evidence','Financial record','Witness statement','Photo or video','Expert report'],id_='edv-t'),
        field('Relevance','',kind='select',opts=['High','Medium','Low'],id_='edv-r')) + field('Why it matters','Proves the loan terms agreed in 2024.',kind='textarea',id_='edv-w'),
        ok('Save','Evidence details saved'))
    add('dlg-request', 'Request from client', field('Matter','',kind='select',opts=['MTR-2026-0142 · Shareholder dispute','Trade licence renewal · Meghna Agro'],id_='rq-m') +
        field('Request type','',kind='select',opts=['Upload documents','Confirm they have read something','Approve a document or ask for changes','Answer questions'],id_='rq-type',hint='The client sees the matching action in their portal, with its due date and status.') +
        '<fieldset><legend class="text-xs font-bold text-muted mb-2">What do you need?</legend><ul class="flex flex-col gap-2">' + ''.join(checkrow(t, None, c) for t, c in [('Signed board resolution (March 2026)',True),('Register of members extract',True),('Trade licence 2025',False)]) + '</ul></fieldset>' +
        g2(field('Due date','03 Dec 2026',id_='rq-d'), field('Send to','',kind='select',opts=['Mahbub Kabir (portal + email)','Nusrat Rahman (portal)'],id_='rq-to'))  +
        field('Message to client','Please upload these documents in your portal so we can prepare for the hearing.',kind='textarea',id_='rq-msg') +
        f'<p class="text-xs text-muted">{badge("Client visible","info",False)} The client sees this request in their portal and gets reminders until it is completed.</p>',
        ok('Send request','Request sent · client will see it in the portal',icon='arrow-r'))
    add('dlg-docact', 'Document actions', '<ul class="flex flex-col">' + ''.join(f'<li><button type="button" class="w-full flex items-center gap-3 min-h-[44px] px-2 rounded-md text-sm text-ink hover:bg-raised" data-close data-toast="{E(m)}"{act(dialog=dg) if dg else ""}>{ic(i,"w-4 h-4")}{t}</button></li>' for i, t, m, dg in [
        ('eye','Preview','Opening preview',None),('download','Download','Download started · recorded in the audit log',None),('check','Verify','Document verified',None),('refresh','Request revision','',  'dlg-revision'),
        ('upload','Upload new version','', 'dlg-upload'),('lock','Change visibility','','dlg-visibility'),('x','Archive','','dlg-doc-archive')]) + '</ul>', sub='Share transfer deed.pdf · v2')
    add('dlg-visibility', 'Change visibility', vis_choice('vis-new', 'Internal') +
        '<div data-panel-of="vis-new" data-panel-key="Internal">' + note('Already internal. If the client could see it before, it disappears from their portal; their past downloads stay in the audit log.', 'info', 'lock') + '</div>' +
        '<div data-panel-of="vis-new" data-panel-key="Client visible" hidden>' + note('The client will see this document in their portal and be notified. Check it contains no privileged notes, internal comments or unapproved AI content.', 'warn', 'alert') +
        '<label class="mt-2 inline-flex items-center gap-2 text-sm text-ink min-h-[44px]"><input type="checkbox" class="w-4 h-4 accent-[var(--accent)]">I have checked this document is suitable for the client</label></div>' +
        '<div data-panel-of="vis-new" data-panel-key="Restricted" hidden>' + note('Only the people you list can open it. Others on the matter see that a restricted document exists, but not its name or content.', 'info', 'lock') +
        '<div class="mt-2">' + field('Access list *','',ph='Add people, e.g. Nusrat Jahan',icon='search',id_='vis-acl',hint='Management keeps access under the firm policy.') + '</div></div>' +
        field('Reason *','',ph='Why is the visibility changing?',kind='textarea',id_='vis-r') +
        '<p class="text-xs text-muted">Recorded in the matter activity and the audit log with your name, the old and new visibility, and the reason.</p>',
        ok('Change visibility','Visibility changed · recorded in the audit log',icon='lock'), sub='Share transfer deed.pdf · v2 · currently Internal')
    add('dlg-revision', 'Request a revision', field('What is wrong? *','Signature page is missing.',kind='textarea',id_='rv-r') + '<p class="text-xs text-muted">The client sees “Please re-upload” with your reason. The current version stays in the history.</p>',
        ok('Send to client','Revision requested · client notified',icon='arrow-r'))
    add('dlg-preview', 'Board_resolution_signed.pdf', f'<div class="h-72 rounded-md bg-raised border border-line flex flex-col items-center justify-center gap-2 text-muted">{ic("file","w-10 h-10")}<span class="text-sm">Page 1 of 4 · preview</span></div>', ok('Verify','Verified · client sees “Verified” in the portal'), wide=True)
    add('dlg-reassign', 'Change role or reassign', field('Person','Mehnaz Karim',id_='ra-p') + g2(field('New role','',kind='select',opts=['Support','Lead','Remove from matter'],id_='ra-r',hint='Choosing Lead moves the current Lead to Support.'), field('Effective','',kind='select',opts=['Today','From next week'],id_='ra-e')) +
        field('Reason *','',kind='textarea',id_='ra-why',hint='Kept in the matter’s involvement history.'), ok('Save change','Team updated · reason recorded'))
    add('dlg-access-edit', 'Edit access list', '<ul class="flex flex-col gap-2">' + ''.join(checkrow(n, r, True) for n, r in [('Matter team (4)','Always included'),('Sadia Rahman','Relationship partner'),('Management','Firm policy')]) + '</ul>' +
        field('Add person','',kind='select',opts=['Choose…']+PEOPLE,id_='ae-add') + field('Reason *','',kind='textarea',id_='ae-r'), ok('Save access','Access list updated · audited'))
    add('dlg-changes', 'Request changes to the update', field('What should change? *','',kind='textarea',id_='rc-r'), ok('Send back to drafter','Returned to Mehnaz Karim with your comments',icon='arrow-r'))
    add('dlg-update', 'New client update', field('Subject','',ph='e.g. Hearing preparation',id_='nu-s') + field('Message','',kind='textarea',id_='nu-m') +
        f'<p class="text-xs text-muted">{badge("Client visible","info",False)} Saved as a draft. An authorised lawyer approves it before the client sees it.</p>',
        btn('Draft with AI','secondary','md','sparkles','#ai',close=True) + ok('Submit for approval','Submitted for approval · appears in Client updates'))
    add('dlg-outcome', 'Record hearing outcome', g2(field('Outcome','',kind='select',opts=['Adjourned','Order passed','Heard in part','Disposed'],id_='ho-o'), field('Next date','',ph='DD MMM YYYY',id_='ho-d')) +
        field('Notes (internal)','',kind='textarea',id_='ho-n') + f'<label class="inline-flex items-center gap-2 text-sm text-ink min-h-[44px]"><input type="checkbox" checked class="w-4 h-4 accent-[var(--accent)]">Draft a client update for approval</label>',
        ok('Save outcome','Outcome saved · next hearing and tasks created'))
    add('dlg-reschedule', 'Reschedule hearing', g2(field('New date *','',ph='DD MMM YYYY',id_='rs-d'), field('Time','10:30',id_='rs-t')) + field('Reason *','',kind='select',opts=['Court adjournment','Counsel unavailable','Client request'],id_='rs-r') +
        note('Preparation tasks move with the hearing and the team is notified. The client is told after a lawyer approves the update.', 'info', 'calendar'), ok('Reschedule','Hearing moved · 3 preparation tasks rescheduled'))
    LINKS = ['Matter · MTR-2026-0142 · Shareholder dispute','Matter · MTR-2026-0157 · Loan recovery suit','Client · Meghna Agro Industries Ltd.',
             'Compliance · Trade licence renewal · Meghna Agro','No link (internal meeting)']
    def event_form(p, v=None):
        """Event fields (SRS §2.1 Event/Hearing + FR-017): type, title, link, start/end, place, participants, reminders, client visibility."""
        v = v or {}
        g = lambda k, d='': v.get(k, d)
        first = lambda opts, cur: ([cur] + [o for o in opts if o != cur]) if cur else opts
        types = [('hearing','Hearing'),('deadline','Filing deadline'),('meeting','Meeting'),('compliance','Compliance date')]
        typ = ('<fieldset><legend class="mb-1.5 text-xs font-bold text-muted">Type *</legend><div class="grid grid-cols-2 sm:grid-cols-4 gap-1 rounded-md border border-line bg-canvas p-0.5">' + ''.join(
            f'<label class="inline-flex items-center justify-center min-h-[44px] md:min-h-[36px] px-2 rounded text-xs font-bold text-muted text-center cursor-pointer hover:text-ink has-[:checked]:bg-accent has-[:checked]:text-accent-on has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-accent">'
            f'<input type="radio" class="sr-only" name="{p}-type" value="{k}" {"checked" if k == g("type","hearing") else ""}>{t}</label>' for k, t in types) + '</div></fieldset>')
        vis = ('<fieldset><legend class="mb-1.5 text-xs font-bold text-muted">Client sees it?</legend><div class="flex flex-col gap-2">' + ''.join(
            f'<label class="flex items-start gap-3 p-3 rounded-md border border-line bg-raised cursor-pointer has-[:checked]:border-accent has-[:checked]:bg-accent-subtle">'
            f'<input type="radio" name="{p}-vis" class="mt-1 w-4 h-4 accent-[var(--accent)]" {"checked" if t == g("vis","Internal") else ""}><span><span class="block text-sm font-bold text-ink">{t}</span><span class="block text-xs text-muted">{d}</span></span></label>'
            for t, d in [('Internal','Only the firm sees this event.'),('Client visible','The client sees the date, time and place in their portal — never internal notes.')]) + '</div></fieldset>')
        return (typ + field('Title *', g('title'), ph='e.g. Interim application hearing', id_=f'{p}-ti') +
                field('Linked to', '', kind='select', opts=first(LINKS, g('link')), id_=f'{p}-ln', hint='A matter, client or compliance item, or nothing for internal meetings.') +
                g2(field('Date *', g('date'), ph='DD MMM YYYY', id_=f'{p}-d'), field('Court or place', g('place'), ph='e.g. High Court Division, Company Bench', id_=f'{p}-pl'),
                   field('Starts', g('start'), ph='10:30', id_=f'{p}-s'), field('Ends', g('end'), ph='12:00', id_=f'{p}-e', hint='Leave empty for a deadline.')) +
                f'<label class="inline-flex items-center gap-2 text-sm text-ink min-h-[44px]"><input type="checkbox" class="w-4 h-4 accent-[var(--accent)]">All day</label>' +
                field('Participants', g('ppl'), ph='Add firm staff or client contacts', icon='search', id_=f'{p}-pp', hint='Participants get the invitation and reminders.') +
                g2(field('Reminders', '', kind='select', opts=first(['7, 3 and 1 day before (firm default for hearings)','3 and 1 day before','1 day before','No reminders'], g('rem')), id_=f'{p}-r'),
                   field('Remind', '', kind='select', opts=['Participants','Participants and matter team','Only me'], id_=f'{p}-rw')) +
                field('Preparation checklist', '', kind='select', opts=['None','Litigation — hearing preparation v4','Client meeting — agenda and documents'], id_=f'{p}-ck', hint='Creates preparation tasks on the linked matter.') +
                vis + '<p class="text-xs text-muted">All times Asia/Dhaka (GMT+6).</p>')
    add('dlg-event', 'Add event', event_form('ev'), ok('Add to calendar','Event added · participants invited'), wide=True)
    add('dlg-event-edit', 'Edit event', event_form('ee', dict(type='meeting', title='Witness preparation', link='Matter · MTR-2026-0142 · Shareholder dispute', date='02 Dec 2026',
        place='Firm office · Room 2', start='15:00', end='16:30', ppl='Nusrat Jahan, Tanvir Ahmed', rem='1 day before', vis='Internal')) +
        '<p class="text-xs text-muted">Participants are told about changes to the date, time or place. Changes are recorded in the matter activity.</p>',
        ok('Save changes','Event updated · participants notified'), wide=True)
    add('dlg-event-cancel', 'Cancel event?', '<p class="text-sm text-ink">“Witness preparation” on Wed 2 Dec, 15:00–16:30 will be marked <strong>Cancelled</strong>.</p>' +
        field('Reason *','',kind='select',opts=['No longer needed','Client cancelled','Moved to another date (add a new event)','Duplicate'],id_='ec-r') +
        f'<label class="inline-flex items-center gap-2 text-sm text-ink min-h-[44px]"><input type="checkbox" checked class="w-4 h-4 accent-[var(--accent)]">Tell the participants</label>' +
        note('The event is kept with a Cancelled label and reminders stop. The change is recorded in the activity. Hearings are not cancelled here: record the court’s outcome or reschedule instead.', 'info', 'alert'),
        ok('Cancel event','Event cancelled · participants told',icon='x'), dismiss='Keep event')
    add('dlg-sync', 'Calendar sync', '<p class="text-sm text-muted">Connect your Outlook or Google calendar. Hearings and deadlines appear there; private legal details stay in the platform.</p>' +
        '<div class="grid gap-2">' + btn('Connect Microsoft Outlook','secondary','md','link',toast='Outlook connection requested · your administrator approves integrations',close=True) + btn('Connect Google Calendar','secondary','md','link',toast='Google connection requested · your administrator approves integrations',close=True) + '</div>')
    # ---- AI
    add('dlg-ai-approve', 'Approve this version', '<ul class="flex flex-col gap-2">' + ''.join(checkrow(t, None, False) for t in ['I have checked the sources S1–S4','Statute sections marked “to verify” have been checked','Each section reflects the documents and my edits']) + '</ul>' +
        field('Comment (optional)','',kind='textarea',id_='aa-c') + '<p class="text-xs text-muted">The approved version is stored separately from the AI draft. Approval does not send anything to the client or the court: a client summary still goes through Client updates.</p>',
        ok('Approve','Version approved · recorded with your name, the model version and your instructions'))
    add('dlg-brief-export', 'Export as PDF', field('Format','',kind='select',opts=['Internal brief · v3','Court draft · v1','Client summary · v1'],id_='bx-f') +
        checks('Include', ['Source list (S1–S4)','Version and approval stamp'], ['Source list (S1–S4)','Version and approval stamp'], 'bx-i', cols=1) +
        '<p class="text-xs text-muted">Versions that are not approved carry an “AI-assisted draft · privileged” watermark. A client summary can be exported only after approval. Every export is recorded in the audit log.</p>',
        btn('Save to Documents','secondary','md','file',toast='PDF saved to Documents & evidence · visibility Internal',close=True) + btn('Download PDF','primary','md','download',toast='PDF downloaded · export recorded in the audit log',close=True))
    add('dlg-ai-reject', 'Reject this version', field('Reason *','',kind='select',opts=['Wrong facts','Missing sources','Wrong legal area','Other'],id_='ar-r') + field('Feedback','',kind='textarea',id_='ar-f',hint='Helps the firm evaluate AI quality.'),
        ok('Reject','Assessment rejected · feedback recorded',v='danger',icon='x'))
    add('dlg-ai-clarify', 'AI needs more information', note('No assessment was written: the sources are too thin or contradict each other. AI does not fill gaps with guesses.', 'warn', 'alert') +
        '<div><p class="mb-2 text-xs font-bold uppercase tracking-wider text-muted">What is missing or unclear</p><ul class="flex flex-col gap-2">' + ''.join(
            f'<li class="flex gap-2.5 items-start"><span class="{c}">{ic(i,"w-4 h-4")}</span><span><span class="block text-sm font-medium text-ink">{t}</span><span class="block text-xs text-muted">{w}</span></span></li>' for t, w, i, c in [
            ('Loan agreement','Not in the matter documents','x','text-bad'),('Default amount','Sanction letter says 2.4 crore, bank statement says 2.1 crore','alert','text-warn'),('Date of the last payment','Not stated in any source','alert','text-warn')]) + '</ul></div>' +
        '<div><p class="mb-2 text-xs font-bold uppercase tracking-wider text-muted">Questions to answer</p><ol class="list-decimal pl-5 flex flex-col gap-1 text-sm text-ink"><li>Which document shows the agreed loan amount?</li><li>Has the client made any payment since January 2026?</li></ol></div>' +
        '<p class="text-xs text-muted">You can also continue without AI; the matter workflow does not depend on it.</p>',
        btn('Ask the client','secondary','md','message',dialog='dlg-request') + btn('Add sources and regenerate','primary','md','sparkles','#ai-start',close=True), sub='Loan recovery suit · Padma Textiles · today 08:40', dismiss='Continue manually')
    add('dlg-ai-compare', 'Compare v2 with v3', table([('Section',''),('v2 · rejected 25 Nov',''),('v3 · current draft','')], [[t1(a), b, c] for a, b, c in [
        ('Transfer date','10 March 2026 (S2)','<span class="text-ink font-bold">14 March 2026</span> (S2, S4) · flagged as conflicting'),
        ('Issues','Validity of transfer · Board authority','Validity of transfer · Board authority · <span class="text-ink font-bold">Rectification of register</span>'),
        ('Sources','S1–S3','S1–S4 (adds Articles of Association)'),('Reviewer','Nusrat Jahan · rejected: wrong transfer date','Waiting for review')]], '640px') +
        '<p class="text-xs text-muted">Changed values are in bold. Older versions are kept for the audit and cannot be edited.</p>', '', sub='Shareholder dispute · MTR-2026-0142', wide=True, dismiss='Close')
    add('dlg-kn-approve', 'Approve for knowledge', dl([('Item','Opinion: pre-emption rights on share transfers'),('From','MTR-2026-0098 · T. Ahmed')], '70px') +
        g2(field('Tags *','Share transfer, Pre-emption, Corporate',id_='ka-t'), field('Issue','Transfer restriction',id_='ka-i'), field('Industry','Agro-processing',id_='ka-in'),
           field('Confidentiality *','',kind='select',opts=['Firm-wide','Practice group','Restricted'],id_='ka-c')) +
        f'<label class="inline-flex items-center gap-2 text-sm text-ink min-h-[44px]"><input type="checkbox" checked class="w-4 h-4 accent-[var(--accent)]">Hide client names in search results</label>',
        ok('Approve and index','Approved · searchable within a few minutes'))
    add('dlg-kn-reject', 'Return submission', field('Reason *','',kind='select',opts=['Contains client-identifying details','Not final or not approved','Duplicate of an existing item','Not useful for reuse'],id_='kr-r') +
        field('Note to the submitter','',kind='textarea',id_='kr-n'), ok('Return','Returned to the submitter with your reason',icon='x'))
    add('dlg-ai-edit', 'Edit summary', field('Summary','The client challenges the transfer of 12,000 shares recorded after the March 2026 board meeting…',kind='textarea',id_='ae-s') + '<p class="text-xs text-muted">Your edit becomes the human version; the AI version is kept.</p>', ok('Save edit','Summary updated · AI version kept for audit'))
    # ---- intake
    add('dlg-compare', 'Compare with INT-2026-0381', table([('Field',''),('This intake',''),('INT-2026-0381','')], [[t1(a), b, c] for a, b, c in [
        ('Client','Meghna Agro (92%)','Meghna Agro (92%)'),('Received','12 Oct 10:58','10 Oct 16:20'),('Channel','WhatsApp screenshot','WhatsApp screenshot'),('Subject','Share transfer without board approval','Board resolution question')]], '480px') +
        '<p class="text-xs text-muted">Records are never merged automatically. Linking keeps both sources.</p>', btn('Keep both','secondary',toast='Both intakes kept',close=True) + ok('Link as related','Intakes linked as related', icon='link'), wide=True)
    add('dlg-reject-intake', 'Reject intake', field('Reason *','',kind='select',opts=['Duplicate','Out of scope','Conflict of interest','No instruction'],id_='ri-r') + field('Note','',kind='textarea',id_='ri-n'),
        ok('Reject intake','Intake rejected · source kept for audit','#intake-queue','x','danger'))
    add('dlg-add-member', 'Add someone else', field('Person *','',ph='Search everyone in the firm',icon='search',id_='am-p') +
        g2(field('Role *','',kind='select',opts=['Support','Lead'],id_='am-r'), field('Capacity','Labiba Sultana · 35%',id_='am-c')) +
        '<p class="text-xs text-muted">Choosing Lead replaces the current Lead, who moves to Support.</p>', ok('Add to team','Labiba Sultana added as Support'))
    add('dlg-ai-item', 'Add issue or law', field('Add to','',kind='select',opts=['Issues','Laws that may apply'],id_='ai-it') + field('Text *','',ph='e.g. Companies Act 1994, section 38',id_='ai-tx') +
        '<p class="text-xs text-muted">Items you add are marked as added by you.</p>', ok('Add','Added to the list'))
    add('dlg-tag', 'Add issue tag', field('Tag','',kind='select',opts=['Minority shareholder','Limitation','Interim relief','Director duties'],id_='tg'), ok('Add tag','Tag added'))
    # ---- compliance
    add('dlg-obligation', 'Add obligation', g2(field('Obligation type *','',kind='select',opts=['Trade licence renewal','RJSC annual return','Factory licence','Agreement expiry'],id_='ob-t'), field('Client *','',kind='select',opts=['Meghna Agro Industries','Padma Textiles Ltd.'],id_='ob-c'),
        field('Authority','City Corporation',id_='ob-a'), field('Due date *','',ph='DD MMM YYYY',id_='ob-d'), field('Recurrence','',kind='select',opts=['Yearly','One-time','Quarterly'],id_='ob-r'), field('Owner *','',kind='select',opts=PEOPLE,id_='ob-o')) +
        field('Checklist template','',kind='select',opts=['Trade licence renewal v2','None'],id_='ob-ck'), ok('Add obligation','Obligation added · reminders scheduled'))
    add('dlg-ob-edit', 'Edit obligation', g2(field('Obligation type','Trade licence renewal',id_='oe-t'), field('Client','Meghna Agro Industries',id_='oe-c'),
        field('Authority','City Corporation',id_='oe-a'), field('Due date *','27 Nov 2026',id_='oe-d'),
        field('Owner *','',kind='select',opts=['Farhana Akter']+[x for x in PEOPLE if x != 'Farhana Akter'],id_='oe-o'), field('Risk *','',kind='select',opts=['High','Medium','Low'],id_='oe-rk'),
        field('Recurrence','',kind='select',opts=['Yearly','Quarterly','One-time'],id_='oe-r'), field('Checklist template','',kind='select',opts=['Trade licence renewal v2','None'],id_='oe-ck')) +
        field('Reason for change','',ph='e.g. Owner on leave; authority extended the deadline',kind='textarea',id_='oe-why') +
        '<p class="text-xs text-muted">Changing the due date reschedules the reminders. A new owner is notified. Every change is recorded in the audit log.</p>',
        ok('Save changes','Obligation updated · reminders rescheduled'), sub='Trade licence renewal · Meghna Agro Industries', wide=True)
    add('dlg-ob-cancel', 'Cancel obligation?', '<p class="text-sm text-ink">“Trade licence renewal” for Meghna Agro Industries will be marked <strong>Cancelled</strong>.</p>' +
        field('Reason *','',kind='select',opts=['Client closed the business or site','Agreement ended','Obligation no longer applies','Handled by another firm','Duplicate entry'],id_='oc-r') +
        field('Note','',kind='textarea',id_='oc-n') +
        note('Nothing is deleted. Reminders and escalation stop, no next cycle is created, and the obligation moves to Cancelled where it can be reopened. The relationship partner is told.', 'info', 'alert'),
        ok('Cancel obligation','Obligation cancelled · reminders stopped',icon='x'), dismiss='Keep obligation')
    add('dlg-esc-rule', 'Add escalation rule', g2(field('Applies to *','',kind='select',opts=['Risk','Client','Owner','Obligation type'],id_='er-a'), field('Value *','',kind='select',opts=['High risk','Medium risk','Low risk'],id_='er-v'),
        field('When *','',kind='select',opts=['14 days before due','7 days before due','On the due date','1 day overdue','7 days overdue'],id_='er-w'),
        field('Escalate to *','',kind='select',opts=['Relationship partner','Management','Relationship partner, then management after 3 days'],id_='er-to')) +
        field('Channel','',kind='select',opts=['In-app and email','In-app only'],id_='er-c') +
        '<p class="text-xs text-muted">When several rules match, the earliest escalation wins. Rules apply to new reminders from today.</p>',
        ok('Add rule','Escalation rule added · audited'))
    add('dlg-complete', 'Upload evidence and complete', dropzone('Renewed licence or receipt', id_='cp-f') + field('Verified by','Farhana Akter',id_='cp-v') +
        f'<label class="inline-flex items-center gap-2 text-sm text-ink min-h-[44px]"><input type="checkbox" checked class="w-4 h-4 accent-[var(--accent)]">Create next year’s obligation (due 27 Nov 2027)</label>',
        ok('Complete obligation','Completed with evidence · next cycle created'))
    # ---- team
    add('dlg-rebalance', 'Rebalance work', dl([('Matter','Supply agreement renewal · Meghna Agro'),('From','Nusrat Jahan · 112% → 101%'),('To','Mehnaz Karim · 71% → 82%')], '70px') +
        field('Reason *','Reduce load before the 08 Dec hearing.',kind='textarea',id_='rb-r') + '<p class="text-xs text-muted">Both lawyers and the client contact (if visible) are informed. History keeps both periods.</p>', ok('Confirm reassignment','Reassigned · reason recorded'))
    add('dlg-skills', 'Edit skills profile', g2(field('Practice areas','Corporate, Banking',id_='sk-p'), field('Seniority *','',kind='select',opts=['Senior Counsel','Counsel','Senior Associate','Associate','Researcher'],id_='sk-s'),field('Years of practice','12',id_='sk-y'), field('Courts and forums','High Court Division, Company Bench',id_='sk-c')) + field('Expertise','Company Bench, shareholder disputes',kind='textarea',id_='sk-e') +field('Prior experience','Ten years at the firm; earlier in-house counsel at a listed bank (2010–2014).',kind='textarea',id_='sk-x',hint='Past roles and notable matter types. Past matters at the firm are added automatically.') +'<p class="text-xs text-muted">Maintained by the lawyer and the practice head. Used for team recommendations, never as a performance rating.</p>', ok('Save','Skills profile updated'), wide=True)
    # ---- clients
    def contact_persons(p, people=()):
        """Repeatable contact person rows (name + phone) with Add / Remove. JS: data-cp* handlers in build.py."""
        inp = lambda id_, val, ph, lbl: (f'<div class="flex flex-col gap-1.5 min-w-0"><label for="{id_}" class="text-xs font-bold text-muted">{lbl}</label>'
            f'<input id="{id_}" value="{E(val)}" placeholder="{E(ph)}" class="h-10 w-full rounded-md bg-raised border border-line px-3 text-sm text-ink placeholder:text-muted"></div>')
        row = lambda n, name='', phone='': (f'<li data-cp-row class="grid gap-3 sm:grid-cols-[1fr_1fr_auto] items-end p-3 rounded-md border border-line">'
            + inp(f'{p}-cpn-{n}', name, 'e.g. Mahbub Kabir', 'Name') + inp(f'{p}-cpp-{n}', phone, '+880 …', 'Phone') +
            f'<button type="button" data-cp-remove aria-label="Remove contact person" class="inline-flex items-center justify-center gap-2 h-11 sm:h-10 sm:w-10 rounded-md border border-line text-muted hover:text-bad hover:border-bad">'
            f'{ic("trash","w-4 h-4")}<span class="sm:hidden text-sm font-bold">Remove</span></button></li>')
        rows = [row(i + 1, *pp) for i, pp in enumerate(people)] or [row(1)]
        return (f'<fieldset data-cp data-cp-prefix="{p}" class="flex flex-col gap-2 min-w-0"><legend class="text-xs font-bold text-muted mb-1.5">Contact persons</legend>'
                f'<ul data-cp-list class="flex flex-col gap-2">{"".join(rows)}</ul>'
                f'<template data-cp-tpl>{row("__N__")}</template>'
                f'<div>{btn("Add contact person","secondary","md","plus",attrs="data-cp-add")}</div>'
                '<span class="text-xs text-muted">Add as many people as needed. Full contact details and portal access are managed in the client’s Contacts.</span></fieldset>')
    def client_form(p, v=None):
        """Client master fields (SRS FR-001). v = current values when editing."""
        v = v or {}
        g = lambda k: v.get(k, '')
        own = ['Sadia Rahman · Relationship Partner','Rahman Kabir · Managing Partner']; st = ['Active','Prospect']
        return (g2(field('Client name *',g('name'),id_=f'{p}-n'), field('Type','',kind='select',opts=['Organisation','Person'],id_=f'{p}-t'),
                   field('Industry',g('ind'),id_=f'{p}-i'), field('Email',g('email'),ph='name@company.example',id_=f'{p}-em')) +
                contact_persons(p, v.get('people', ())) +
                field('Registered address',g('addr'),ph='House/road, area, city, postcode',kind='textarea',id_=f'{p}-a') +
                g2(field('Relationship partner *','',kind='select',opts=own,id_=f'{p}-p',hint='Active users with the Relationship Partner or Management role (Settings → Users).'), field('Status','',kind='select',opts=st,id_=f'{p}-s')) +
                field('Related entities',g('rel'),ph='Parent, sister or subsidiary companies',id_=f'{p}-re',hint='Separate with commas, e.g. Parent: Meghna Group.'))
    add('dlg-client', 'Add client', note('Possible match: “Meghna Agro Industries Ltd.” (CL-0412) has a similar name and the same phone number. <a href="#client" data-close class="underline font-bold">Open it</a> instead of creating a duplicate.') +
        client_form('cl'), ok('Create client','Client created','#client'), wide=True)
    add('dlg-client-edit', 'Edit client profile', client_form('ce', dict(name='Meghna Agro Industries Ltd.', ind='Agro-processing',
        people=CLIENT_PEOPLE,
        email='legal@meghnaagro.example', addr='Plot 14, Tejgaon Industrial Area, Dhaka 1208', rel='Parent: Meghna Group, Sister: Meghna Feeds Ltd., Subsidiary: MA Logistics')) +
        '<p class="text-xs text-muted">The client ID (CL-0412) never changes. Every edit is recorded in the audit log.</p>',
        ok('Save changes','Client profile updated · recorded in the audit log'), sub='CL-0412', wide=True)
    add('dlg-interaction', 'Log interaction', g2(field('Type','',kind='select',opts=['Call','Meeting','Email (pasted)','Portal message'],id_='li-t'), field('When','Today',id_='li-w')) + g2(field('Matter','',kind='select',opts=['No matter (relationship)','MTR-2026-0142 · Shareholder dispute','MTR-2026-0109 · Trade licence and RJSC compliance','MTR-2026-0098 · Supply agreement renewal'],id_='li-m'), field('Participants','',ph='e.g. Mahbub Kabir, Nusrat Jahan',id_='li-pp')) + field('Summary *','',kind='textarea',id_='li-s') +
        field('Visibility','',kind='select',opts=['Team','Partner only','Client visible'],id_='li-v'), ok('Log interaction','Interaction logged'))
    def contact_form(p, v=None):
        v = v or {}
        g = lambda k: v.get(k, '')
        pa = ['No portal','Portal user','Portal admin']
        if v.get('portal'): pa = [v['portal']] + [x for x in pa if x != v['portal']]
        return g2(field('Name *',g('name'),id_=f'{p}-n'), field('Designation',g('role'),ph='e.g. Managing Director',id_=f'{p}-r'),
                  field('Department',g('dept'),ph='e.g. Legal & Compliance',id_=f'{p}-d'), field('Phone',g('phone'),ph='+880 …',id_=f'{p}-ph'),
                  field('Email',g('email'),id_=f'{p}-e'), field('Portal access','',kind='select',opts=pa,id_=f'{p}-p',hint='Portal admins can manage their colleagues’ access.'))
    add('dlg-contact', 'Add contact', contact_form('ct'), ok('Add contact','Contact added · portal invite sent if selected'))
    add('dlg-contact-edit', 'Edit contact', contact_form('cte', dict(name='Mahbub Kabir', role='Managing Director', dept='Board', phone='+880 1711 000 412', email='mahbub@meghnaagro.example', portal='Portal admin')) +
        '<p class="text-xs text-muted">Changing portal access takes effect at the contact’s next sign-in and is recorded in the audit log.</p>',
        ok('Save changes','Contact updated'), sub='Meghna Agro Industries Ltd.')
    add('dlg-contact-remove', 'Remove contact?', '<p class="text-sm text-ink">Mahbub Kabir will be marked <strong>Inactive</strong> for Meghna Agro Industries Ltd.</p>' +
        field('Reason *','',kind='select',opts=['Left the company','Changed role','Asked to be removed','Duplicate contact'],id_='ctr-r') +
        note('Their portal access ends now. Past interactions, messages and uploads stay on record, and the contact can be reactivated. If they were the primary contact, choose a new one.', 'warn', 'alert'),
        ok('Remove contact','Contact marked inactive · portal access ended',icon='x',v='danger'), dismiss='Keep contact')
    # service opportunity
    add('dlg-opp-follow', 'Create follow-up', field('Follow-up *','Propose a renewal review of the Delta Foods supply agreement',id_='of-t') +
        g2(field('Owner *','',kind='select',opts=['Sadia Rahman (relationship partner)']+PEOPLE,id_='of-o'), field('Due date *','15 Dec 2026',id_='of-d')) +
        '<p class="text-xs text-muted">Creates a task for the owner, linked to this client. It is internal until someone contacts the client.</p>',
        ok('Create follow-up','Follow-up task created for Sadia Rahman · due 15 Dec'))
    add('dlg-opp-dismiss', 'Dismiss opportunity', field('Reason *','',kind='select',opts=['Already handled','Client not interested','Not relevant for this client','Timing not right — remind me later'],id_='od-r') +
        field('Note','',kind='textarea',id_='od-n') + '<p class="text-xs text-muted">The reason is recorded and used to improve future suggestions.</p>',
        ok('Dismiss','Opportunity dismissed · reason recorded',icon='x'))
    add('dlg-note', 'Add relationship note', field('Note *','',kind='textarea',id_='rn-n') + field('Who can see this','',kind='select',opts=['Team','Partner only'],id_='rn-v'), ok('Save note','Note saved'))
    # ---- knowledge / documents
    add('dlg-link', 'Link to a matter', field('Matter','',kind='select',opts=['MTR-2026-0142 · Shareholder dispute'],id_='lk-m') + field('Why it is relevant','Same transfer restriction and remedy.',kind='textarea',id_='lk-w'), ok('Link','Linked to MTR-2026-0142 · recorded for knowledge reports',icon='link'))
    add('dlg-unlink', 'Remove knowledge link?', '<p class="text-sm text-ink">The item stays in the knowledge library. It is only removed from this matter’s <strong>Linked knowledge</strong> list.</p>' +
        '<p class="text-xs text-muted">The removal is recorded in the matter activity with your name. Past reuse counts are not changed.</p>',
        ok('Remove link','Link removed · recorded in matter activity',icon='x'), sub='MTR-2026-0142 · Shareholder dispute', dismiss='Keep link')
    add('dlg-knowledge', 'Submit to Archive', field('Item','',kind='select',opts=['Written arguments — MTR-2024-0087','Opinion: transfers without consent'],id_='kn-i') + field('Tags','Share transfer, Corporate',id_='kn-t') +
        field('Confidentiality','',kind='select',opts=['Firm-wide','Practice group','Restricted'],id_='kn-c',hint='Client names are hidden in search for restricted items.'), ok('Submit for review','Submitted · knowledge team reviews before it is searchable'))
    add('dlg-kpi', 'KPI definitions', table([('KPI',''),('Formula',''),('Grain',''),('Date basis',''),('Filters','')], [[t1(a), E(f), E(g), E(d), E(fl)] for a, f, g, d, fl in [
        ('Active matters','Matters with status not Closed, Cancelled or Archived','Matter','Today','Practice, lead, client, priority'),
        ('Opened this month','Matters created','Matter','Created date','Practice, lead, source channel'),
        ('Days from request to matter','Median(matter created − intake received)','Matter','Created date','Practice, source channel'),
        ('Older than 180 days','Active matters with age > 180 days','Matter','Today','Practice, lead'),
        ('Overdue tasks','Open tasks with due date before today','Task','Due date','Practice, owner, matter'),
        ('Missing-info turnaround','Median(client response − request sent)','Client action','Response date','Client, practice'),
        ('Workload %','Weighted points ÷ configured capacity','Person · week','Today','Practice, team'),
        ('Compliance overdue','Open obligations with due date before today','Obligation','Due date','Client, owner, type, risk'),
        ('Portal active users','Client users with a login in the period','User · month','Login date','Client'),
        ('Items reused','Knowledge items linked to a matter','Link event','Link date','Type, practice')]], '820px') +
        '<p class="text-xs text-muted">Counts include only records you may open. Definitions are set by the firm and changes are audited.</p>', '', wide=True, dismiss='Close')
    # ---- settings / users
    add('dlg-invite', 'Invite user', '<p class="text-xs font-bold uppercase tracking-wider text-muted">Person</p>' +
        g2(field('Full name *','',ph='e.g. Shirin Akter',id_='iv-n'), field('Work email *','',ph='name@yourfirm.example',id_='iv-e'),
           field('Designation *','',ph='e.g. Associate',id_='iv-d'), field('Practice area *','',kind='select',opts=PRACTICE_NAMES,id_='iv-pa'),
           field('Seniority','',kind='select',opts=['Associate','Senior Associate','Counsel','Senior Counsel','Partner','Researcher','Staff (non-lawyer)'],id_='iv-sn'), field('Start date *','',ph='DD MMM YYYY',id_='iv-sd')) +
        '<p class="mt-2 text-xs font-bold uppercase tracking-wider text-muted">Access</p>' +
        g2(field('Role *','',kind='select',opts=['Associate / Researcher','Lead Counsel','Relationship Partner','Legal Operations','Compliance Officer','Finance viewer','Management (needs approval)','System admin (needs approval)'],id_='iv-r'),
           field('Scope','',kind='select',opts=['Assigned matters','Practice group','Firm-wide (subject to ethical walls)'],id_='iv-s'),
           field('Sign-in','',kind='select',opts=['Password + MFA (required)','Firm SSO'],id_='iv-m'),
           field('Capacity','',kind='select',opts=['Full time · 100 points','80% · 80 points','Part time 60% · 60 points','Part time 50% · 50 points','Not counted (non-lawyer)'],id_='iv-c',hint='Used for workload (Settings → Capacity).')) +
        note('Management and System admin invites need a second administrator to approve before they are sent (SRS FR-102). The invite link works for 7 days.', 'info', 'key'),
        ok('Send invite','Invite sent to the new user · audited',icon='arrow-r'), sub='They set their password, multi-factor sign-in and skills profile when they accept.', wide=True)
    add('dlg-invite-pending', 'Invite pending', dl([('Name','Shirin Akter'),('Email','shirin@yourfirm.example'),('Role','Associate · assigned matters'),('Invited','29 Nov 2026 by Rahman Kabir'),('Expires','6 Dec 2026')], '80px') +
        '<p class="text-xs text-muted">Not accepted yet. Resending makes the old link stop working. Cancelling keeps the record for the audit.</p>' +
        f'<p class="text-xs text-muted">Preview what they see: <a href="#invite-accept" data-close class="font-bold text-accent-text hover:underline">Accept invite screen</a></p>',
        btn('Cancel invite','ghost','md','x',toast='Invite cancelled · link no longer works',close=True) + btn('Edit invite','secondary','md','edit',dialog='dlg-invite') + btn('Resend invite','primary','md','refresh',toast='Invite resent · new link valid for 7 days',close=True), dismiss='Close')
    add('dlg-user', 'User actions', '<ul class="flex flex-col">' + ''.join(f'<li><button type="button" class="w-full flex items-center gap-3 min-h-[44px] px-2 rounded-md text-sm text-ink hover:bg-raised" data-close data-toast="{E(m)}">{ic(i,"w-4 h-4")}{t}</button></li>' for i, t, m in [
        ('edit','Change role or scope','Role change sent for approval'),('key','Reset MFA','MFA reset · user must enrol again'),('lock','Deactivate','User deactivated · matters stay assigned until reassigned')]) + '</ul>')
    add('dlg-roles', 'Edit role permissions', '<p class="text-sm text-muted">Privileged role changes need a second administrator’s approval.</p>' + field('Role','',kind='select',opts=['Associate','Lead Counsel','Legal Operations'],id_='rl-r') +
        field('AI permission','',kind='select',opts=['Draft','Approve','None'],id_='rl-ai'), ok('Submit for approval','Role change submitted for approval'))
    add('dlg-pa-new', 'Add practice area', practice_form('pan'), ok('Add practice area', 'Practice area added · new configuration version'),
        sub='Choose its matter types and the fields a matter needs before it can be created.', wide=True)
    for s, a, t, m in PRACTICE_AREAS:
        add(f'dlg-pa-{s}', f'Edit practice area: {a}', practice_form(f'pa{s[:3]}', a, t, m, edit=True), ok('Save changes', f'{a} updated · new configuration version'),
            sub='Changes apply to new intakes. Existing matters keep their values; every change is versioned and audited.', wide=True)
    add('dlg-config', 'Edit configuration', field('Name','',id_='cf-n') + field('Details','',kind='textarea',id_='cf-d') + '<p class="text-xs text-muted">Configuration changes are versioned and audited.</p>', ok('Save','Configuration saved · new version created'))
    add('dlg-access', 'Request access', field('Why do you need access? *','',kind='textarea',id_='ac-r') + '<p class="text-xs text-muted">The matter lead or an administrator decides. You will not see the record’s details until access is granted.</p>', ok('Send request','Access request sent'))
    add('dlg-backup', 'Use a backup code', field('Backup code','',ph='XXXX-XXXX',id_='bk-c'), ok('Verify','Signed in with a backup code · 7 left','#dashboard'))
    add('dlg-problem', 'Report a problem', field('What happened? *','',kind='textarea',id_='pb-w') + field('Screen','Help and support',id_='pb-s'), ok('Send report','Report sent to your firm administrators'))
    # ---- portal
    add('dlg-p-org', 'Switch organisation', '<fieldset class="flex flex-col gap-2"><legend class="sr-only">Organisations you can see</legend>' + ''.join(
        f'<label class="flex items-start gap-3 p-3 rounded-lg border border-line cursor-pointer min-h-[44px] has-[:checked]:border-accent has-[:checked]:bg-accent-subtle"><input type="radio" name="p-org" class="mt-1 w-5 h-5 accent-[var(--accent)]" {"checked" if i == 0 else ""}>'
        f'<span><span class="block text-[15px] font-bold text-ink">{o}</span><span class="block text-xs text-muted">{d}</span></span></label>' for i, (o, d) in enumerate([
        ('Meghna Agro Industries Ltd.','Client admin · 3 matters'),('Meghna Feeds Ltd.','Portal user · 1 matter')])) + '</fieldset>' +
        '<p class="text-xs text-muted">You only see one organisation’s matters at a time. Shown only to people who are contacts at more than one organisation.</p>',
        ok('Switch','Now showing Meghna Feeds Ltd.','#portal-home',icon='refresh'))
    add('dlg-p-call', 'Book a call', field('Preferred time','',kind='select',opts=['Tomorrow morning','Tomorrow afternoon','Next available'],id_='pc-t') + field('Topic','Hearing preparation',id_='pc-p'), ok('Request call','Call requested · your lawyer will confirm the time'))
    add('dlg-p-invite', 'Invite a colleague', field('Email *','',id_='pi-e') + field('Matters they can see','',kind='select',opts=['All our matters','Shareholder dispute only','Trade licence only'],id_='pi-m'), ok('Send invite','Invite sent · the firm may need to approve'))
    # ---- vendor console (Miaki) — rendered with the vendor accent
    def vadd(*a, **k):
        d.append(modal(*a, **k).replace('class="w-[min(', 'class="vendor w-[min(', 1))
    FIRMS_ = ['Chowdhury Law Chambers','SN&A Legal','Rahman & Partners','Dhaka Corporate Counsel','Karim Associates']
    vadd('dlg-v-account', 'Farhana Urmi', '<ul class="flex flex-col">' + ''.join(f'<li><a href="{h}" data-close class="flex items-center gap-3 min-h-[44px] px-2 rounded-md text-sm text-ink hover:bg-raised">{ic(i,"w-4 h-4")}{t}</a></li>' for i, t, h in [
        ('inbox','My tickets','#vendor-support'),('users','Miaki team','#vendor-team'),('lock','Sign out','#vendor-signin')]) + '</ul>', sub='Support lead · Miaki · MFA on')
    vadd('dlg-v-ticket', 'New support ticket', field('Firm *','',kind='select',opts=FIRMS_,id_='vt-f') + g2(field('Channel','',kind='select',opts=['Phone','Ticket','Live chat'],id_='vt-c'), field('Priority *','',kind='select',opts=[p for p, *_ in SLA],id_='vt-p')) +
         field('Subject *','',id_='vt-s') + field('Details','',kind='textarea',id_='vt-d',hint='Record only what the firm told you. Never record client names or matter details.'), ok('Create ticket','Ticket created · firm admin notified'))
    vadd('dlg-v-call', 'Log a phone call', field('Firm *','',kind='select',opts=FIRMS_,id_='vc-f') + g2(field('Caller','',ph='Name and role',id_='vc-n'), field('Duration','',ph='e.g. 6 min',id_='vc-d')) +
         field('Summary *','',kind='textarea',id_='vc-s') + g2(field('Priority','',kind='select',opts=[p for p, *_ in SLA],id_='vc-p'), field('Outcome','',kind='select',opts=['Create ticket','Resolved on the call'],id_='vc-o')), ok('Save call','Call logged · ticket created'))
    vadd('dlg-v-note', 'Internal note', field('Note','',kind='textarea',id_='vn-n',hint='Visible to Miaki staff only, never to the firm.'), ok('Save note','Internal note added'))
    vadd('dlg-v-escalate', 'Escalate to engineering', field('What engineering needs','Reproducible with ERR-UPL-413 on files over 20 MB.',kind='textarea',id_='ve-w') + field('Severity','',kind='select',opts=['P2 · High','P1 · Critical'],id_='ve-s') +
         '<p class="text-xs text-muted">Engineering gets the ticket and diagnostics only. No firm content is attached.</p>', ok('Escalate','Escalated to engineering · firm told the next update time', icon='alert'))
    vadd('dlg-v-resolve', 'Resolve ticket', field('Resolution summary *','',kind='textarea',id_='vr-s') + '<p class="text-xs text-muted">The firm can reopen within 5 days, then the ticket closes and they are asked to rate the support.</p>', ok('Resolve','Ticket resolved · firm notified'))
    vadd('dlg-v-plan', 'Change plan or seats', field('Firm','',kind='select',opts=FIRMS_,id_='vp-f') + g2(field('Plan','',kind='select',opts=['Core','Professional','Enterprise'],id_='vp-p'), field('Staff seats','15',id_='vp-s'),
         field('Effective','',kind='select',opts=['Next renewal','Immediately (pro-rated)'],id_='vp-e'), field('Add-ons','',kind='select',opts=['None','AI legal intelligence','AI credits 5,000','Storage 100 GB'],id_='vp-a')) +
         '<p class="text-xs text-muted">The firm admin and billing contact are notified. Removing a module hides it; the firm’s data is kept.</p>', ok('Save change','Plan change saved · firm notified · audited'))
    vadd('dlg-v-trial', 'Extend trial or onboarding', g2(field('Extra days','',kind='select',opts=['7','14','30'],id_='vx-d'), field('New end date','24 Dec 2026',id_='vx-e')) + field('Reason *','',kind='textarea',id_='vx-r'), ok('Extend','Extended · firm admin notified'))
    vadd('dlg-v-approve', 'Approve request', '<p class="text-sm text-ink">The request takes effect now and the requester is notified.</p>' +
         field('Note (optional)','',kind='textarea',id_='va-n') + '<p class="text-xs text-muted">You cannot approve a request you made yourself. The decision is recorded in the audit log.</p>',
         ok('Approve','Approved · requester notified · audited'))
    vadd('dlg-v-decline', 'Decline request', field('Reason *','',kind='textarea',id_='vd-r',ph='Why is this declined?') +
         '<p class="text-xs text-muted">The requester sees your reason. The decision is recorded in the audit log.</p>', ok('Decline','Declined · requester notified · audited',icon='x',v='danger'))
    vadd('dlg-v-live', 'Mark firm as live', '<ul class="flex flex-col gap-2">' + checkrow('Firm admin confirmed go-live in writing', None, False) + checkrow('First invoice issued', None, False) + '</ul>', ok('Mark live','Firm is live · billing starts from today'))
    vadd('dlg-v-suspend', 'Suspend firm portal', note('Staff and clients can still sign in and read; nothing new can be created. Data is kept and nothing is deleted.', 'warn') +
         field('Reason *','',kind='select',opts=['Payment overdue (15 days)','Firm request','Security concern'],id_='vsp-r') + field('Message to firm admin','',kind='textarea',id_='vsp-m') +
         '<p class="text-xs text-muted">Needs approval from an Owner. Both actions are audited.</p>', ok('Send for Owner approval','Suspension sent for Owner approval', v='danger', icon='lock'))
    vadd('dlg-v-offboard', 'Start offboarding', note('The firm admin gets 30 days to download a full export from inside their portal. After that, data and backups are deleted within 30 days and a deletion certificate is issued.', 'warn') +
         field('Reason *','',kind='select',opts=['Contract ended','Firm request','Non-payment'],id_='vo-r') + field('Type the firm code to confirm','',ph='CLC',id_='vo-c'), ok('Start offboarding','Offboarding started · 30-day export window open', v='danger', icon='download'))
    vadd('dlg-v-invoice', 'Invoice INV-2026-0132', dl([('Firm','SN&A Legal'),('Period','Q4 2026'),('Lines','60 Enterprise seats × 3 months'),('Amount','BDT 6,30,000'),('Paid','02 Oct · bank transfer')], '80px'), btn('Download PDF','secondary','md','download',toast='Invoice PDF downloaded',close=True))
    vadd('dlg-v-payment', 'Record payment', field('Invoice','',kind='select',opts=['INV-2026-0118 · Karim Associates','INV-2026-0141 · Chowdhury Law Chambers'],id_='vy-i') + g2(field('Amount','BDT 22,500',id_='vy-a'), field('Method','',kind='select',opts=['Bank transfer','Card','Cheque'],id_='vy-m')) +
         field('Reference','',id_='vy-r'), ok('Record payment','Payment recorded · invoice marked Paid'))
    vadd('dlg-v-incident', 'Update component status', g2(field('Component','',kind='select',opts=['AI services','Firm workspaces','Client portals','Email notifications','File storage and scanning'],id_='vi-c'), field('Status','',kind='select',opts=['Degraded','Partial outage','Major outage','Operational'],id_='vi-s')) +
         field('Message firms will see','Drafts take longer than usual. We are working on it.',kind='textarea',id_='vi-m'), ok('Publish update','Status updated · banner shown to all firm workspaces'))
    vadd('dlg-v-maint', 'Schedule maintenance', g2(field('Date *','',ph='DD MMM YYYY',id_='vm-d'), field('Window *','23:00–23:30 BST',id_='vm-w')) + field('What is affected','',kind='textarea',id_='vm-a') +
         '<p class="text-xs text-muted">Firm admins are told at least 72 hours ahead, by email and in-app banner.</p>', ok('Schedule','Maintenance scheduled · firms notified'))
    vadd('dlg-v-announce', 'New announcement', field('Title *','',id_='va-t') + field('Message *','',kind='textarea',id_='va-m') + g2(field('Audience','',kind='select',opts=['All firm admins','All firm staff','Firms on a plan…'],id_='va-a'), field('Type','',kind='select',opts=['Release note','Maintenance','Policy'],id_='va-y')),
         ok('Publish','Announcement published to firm workspaces'))
    vadd('dlg-v-staff', 'Staff actions', '<ul class="flex flex-col">' + ''.join(f'<li><button type="button" class="w-full flex items-center gap-3 min-h-[44px] px-2 rounded-md text-sm text-ink hover:bg-raised" data-close data-toast="{E(m)}">{ic(i,"w-4 h-4")}{t}</button></li>' for i, t, m in [
        ('edit','Change role','Role change sent for Owner approval'),('key','Reset MFA','MFA reset · staff must enrol again'),('lock','Deactivate','Staff deactivated · open tickets reassigned')]) + '</ul>')
    vadd('dlg-v-invite', 'Invite Miaki staff', g2(field('Email *','',ph='name@miaki.example',id_='vv-e'), field('Role *','',kind='select',opts=['Support agent','Support lead','Onboarding manager','Billing','Engineering','Owner'],id_='vv-r')) +
         '<p class="text-xs text-muted">MFA is required at first sign-in. No role can open firm content.</p>', ok('Send invite','Invite sent · audited', icon='arrow-r'))
    # ---- firm side: talking to Miaki
    add('dlg-ticket', f'New ticket for {VENDOR} support', g2(field('Category','',kind='select',opts=['Something is not working','Question','Billing or plan','Feature request'],id_='ft-c'), field('Priority *','',kind='select',opts=[p for p, *_ in SLA][::-1],id_='ft-p',hint='P1 only if the platform is down for your firm.')) +
        field('Subject *','',id_='ft-s') + field('What happened?','',kind='textarea',id_='ft-d',hint='Include the error reference if you saw one (e.g. ERR-UPL-413).') +
        dropzone('Attach screenshots (optional)','Remove or blur client names and matter details first', 'ft-f') +
        note(f'{VENDOR} cannot see your matters, clients or documents, and will never ask for them.', 'info', 'lock'), ok('Create ticket',f'Ticket created · {VENDOR} will reply within the response target', icon='arrow-r'))
    add('dlg-chat', f'Live chat with {VENDOR} support', '<div class="flex items-center gap-2">' + badge('Online','ok') + '<span class="text-xs text-muted">Usually answers in 2 minutes · Sunday–Thursday, 09:00–18:00</span></div>'
        '<ol class="flex flex-col gap-2 p-3 rounded-md bg-raised min-h-[160px]" aria-label="Chat"><li class="text-sm text-ink"><span class="text-xs text-muted block">Nabila · Miaki · now</span>Hi! What can I help you with?</li></ol>' +
        field('Message','',ph='Type your question…',kind='textarea',id_='fc-m',hint='Do not share client names or matter details in chat.'),
        btn('Send','primary','md','arrow-r',toast='Message sent · Nabila is typing…') + btn('Email me the transcript','ghost','md',toast='Transcript will be emailed when the chat ends'))
    add('dlg-pstatus', 'Platform status', '<ul class="flex flex-col gap-2">' + ''.join(f'<li class="flex items-center gap-3 text-sm"><span class="flex-1 text-ink">{c}</span>{badge(s, t)}</li>' for c, s, t in [
        ('Firm workspace','Operational','ok'),('Client portal','Operational','ok'),('AI services','Degraded','warn'),('Email notifications','Operational','ok'),('File storage','Operational','ok')]) + '</ul>'
        '<p class="text-xs text-muted">Next maintenance: Fri 4 Dec, 23:00–23:30 BST.</p>')
    add('dlg-export-data', 'Request full data export', '<p class="text-sm text-muted">We prepare a complete export of your firm’s matters, clients, documents and settings inside your portal. Only firm administrators can download it, for 7 days.</p>' +
        field('Format','',kind='select',opts=['Documents + CSV/JSON data','Documents only'],id_='fx-f') + '<p class="text-xs text-muted">The request is recorded in your audit log. Miaki staff cannot access the export.</p>',
        ok('Request export','Export requested · firm admins will be notified when it is ready', icon='download'))
    from screens_e import past_case_dialogs
    from screens_d import doc_dialogs
    from screens_b import ob_dialogs
    return "".join(d) + past_case_dialogs() + doc_dialogs() + ob_dialogs()
