import { HeadContent, Scripts, createRootRoute } from '@tanstack/react-router'

import appCss from '../styles.css?url'

export const Route = createRootRoute({
  head: () => ({
    meta: [
      {
        charSet: 'utf-8',
      },
      {
        name: 'viewport',
        content: 'width=device-width, initial-scale=1',
      },
      {
        title: 'BabyMeter — Growth & Milestone Tracker',
      },
      {
        name: 'description',
        content:
          'BabyMeter is a warm, private baby growth and milestone tracker for first-time parents — grounded in pediatric guidance, no account required.',
      },
      {
        property: 'og:title',
        content: 'BabyMeter — Growth & Milestone Tracker',
      },
      {
        property: 'og:description',
        content:
          'Track growth, milestones, and precious moments with confidence — grounded in pediatric guidance, private on your phone.',
      },
      {
        property: 'og:type',
        content: 'website',
      },
      {
        property: 'og:image',
        content: '/app-icon.png',
      },
      {
        name: 'twitter:card',
        content: 'summary_large_image',
      },
      {
        name: 'twitter:image',
        content: '/app-icon.png',
      },
    ],
    links: [
      {
        rel: 'stylesheet',
        href: appCss,
      },
      {
        rel: 'icon',
        href: '/app-icon.png',
      },
    ],
  }),
  shellComponent: RootDocument,
})

function RootDocument({ children }: { children: React.ReactNode }) {
  return (
    <html lang='en'>
      <head>
        <HeadContent />
      </head>
      <body>
        {children}
        <Scripts />
      </body>
    </html>
  )
}
