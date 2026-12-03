/** Legal Ops Platform — design tokens (white-label). Colours are CSS variables so each firm can rebrand at runtime. */
module.exports = {
  content: ['./dist/**/*.html'],
  theme: {
    extend: {
      colors: {
        canvas: 'var(--canvas)', surface: 'var(--surface)', raised: 'var(--raised)', hover: 'var(--hover)',
        line: 'var(--line)', 'line-strong': 'var(--line-strong)',
        ink: 'var(--ink)', muted: 'var(--muted)',
        accent: { DEFAULT: 'var(--accent)', hover: 'var(--accent-hover)', subtle: 'var(--accent-subtle)', text: 'var(--accent-text)', on: 'var(--accent-on)' },
        side: { DEFAULT: 'var(--side)', ink: 'var(--side-ink)', muted: 'var(--side-muted)', line: 'var(--side-line)', active: 'var(--side-active)', 'active-ink': 'var(--side-active-ink)' },
        ok: { DEFAULT: 'var(--ok)', bg: 'var(--ok-bg)' }, warn: { DEFAULT: 'var(--warn)', bg: 'var(--warn-bg)' },
        bad: { DEFAULT: 'var(--bad)', bg: 'var(--bad-bg)' }, info: { DEFAULT: 'var(--info)', bg: 'var(--info-bg)' },
        ai: { DEFAULT: 'var(--ai)', bg: 'var(--ai-bg)' },
        violet: 'var(--violet)', rose: 'var(--rose)',
      },
      fontFamily: { display: ['Inter', 'system-ui', 'sans-serif'], sans: ['Inter', 'system-ui', 'sans-serif'] },
      borderRadius: { sm: '6px', md: '8px', lg: '12px', xl: '16px' },
    },
  },
};
