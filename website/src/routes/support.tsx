import { createFileRoute } from '@tanstack/react-router'

import { PageShell } from '../components/Layout'
import { APP_NAME, SUPPORT_EMAIL } from '../lib/site'

export const Route = createFileRoute('/support')({
  head: () => ({
    meta: [
      { title: `Support — ${APP_NAME}` },
      {
        name: 'description',
        content: `Get help with ${APP_NAME} — questions, feedback, and troubleshooting.`,
      },
      { property: 'og:title', content: `Support — ${APP_NAME}` },
      {
        property: 'og:description',
        content: `Get help with ${APP_NAME} — questions, feedback, and troubleshooting.`,
      },
    ],
  }),
  component: SupportPage,
})

const FAQS = [
  {
    q: 'Do I need to create an account?',
    a: 'No. Add your baby and start. Sign in with Apple is optional and only keeps your first name on your iPhone. You can delete it any time in Settings → Delete account.',
  },
  {
    q: 'Will I lose my data if I delete the app or change phones?',
    a: "No, as long as iCloud is on. BabyMeter keeps your baby's data in your own private iCloud, so it comes back when you reinstall or sign in on a new iPhone.",
  },
  {
    q: 'How do Mum and Dad share one timeline?',
    a: 'With BabyMeter Plus, open Settings → Family → Send the invite link. Whoever opens it joins the same baby, and each of you gets a note when the other adds a moment, a first or a tooth.',
  },
  {
    q: 'Can I track more than one baby?',
    a: 'Yes. Add another baby from Settings with BabyMeter Plus.',
  },
  {
    q: 'What is BabyMeter Plus, and how do I cancel?',
    a: 'Plus unlocks the full guide, every milestone age, growth percentiles, family sharing, unlimited photo memories, the photo widget and every poster style. It is available yearly (with a free trial), monthly or as a one-time lifetime purchase. Subscriptions renew until you cancel them in your iPhone Settings → your name → Subscriptions.',
  },
  {
    q: 'Is the information medical advice?',
    a: 'No. BabyMeter is made by a pediatrician and based on CDC, AAP and WHO guidance, but it gives general information and does not diagnose. If you are worried about your baby, call your doctor. In an emergency, call your local emergency number.',
  },
]

function SupportPage() {
  return (
    <PageShell>
      <article className='mx-auto max-w-3xl px-6 py-20'>
        <h1 className='font-serif text-4xl text-[#291F24]'>Support</h1>
        <p className='mt-4 text-[#291F24]/70'>
          Have a question, found a bug, or want to suggest a feature? We'd love to hear from you.
        </p>

        <div className='mt-8 rounded-3xl border border-[#291F24]/8 bg-white p-6 shadow-sm'>
          <p className='font-serif text-lg font-semibold text-[#291F24]'>Contact us</p>
          <p className='mt-2 text-sm text-[#291F24]/65'>
            The fastest way to reach us is by email. We try to reply within a couple of days.
          </p>
          <a
            href={`mailto:${SUPPORT_EMAIL}`}
            className='mt-4 inline-flex items-center gap-2 rounded-full bg-[#FF826B] px-5 py-2.5 text-sm font-semibold text-white shadow-sm transition hover:bg-[#f5735b]'
          >
            {SUPPORT_EMAIL}
          </a>
        </div>

        <h2 className='mt-14 font-serif text-2xl text-[#291F24]'>Frequently asked questions</h2>
        <div className='mt-6 space-y-6'>
          {FAQS.map((faq) => (
            <div key={faq.q} className='border-b border-[#291F24]/8 pb-6'>
              <p className='font-semibold text-[#291F24]'>{faq.q}</p>
              <p className='mt-2 text-sm leading-relaxed text-[#291F24]/65'>{faq.a}</p>
            </div>
          ))}
        </div>
      </article>
    </PageShell>
  )
}
