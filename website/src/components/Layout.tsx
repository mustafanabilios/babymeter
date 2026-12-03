import { Link } from '@tanstack/react-router'
import type { ReactNode } from 'react'

import { APP_NAME } from '../lib/site'

export function Header() {
  return (
    <header className='sticky top-0 z-30 border-b border-[#291F24]/8 bg-[#FFF7F0]/90 backdrop-blur-md'>
      <div className='mx-auto flex max-w-6xl items-center justify-between px-6 py-4'>
        <Link to='/' className='flex items-center gap-2.5'>
          <img src='/app-icon.png' alt='' className='h-9 w-9 rounded-[10px] shadow-sm' />
          <span className='font-serif text-lg font-semibold text-[#291F24]'>{APP_NAME}</span>
        </Link>
        <nav className='flex items-center gap-6 text-sm font-medium text-[#291F24]/70'>
          <Link to='/' className='transition hover:text-[#291F24]' activeOptions={{ exact: true }}>
            Home
          </Link>
          <Link to='/support' className='transition hover:text-[#291F24]'>
            Support
          </Link>
          <a
            href='#download'
            className='rounded-full bg-[#FF826B] px-4 py-2 text-white shadow-sm transition hover:bg-[#f5735b]'
          >
            Get the app
          </a>
        </nav>
      </div>
    </header>
  )
}

export function Footer() {
  return (
    <footer className='border-t border-[#291F24]/8 bg-[#FFF1E4]'>
      <div className='mx-auto flex max-w-6xl flex-col gap-6 px-6 py-10 sm:flex-row sm:items-center sm:justify-between'>
        <div className='flex items-center gap-2.5'>
          <img src='/app-icon.png' alt='' className='h-8 w-8 rounded-[9px]' />
          <div>
            <p className='font-serif text-base font-semibold text-[#291F24]'>{APP_NAME}</p>
            <p className='text-xs text-[#291F24]/55'>Every milestone, gently kept.</p>
          </div>
        </div>
        <nav className='flex flex-wrap items-center gap-5 text-sm text-[#291F24]/70'>
          <Link to='/' className='transition hover:text-[#291F24]'>
            Home
          </Link>
          <Link to='/privacy' className='transition hover:text-[#291F24]'>
            Privacy Policy
          </Link>
          <Link to='/support' className='transition hover:text-[#291F24]'>
            Support
          </Link>
        </nav>
      </div>
      <div className='mx-auto max-w-6xl px-6 pb-8 text-xs text-[#291F24]/45'>
        <p>
          © {new Date().getFullYear()} {APP_NAME}. All rights reserved.
        </p>
        <p className='mt-1'>
          Built with{' '}
          <a
            href='https://superappp.com'
            className='underline decoration-[#291F24]/30 transition hover:text-[#291F24]/70'
          >
            Superapp
          </a>
        </p>
      </div>
    </footer>
  )
}

export function PageShell({ children }: { children: ReactNode }) {
  return (
    <div className='flex min-h-screen flex-col bg-[#FFF7F0] text-[#291F24]'>
      <Header />
      <main className='flex-1'>{children}</main>
      <Footer />
    </div>
  )
}
