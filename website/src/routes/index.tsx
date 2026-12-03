import { createFileRoute } from '@tanstack/react-router'

import { AppStoreCta } from '../components/AppStoreCta'
import { PageShell } from '../components/Layout'
import { FEATURES } from '../lib/site'

export const Route = createFileRoute('/')({
  head: () => ({
    meta: [
      { title: 'BabyMeter — Growth & Milestone Tracker for Baby\u2019s First Years' },
      {
        name: 'description',
        content:
          'Track your baby\u2019s growth, milestones, and precious moments with a warm, private app grounded in pediatric guidance. No account, no ads, no subscriptions.',
      },
      { property: 'og:title', content: 'BabyMeter — Growth & Milestone Tracker' },
      {
        property: 'og:description',
        content:
          'A warm, private baby growth and milestone tracker for first-time parents — grounded in pediatric guidance.',
      },
    ],
  }),
  component: Home,
})

function Home() {
  return (
    <PageShell>
      <Hero />
      <TrustStrip />
      <Features />
      <Pricing />
      <ClosingCta />
    </PageShell>
  )
}

function Hero() {
  return (
    <section className='overflow-hidden bg-gradient-to-br from-[#FFF0DF] via-[#FFF7F0] to-[#F3EAFB]'>
      <div className='mx-auto grid max-w-6xl items-center gap-12 px-6 py-20 sm:py-28 lg:grid-cols-2'>
        <div>
          <span className='inline-flex items-center gap-2 rounded-full bg-white px-4 py-1.5 text-xs font-semibold tracking-wide text-[#4F664F] shadow-sm'>
            🌱 Grounded in pediatric guidance
          </span>
          <h1 className='mt-6 font-serif text-4xl leading-tight text-[#291F24] sm:text-5xl'>
            Every milestone, gently kept.
          </h1>
          <p className='mt-5 max-w-md text-lg text-[#291F24]/70'>
            BabyMeter helps first-time parents track growth, log milestones, and celebrate the small
            moments — without the overwhelm, the ads, or the account signup.
          </p>
          <div className='mt-8'>
            <AppStoreCta id='download' large />
          </div>
          <p className='mt-6 text-sm text-[#291F24]/50'>
            Private by design — everything stays on your phone.
          </p>
        </div>
        <HeroVisual />
      </div>
    </section>
  )
}

function HeroVisual() {
  return (
    <div className='relative mx-auto flex h-80 w-full max-w-sm items-center justify-center sm:h-96'>
      <div className='absolute h-72 w-72 rounded-[3rem] bg-gradient-to-br from-[#FF826B]/25 to-[#9987D1]/25 blur-2xl sm:h-80 sm:w-80' />
      <div className='relative flex h-64 w-64 flex-col items-center justify-center gap-4 rounded-[2.5rem] bg-white p-8 shadow-2xl shadow-[#291F24]/10 sm:h-72 sm:w-72'>
        <img
          src='/app-icon.png'
          alt='BabyMeter app icon'
          className='h-24 w-24 rounded-[1.4rem] shadow-lg'
        />
        <div className='w-full space-y-2'>
          <div className='h-2 w-3/4 rounded-full bg-[#FF826B]/25' />
          <div className='h-2 w-full rounded-full bg-[#82A887]/30' />
          <div className='h-2 w-1/2 rounded-full bg-[#9987D1]/30' />
        </div>
      </div>
      <div className='absolute -bottom-3 -right-2 rounded-2xl bg-white px-4 py-3 text-sm font-semibold text-[#4F664F] shadow-xl shadow-[#291F24]/10'>
        🎉 First smile logged!
      </div>
    </div>
  )
}

