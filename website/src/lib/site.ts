// Central place for content that mirrors the real app, so copy stays consistent
// across the marketing pages without duplicating strings everywhere.

export const APP_NAME = 'BabyMeter'
export const APP_TAGLINE = 'Growth & Milestone Tracker'
export const SUPPORT_EMAIL = 'support@babymeter-app.com' // TODO: confirm the real inbox to monitor

// The app has not shipped to the App Store yet (still in review prep), so the
// primary CTA is a "coming soon" state rather than a live link. Swap this once
// the listing is approved and public.
export const APP_STORE_URL: string | null = 'https://apps.apple.com/app/id6804593309'

export const FEATURES = [
  {
    icon: '🌙',
    title: '"Is this normal?" at 3 a.m.',
    body: 'Calm answers for the age your baby is right now, with clear signs for when to call the doctor. Based on CDC, AAP and WHO guidance, written by a pediatrician. Warning signs are always free.',
  },
  {
    icon: '🧸',
    title: 'Milestones, celebrated',
    body: 'The CDC "Learn the Signs. Act Early." checklists from 2 months to 3 years, with a small celebration each time your baby gets there.',
  },
  {
    icon: '🦷',
    title: 'Every tooth, with its date',
    body: 'Tap a tooth on the chart to save the day it came through, and see which teeth usually come next.',
  },
  {
    icon: '📖',
    title: 'Firsts and moments, kept like a story',
    body: 'First smile, first steps, first Eid: each first plays full screen, moments play like stories, and the whole year becomes a poster you can print.',
  },
  {
    icon: '👨‍👩‍👧',
    title: 'Mum and Dad on one timeline',
    body: 'Send one invite link. You both see and add to the same baby, and get a note when the other adds something.',
  },
  {
    icon: '🧩',
    title: 'A new play idea every day',
    body: 'Short activities for talking, moving, feelings and thinking, picked for your baby\u2019s age.',
  },
]
