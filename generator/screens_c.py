from kit import *

def proto_bar():
    return (f'<div data-proto class="flex flex-wrap items-center gap-3 p-3 rounded-lg bg-surface border border-line"><span class="text-sm text-muted flex-1">Prototype views outside the firm workspace</span>'
            f'{btn("Firm workspace","secondary","sm","home","#dashboard")}{btn("Client portal","secondary","sm","phone","#portal")}{btn("Miaki console","secondary","sm","globe","#platform")}</div>')
