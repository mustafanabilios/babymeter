// Central place for content that mirrors the real app, so copy stays consistent
// across the marketing pages without duplicating strings everywhere.

export const APP_NAME = 'BabyMeter'
export const APP_TAGLINE = 'Growth & Milestone Tracker'
export const SUPPORT_EMAIL = 'support@babymeter-app.com' // TODO: confirm the real inbox to monitor

// The app has not shipped to the App Store yet (still in review prep), so the
// primary CTA is a "coming soon" state rather than a live link. Swap this once
// the listing is approved and public.
export const APP_STORE_URL: string | null = null

export const FEATURES = [
  {
    icon: '📈',
    title: 'Growth charts that make sense',
    body: 'Log weight, height, and head circumference and watch them plotted against trusted reference curves — no spreadsheets, no guesswork.',
  },
  {
    icon: '🧸',
    title: 'A milestone library grounded in pediatrics',
    body: 'Every milestone, age, and "mention at your next checkup" flag is sourced from Nelson Essentials of Pediatrics — never invented, never alarmist.',
  },
  {
    icon: '💬',
    title: 'Ask the Nurse',
    body: 'Type a question like "should she be crawling by now?" and get a warm, grounded answer pulled straight from the milestone data — no black-box AI guesses.',
  },
  {
    icon: '🥣',
    title: 'Nutrition & weaning guide',
    body: 'Stage-by-stage feeding guidance so mealtime decisions feel confident instead of stressful.',
  },
  {
    icon: '📸',
    title: 'Growth Story recaps',
    body: 'Monthly recap cards turn logged moments and photos into a shareable keepsake of the year.',
  },
  {
    icon: '👶',
    title: 'Built for more than one baby',
    body: 'Twins, siblings, or a growing family — each baby gets their own theme, timeline, and progress at a glance.',
  },
]
