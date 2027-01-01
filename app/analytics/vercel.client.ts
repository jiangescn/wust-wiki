import { injectAnalytics } from '@vercel/analytics/nuxt/runtime'
import { analyticsOrigin, publicPageView } from './privacy'

export default defineNuxtPlugin(() => {
  if (window.location.origin === analyticsOrigin) {
    injectAnalytics({ beforeSend: publicPageView })
  }
})
