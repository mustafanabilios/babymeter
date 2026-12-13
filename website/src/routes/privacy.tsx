import { createFileRoute } from '@tanstack/react-router'

import { PageShell } from '../components/Layout'
import { APP_NAME, SUPPORT_EMAIL } from '../lib/site'

export const Route = createFileRoute('/privacy')({
  head: () => ({
    meta: [
      { title: `Privacy Policy — ${APP_NAME}` },
      {
        name: 'description',
        content: `How ${APP_NAME} handles your family's data: it stays on your iPhone and in your own iCloud. No ads, no tracking, nothing sold.`,
      },
      { property: 'og:title', content: `Privacy Policy — ${APP_NAME}` },
      {
        property: 'og:description',
        content: `${APP_NAME} keeps your baby's data on your iPhone and in your own private iCloud. No ads, no tracking, nothing sold.`,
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
        <p className='mt-3 text-sm text-[#291F24]/55'>Last updated 13 December 2026</p>

        <p className='mt-8 text-[#291F24]/75'>
          {APP_NAME} was built on a simple principle: your baby's growth and milestones are your
          family's private story. This policy explains exactly what the app does — and does not — do
          with your information.
        </p>

        <Section title='Where your data lives'>
          <p>
            Every baby profile, growth measurement, milestone, teething record, photo, video, moment
            and note you add in {APP_NAME} is stored on your iPhone and in your own private iCloud
            database (Apple CloudKit), so it stays in sync across your devices and comes back if you
            reinstall. That iCloud database belongs to your Apple account: we cannot see, read or
            access it, and we keep no copy on any server of ours.
          </p>
        </Section>

        <Section title='Family sharing'>
          <p>
            If you choose to share a baby with your partner or family, {APP_NAME} uses Apple's
            CloudKit sharing. Only the people who open your invite link can see and add to that
            baby's timeline, and you can stop sharing at any time in Settings. When someone adds a
            moment, the other people in the share get a notification on their own device.
          </p>
        </Section>

        <Section title='Sign in with Apple (optional)'>
          <p>
            You can use {APP_NAME} without signing in. If you choose Sign in with Apple, the app keeps
            only the identifier Apple provides and, the first time, your first name, on your iPhone.
            It is not sent to us. You can delete it any time in Settings → Delete account, which can
            also delete every baby and all of their data from your iPhone and iCloud.
          </p>
        </Section>

        <Section title='Photos, camera and notifications'>
          <p>
            The app uses your camera or photo library only for the photos and videos you choose to
            add, and saves to your Photos only the cards and posters you choose to export. Reminders
            are local notifications scheduled on your device; family updates are delivered through
            Apple's iCloud.
          </p>
        </Section>

        <Section title='Purchases'>
          <p>
            Subscriptions and the lifetime purchase are processed by Apple through In-App Purchase.
            We never see your payment details. To manage purchases and restore them across devices,
            the app uses RevenueCat, which receives an anonymous app user ID, your purchase history
            and basic device information (such as the iOS version and country) as described in
            RevenueCat's privacy policy. This information is used only to provide your purchases.
          </p>
        </Section>

        <Section title='No ads, no tracking'>
          <p>
            {APP_NAME} has no advertising, no analytics trackers and no attribution tools. We do not
            track you across apps or websites, and we never sell or share your data.
          </p>
        </Section>

        <Section title='Health information'>
          <p>
            {APP_NAME} gives general information based on CDC, AAP and WHO guidance. It is not a
            medical device and does not diagnose. Anything you note about your baby's health stays in
            your own storage as described above.
          </p>
        </Section>

        <Section title='Children'>
          <p>
            {APP_NAME} is made for parents and caregivers, not for children to use. It stores
            information about your baby only because you add it, and only in your own storage.
          </p>
        </Section>

        <Section title='Deleting your data'>
          <p>
            Delete a single baby in Settings → Delete data, or everything in Settings → Delete
            account. This removes the data from your iPhone and your iCloud. You can also remove it
            from iCloud in your iPhone Settings → your name → iCloud → Manage Storage.
          </p>
        </Section>

        <Section title='Changes to this policy'>
          <p>
            If {APP_NAME} changes how it handles data, this page will be updated first and the date
            below will change. Last updated 13 December 2026.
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