function TrustStrip() {
  const points = [
    {
      label: 'Nelson Essentials of Pediatrics',
      detail: 'every milestone age is sourced, never invented',
    },
    { label: 'No account required', detail: 'set up your baby\u2019s profile in under a minute' },
    { label: '100% on-device', detail: 'no ads, no data sharing, no cloud sync' },
  ]
  return (
    <section className='border-y border-[#291F24]/8 bg-white'>
      <div className='mx-auto grid max-w-6xl gap-8 px-6 py-10 sm:grid-cols-3'>
        {points.map((point) => (
          <div key={point.label}>
            <p className='font-serif text-base font-semibold text-[#291F24]'>{point.label}</p>
            <p className='mt-1 text-sm text-[#291F24]/60'>{point.detail}</p>
          </div>
        ))}
      </div>
    </section>
  )
}

function Features() {
  return (
    <section className='mx-auto max-w-6xl px-6 py-24'>
      <div className='mx-auto max-w-2xl text-center'>
        <h2 className='font-serif text-3xl text-[#291F24] sm:text-4xl'>
          Everything a new parent actually needs
        </h2>
        <p className='mt-4 text-[#291F24]/65'>
          No overwhelming feature lists — just the tools that help you understand and celebrate this
          stage, one day at a time.
        </p>
      </div>
      <div className='mt-14 grid gap-6 sm:grid-cols-2 lg:grid-cols-3'>
        {FEATURES.map((feature) => (
          <FeatureCard key={feature.title} {...feature} />
        ))}
      </div>
    </section>
  )
}

function FeatureCard({ icon, title, body }: { icon: string; title: string; body: string }) {
  return (
    <div className='rounded-3xl border border-[#291F24]/8 bg-white p-6 shadow-sm transition hover:-translate-y-1 hover:shadow-md'>
      <div className='flex h-11 w-11 items-center justify-center rounded-2xl bg-[#FFF1E4] text-xl'>
        {icon}
      </div>
      <h3 className='mt-4 font-serif text-lg font-semibold text-[#291F24]'>{title}</h3>
      <p className='mt-2 text-sm leading-relaxed text-[#291F24]/65'>{body}</p>
    </div>
  )
}

function Pricing() {
  return (
    <section className='bg-[#F3EAFB]/60'>
      <div className='mx-auto max-w-4xl px-6 py-24 text-center'>
        <h2 className='font-serif text-3xl text-[#291F24] sm:text-4xl'>
          One gentle price. No subscriptions, ever.
        </h2>
        <p className='mx-auto mt-4 max-w-xl text-[#291F24]/65'>
          Try every feature free for 3 days, then unlock lifetime access with a single one-time
          purchase — yours to keep for every baby you add, forever.
        </p>
        <div className='mx-auto mt-10 max-w-sm rounded-3xl border border-[#9987D1]/25 bg-white p-8 shadow-lg shadow-[#291F24]/5'>
          <p className='text-sm font-semibold uppercase tracking-wide text-[#9987D1]'>
            Lifetime Access
          </p>
          <p className='mt-3 font-serif text-4xl font-semibold text-[#291F24]'>$9.99</p>
          <p className='mt-1 text-sm text-[#291F24]/55'>one time · after a free 3-day trial</p>
          <ul className='mt-6 space-y-2 text-left text-sm text-[#291F24]/70'>
            <li>✓ Full milestone library across every age & domain</li>
            <li>✓ Growth charts with reference curves</li>
            <li>✓ Nutrition & weaning guide</li>
            <li>✓ Ask the Nurse, grounded answers</li>
            <li>✓ Growth Story monthly recaps</li>
          </ul>
        </div>
      </div>
    </section>
  )
}

function ClosingCta() {
  return (
    <section className='mx-auto max-w-4xl px-6 py-24 text-center'>
      <h2 className='font-serif text-3xl text-[#291F24] sm:text-4xl'>
        Start keeping the moments that matter.
      </h2>
      <p className='mx-auto mt-4 max-w-md text-[#291F24]/65'>
        BabyMeter is free to try — no account, no credit card, just a gentle place to track your
        baby's first years.
      </p>
      <div className='mt-8 flex justify-center'>
        <AppStoreCta large />
      </div>
    </section>
  )
}
