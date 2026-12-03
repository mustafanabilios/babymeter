import { createFileRoute } from '@tanstack/react-router'

import { PageShell } from '../components/Layout'
import { APP_NAME, SUPPORT_EMAIL } from '../lib/site'

export const Route = createFileRoute('/privacy')({
  head: () => ({
    meta: [
      { title: `Privacy Policy — ${APP_NAME}` },
      {
        name: 'description',
        content: `How ${APP_NAME} handles your family's data: everything stays on your device, nothing is sold or shared.`,
      },
      { property: 'og:title', content: `Privacy Policy — ${APP_NAME}` },
      {
        property: 'og:description',
        content: `${APP_NAME} stores everything locally on your device. No accounts, no ad tracking, no data sharing.`,
      },
    ],
  }),
  component: PrivacyPage,
})

function PrivacyPage() {
  return (
    <PageShell>
      <article className='mx-auto max-w-3xl px-6 py-20'>
        <h1 className='font-serif text-4xl text-[#291F24]'>Privacy Policy</h1>
        <p className='mt-3 text-sm text-[#291F24]/55'>Last updated {new Date().getFullYear()}</p>

        <p className='mt-8 text-[#291F24]/75'>
          {APP_NAME} was built on a simple principle: your baby's growth and milestones are your
          family's private story. This policy explains exactly what the app does — and does not — do
          with your information.
        </p>

        <Section title='What stays on your device'>
          <p>
            Every baby profile, growth measurement, milestone entry, photo memory, teething record,
            and note you add in {APP_NAME} is stored locally on your iPhone using Apple's on-device
            database. None of it is uploaded to us, synced to a cloud server, or shared with any
            third party. There is no account or sign-in, so we never collect a name, email address,
            or phone number tied to your data.
          </p>
        </Section>

        <Section title='Ask the Nurse'>
          <p>
            The "Ask the Nurse" feature answers questions using milestone content bundled inside the
            app itself. It does not send your question or your baby's information to any external AI
            service or server — the matching and answers all happen on your device.
          </p>
        </Section>

        <Section title='Photos access'>
          <p>
            If you choose to export a Growth Story card or a photo memory, {APP_NAME} asks for
            permission to save that image to your Photos library. The app only writes the image you
            explicitly export — it never reads or browses your existing photo library.
          </p>
        </Section>

        <Section title='Notifications'>
          <p>
            If you turn on milestone reminders, {APP_NAME} schedules local notifications directly on
            your device using Apple's notification system. These reminders are generated and
            delivered entirely on-device and are never routed through a remote push server.
          </p>
        </Section>

        <Section title='Payments'>
          <p>
            Lifetime unlock purchases are processed entirely by Apple through the App Store's In-App
            Purchase system. {APP_NAME} never sees or stores your payment details — Apple handles
            billing according to its own privacy policy.
          </p>
        </Section>

        <Section title='No ads, no analytics, no tracking'>
          <p>
            {APP_NAME} does not contain third-party advertising SDKs, analytics trackers, or
            attribution frameworks. We don't know who you are, and we like it that way.
          </p>
        </Section>

        <Section title='Deleting your data'>
          <p>
            Because everything lives only on your device, deleting a baby's profile inside the app
            (or deleting the app itself) permanently removes that data. We have no copy to delete on
            our end, because we never had one.
          </p>
        </Section>

        <Section title='Changes to this policy'>
          <p>
            If {APP_NAME} ever changes how it handles data — for example, by adding an optional
            cloud backup — this page will be updated first, and the change will always be optional
            and clearly explained in the app.
          </p>
        </Section>

        <Section title='Contact'>
          <p>
            Questions about this policy? Reach us at{' '}
            <a href={`mailto:${SUPPORT_EMAIL}`} className='text-[#4F664F] underline'>
              {SUPPORT_EMAIL}
            </a>
            .
          </p>
        </Section>
      </article>
    </PageShell>
  )
}

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section className='mt-10'>
      <h2 className='font-serif text-xl font-semibold text-[#291F24]'>{title}</h2>
      <div className='mt-3 space-y-3 leading-relaxed text-[#291F24]/70'>{children}</div>
    </section>
  )
}
