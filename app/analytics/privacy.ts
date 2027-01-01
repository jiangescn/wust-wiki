import type { BeforeSend } from '@vercel/analytics/nuxt/runtime'

export const analyticsOrigin = 'https://wiki.wustacm.com'

// New routes stay private until reviewed. Never send query strings or fragments.
const publicPaths = new Set([
  '/', '/overview', '/articles', '/navigation', '/about', '/changelog', '/contributing', '/links',
  '/campus', '/campus/major', '/campus/enrollment', '/campus/anti-fraud', '/campus/apps',
  '/campus/anecdote', '/campus/feedback', '/campus/map',
  '/study', '/study/status', '/study/labs', '/study/contest', '/study/clubs',
  '/life', '/life/groups', '/life/delivery', '/life/food', '/life/nearby',
  '/coder', '/coder/blog', '/components', '/blog-components', '/previews/example',
])

export const publicPageView: BeforeSend = (event) => {
  if (event.type !== 'pageview') return null
  let url: URL
  try {
    url = new URL(event.url, analyticsOrigin)
  } catch {
    return null
  }
  if (url.origin !== analyticsOrigin) return null
  const path = url.pathname.replace(/\/$/, '') || '/'
  return publicPaths.has(path) ? { ...event, url: analyticsOrigin + path } : null
}
