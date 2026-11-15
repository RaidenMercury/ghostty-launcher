/** @type {import('tailwindcss').Config} */
export default {
  content: [
    "./index.html",
    "./src/**/*.{js,ts,jsx,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        obsidian: {
          950: 'var(--bg-void, #0c0e12)',
          900: 'var(--bg-surface, #12151b)',
          850: 'var(--bg-card, #171b23)',
          800: 'var(--bg-elevated, #1d222c)',
        },
        amethyst: {
          600: 'rgb(var(--accent-rgb, 16, 185, 129))',
          500: 'rgb(var(--accent-rgb, 16, 185, 129))',
          400: 'rgb(var(--accent-rgb, 16, 185, 129))',
          300: 'rgb(var(--accent-rgb, 16, 185, 129))',
        },
        spectral: {
          500: '#38bdf8',
          400: '#7dd3fc',
        },
        ghost: {
          50: '#f4f6f9',
          100: '#e2e7ef',
          200: '#b6c0cf',
          300: '#8b97aa',
          400: '#5e697a',
        },
      },
      fontFamily: {
        sans: ['var(--font-ui, "Inter")', 'system-ui', '-apple-system', 'sans-serif'],
        display: ['var(--font-ui, "Inter")', 'system-ui', 'sans-serif'],
        pixel: ['"Minecraft"', '"Silkscreen"', 'system-ui', 'sans-serif'],
        mono: ['"JetBrains Mono"', 'ui-monospace', 'SFMono-Regular', 'Menlo', 'monospace'],
      },
      borderRadius: {
        panel: '8px',
        surface: '6px',
        control: '6px',
      },
    },
  },
  plugins: [],
};
