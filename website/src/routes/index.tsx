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
          'The calm baby app made by a pediatrician: know what\u2019s normal for your baby\u2019s age, follow milestones and teeth, and keep every first like a story. No ads, no account.',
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
      label: 'Made by a pediatrician',
      detail: 'based on CDC, AAP and WHO guidance, with the sources in the app',
    },
    { label: 'No account required', detail: 'set up your baby\u2019s profile in under a minute' },
    { label: 'Private by design', detail: 'your iPhone and your own iCloud. No ads, no tracking' },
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
          Free to start. Plus when you want it all.
        </h2>
        <p className='mx-auto mt-4 max-w-xl text-[#291F24]/65'>
          The daily log, milestones up to your baby's age, the essential answers and every warning
          sign are free. BabyMeter Plus unlocks the rest, yearly with a free week, monthly, or once
          for life.
        </p>
        <div className='mx-auto mt-10 max-w-sm rounded-3xl border border-[#9987D1]/25 bg-white p-8 shadow-lg shadow-[#291F24]/5'>
          <p className='text-sm font-semibold uppercase tracking-wide text-[#9987D1]'>
            BabyMeter Plus
          </p>
          <p className='mt-3 font-serif text-4xl font-semibold text-[#291F24]'>1 week free</p>
          <p className='mt-1 text-sm text-[#291F24]/55'>then yearly, monthly or lifetime · prices in the App Store</p>
          <ul className='mt-6 space-y-2 text-left text-sm text-[#291F24]/70'>
            <li>✓ Milestones for every age, with notes</li>
            <li>✓ The full "Is this normal?" guide</li>
            <li>✓ WHO growth percentiles</li>
            <li>✓ Family sharing with your partner</li>
            <li>✓ Unlimited photo memories, the photo widget and every poster style</li>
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
