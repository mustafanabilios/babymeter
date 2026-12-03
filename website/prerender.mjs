// TanStack Start's prerender never starts the server it crawls under nitro v3 beta —
// it requests 127.0.0.1:3000, nothing listens, and the build still exits 0 with no HTML.
// Crawl the built server ourselves so a missing page fails the build loudly.
import { spawn } from 'node:child_process'
import { mkdir, writeFile } from 'node:fs/promises'
import { createServer } from 'node:net'
import { dirname, join } from 'node:path'

const SERVER = '.output/server/index.mjs'
const OUTPUT = '.output/public'
const READY_TIMEOUT_MS = 60_000

async function freePort() {
  return new Promise((resolve, reject) => {
    const probe = createServer()
    probe.unref()
    probe.on('error', reject)
    probe.listen(0, '127.0.0.1', () => {
      const { port } = probe.address()
      probe.close(() => resolve(port))
    })
  })
}

async function waitForReady(origin, child) {
  const deadline = Date.now() + READY_TIMEOUT_MS
  while (Date.now() < deadline) {
    if (child.exitCode !== null) {
      throw new Error(`server exited early with code ${child.exitCode}`)
    }
    try {
      const response = await fetch(origin, { signal: AbortSignal.timeout(2000) })
      if (response.ok || response.status < 500) return
    } catch {
      // not accepting connections yet
    }
    await new Promise((resolve) => setTimeout(resolve, 200))
  }
  throw new Error(`server did not become ready within ${READY_TIMEOUT_MS}ms`)
}

function fileFor(pathname) {
  const clean = pathname.split(/[?#]/)[0]
  return join(OUTPUT, clean.endsWith('/') ? `${clean}index.html` : `${clean}/index.html`)
}

function internalLinks(html) {
  return [...html.matchAll(/<a[^>]+href=["']([^"']+)["']/g)]
    .map((match) => match[1])
    .filter((href) => href.startsWith('/') && !href.startsWith('//'))
    .map((href) => href.split(/[?#]/)[0])
}

const port = await freePort()
const origin = `http://127.0.0.1:${port}`
const child = spawn('node', [SERVER], {
  env: { ...process.env, PORT: String(port), HOST: '127.0.0.1' },
  stdio: ['ignore', 'pipe', 'pipe'],
})
let serverLog = ''
child.stdout.on('data', (chunk) => (serverLog += chunk))
child.stderr.on('data', (chunk) => (serverLog += chunk))

const written = []
try {
  await waitForReady(origin, child)

  const queue = ['/']
  const seen = new Set(queue)
  while (queue.length > 0) {
    const pathname = queue.shift()
    const response = await fetch(origin + pathname, { signal: AbortSignal.timeout(30_000) })
    if (!response.ok) throw new Error(`${pathname} responded ${response.status}`)
    if (!(response.headers.get('content-type') ?? '').includes('html')) continue

    const html = await response.text()
    const file = fileFor(pathname)
    await mkdir(dirname(file), { recursive: true })
    await writeFile(file, html)
    written.push(pathname)

    for (const link of internalLinks(html)) {
      if (!seen.has(link)) {
        seen.add(link)
        queue.push(link)
      }
    }
  }
} finally {
  child.kill('SIGTERM')
}

if (written.length === 0) {
  console.error('[prerender] no pages rendered\n' + serverLog)
  process.exit(1)
}
console.log(`[prerender] wrote ${written.length} page(s): ${written.join(', ')}`)
