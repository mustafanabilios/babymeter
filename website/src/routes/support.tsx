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
    a: 'No. BabyMeter works entirely on your device with no sign-in required. Just add your baby and start tracking.',
  },
  {
    q: 'Will I lose my data if I delete the app?',
    a: 'Since everything is stored locally on your phone, uninstalling the app removes its data. We recommend keeping regular iPhone backups on so your data is protected the same way your other apps are.',
  },
  {
    q: 'Can I track more than one baby?',
    a: 'Yes — add as many babies as you need from the dashboard or Settings, each with their own theme, timeline, and progress view.',
  },
  {
    q: 'How does the free trial work?',
    a: 'Every new install includes a free 3-day trial of the full app. Afterward, a single one-time purchase unlocks lifetime access — no subscriptions.',
  },
  {
    q: 'Is the milestone information medical advice?',
    a: 'BabyMeter grounds every milestone and age range in pediatric reference material and always frames concerns as something to "mention at your next checkup." It is meant to support — not replace — guidance from your pediatrician.',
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
