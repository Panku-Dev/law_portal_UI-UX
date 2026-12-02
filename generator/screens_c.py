from kit import *

def proto_bar():
    """Prototype-only switcher (not product UI). Below 640 px the label takes its own line and the buttons share
    the row below in equal columns (44 px tall), so nothing squeezes the label into a one-word column."""
    b = 'flex-1 min-w-[120px] max-sm:h-11 sm:flex-none'
    return (f'<div data-proto class="flex flex-wrap items-center gap-x-3 gap-y-2 p-3 rounded-lg bg-surface border border-line"><span class="basis-full sm:basis-0 sm:flex-1 sm:min-w-[180px] text-sm text-muted">Prototype views outside the firm workspace</span>'
            f'{btn("Firm workspace","secondary","sm","home","#dashboard",extra=b)}{btn("Client portal","secondary","sm","phone","#portal",extra=b)}{btn("Miaki console","secondary","sm","globe","#platform",extra=b)}</div>')
