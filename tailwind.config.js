/** @type {import('tailwindcss').Config} */
export default {
  darkMode: ['class'],
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  theme: {
    extend: {
      colors: {
        border: 'hsl(var(--border))',
        input: 'hsl(var(--input))',
        ring: 'hsl(var(--ring))',
        background: 'hsl(var(--background))',
        foreground: 'hsl(var(--foreground))',
        primary: {
          DEFAULT: 'hsl(var(--primary))',
          foreground: 'hsl(var(--primary-foreground))',
        },
        secondary: {
          DEFAULT: 'hsl(var(--secondary))',
          foreground: 'hsl(var(--secondary-foreground))',
        },
        destructive: {
          DEFAULT: 'hsl(var(--destructive))',
          foreground: 'hsl(var(--destructive-foreground))',
        },
        success: {
          DEFAULT: 'hsl(var(--success))',
          foreground: 'hsl(var(--success-foreground))',
        },
        warning: {
          DEFAULT: 'hsl(var(--warning))',
          foreground: 'hsl(var(--warning-foreground))',
        },
        muted: {
          DEFAULT: 'hsl(var(--muted))',
          foreground: 'hsl(var(--muted-foreground))',
        },
        accent: {
          DEFAULT: 'hsl(var(--accent))',
          foreground: 'hsl(var(--accent-foreground))',
        },
        card: {
          DEFAULT: 'hsl(var(--card))',
          foreground: 'hsl(var(--card-foreground))',
        },
        popover: {
          DEFAULT: 'hsl(var(--popover))',
          foreground: 'hsl(var(--popover-foreground))',
        },
        navy: {
          DEFAULT: 'hsl(var(--navy))',
          deep: 'hsl(var(--navy-deep))',
          soft: 'hsl(var(--navy-soft))',
          ink: 'hsl(var(--navy-ink))',
        },
        gold: {
          DEFAULT: 'hsl(var(--gold))',
          light: 'hsl(var(--gold-light))',
          dark: 'hsl(var(--gold-dark))',
        },
        cream: {
          DEFAULT: 'hsl(var(--cream))',
          deep: 'hsl(var(--cream-deep))',
        },
      },
      fontFamily: {
        sans: ['"IBM Plex Sans Arabic"', 'ui-sans-serif', 'sans-serif'],
        display: ['"El Messiri"', '"Fraunces"', 'serif'],
        serif: ['"Fraunces"', 'Georgia', 'serif'],
      },
      borderRadius: {
        lg: 'var(--radius)',
        xl: 'calc(var(--radius) + 0.25rem)',
        '2xl': 'calc(var(--radius) + 0.6rem)',
        '3xl': 'calc(var(--radius) + 1rem)',
      },
      boxShadow: {
        soft: '0 10px 40px -18px hsl(var(--navy) / 0.28)',
        card: '0 24px 60px -32px hsl(var(--navy) / 0.35), 0 2px 8px -4px hsl(var(--navy) / 0.12)',
        gold: '0 14px 38px -16px hsl(var(--gold) / 0.55)',
        'gold-sm': '0 8px 22px -12px hsl(var(--gold) / 0.6)',
        inset: 'inset 0 1px 0 0 hsl(var(--gold-light) / 0.18)',
      },
      keyframes: {
        'eva-rise': {
          '0%': { opacity: '0', transform: 'translateY(20px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        'eva-fade': {
          '0%': { opacity: '0' },
          '100%': { opacity: '1' },
        },
        'eva-float': {
          '0%, 100%': { transform: 'translateY(0) rotate(-1.5deg)' },
          '50%': { transform: 'translateY(-12px) rotate(1.5deg)' },
        },
        'eva-shimmer': {
          '0%': { backgroundPosition: '-200% 0' },
          '100%': { backgroundPosition: '200% 0' },
        },
        'eva-pulse-ring': {
          '0%': { transform: 'scale(0.95)', opacity: '0.7' },
          '70%': { transform: 'scale(1.25)', opacity: '0' },
          '100%': { transform: 'scale(1.25)', opacity: '0' },
        },
      },
      animation: {
        'eva-rise': 'eva-rise 0.7s cubic-bezier(0.22, 1, 0.36, 1) both',
        'eva-fade': 'eva-fade 0.5s ease-out both',
        'eva-float': 'eva-float 7s ease-in-out infinite',
        'eva-shimmer': 'eva-shimmer 5s linear infinite',
        'eva-pulse-ring': 'eva-pulse-ring 2.4s cubic-bezier(0.2, 0.6, 0.4, 1) infinite',
      },
    },
  },
  plugins: [],
};
