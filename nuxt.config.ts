import { fileURLToPath, pathToFileURL } from 'node:url'
import { readdirSync, readFileSync } from 'node:fs'
import { addComponent } from 'nuxt/kit'

const siteUrl = process.env.NUXT_SITE_URL || 'https://wiki.wustacm.com'
const bingVerification = process.env.NUXT_BING_SITE_VERIFICATION?.trim()
const indexNowKey = process.env.NUXT_INDEXNOW_KEY?.trim() || ''
if (indexNowKey && !/^[a-z0-9-]{8,128}$/i.test(indexNowKey)) {
  throw new Error('NUXT_INDEXNOW_KEY must contain 8 to 128 letters, digits, or hyphens')
}
const indexNowPath = indexNowKey ? `/${indexNowKey}.txt` : undefined

const sourceIcons = [...new Set([
  ...readdirSync(fileURLToPath(new URL('./app/clarity/components', import.meta.url))).flatMap(file => [...readFileSync(fileURLToPath(new URL(`./app/clarity/components/${file}`, import.meta.url)), 'utf8').matchAll(/(?:tabler|ri|catppuccin|simple-icons|line-md):[a-z0-9-]+/g)].map(match => match[0])),
  ...[...readFileSync(fileURLToPath(new URL('./app/utils/icon.ts', import.meta.url)), 'utf8').matchAll(/(?:tabler|ri|catppuccin|simple-icons|line-md):[a-z0-9-]+/g)].map(match => match[0]),
  ...['navigation.ts', 'navigation-extra.ts'].flatMap(file => [...readFileSync(fileURLToPath(new URL(`./app/data/${file}`, import.meta.url)), 'utf8').matchAll(/lucide:[a-z0-9-]+/g)].map(match => match[0])),
  'catppuccin:file', 'catppuccin:yaml', 'catppuccin:changelog', 'catppuccin:markdown', 'catppuccin:typescript', 'lucide:pencil-line',
  'lucide:utensils', 'lucide:star', 'lucide:search', 'lucide:refresh-cw', 'lucide:map-pin', 'lucide:message-square', 'lucide:arrow-right', 'lucide:image',
  'lucide:compass', 'lucide:book-open', 'lucide:grid-2x2', 'lucide:monitor', 'lucide:building-2', 'lucide:graduation-cap',
  'lucide:sun', 'lucide:moon',
])]

export default defineNuxtConfig({
  extends: ['docus'],
  plugins: process.env.VERCEL_ENV === 'production' && process.env.NODE_ENV !== 'development'
    ? ['~/analytics/vercel.client']
    : [],
  runtimeConfig: {
    indexNowKey,
    public: {
      campusManifestUrl: process.env.NUXT_PUBLIC_CAMPUS_MANIFEST_URL ?? 'https://models.wust.club/campus/r091-m4-meshopt-f144ace0f59c/manifest.json',
      scheduleApiBase: process.env.WIKI_LOGIN_TEMPLATES === '1' ? '' : 'https://schedule.wiki.jianges.com',
      foodApiBase: process.env.NUXT_PUBLIC_FOOD_API_BASE || '/api/food',
      // The bridge owns GeeTest and the API call; this site only renders approved results.
      dormitoryEmbedUrl: process.env.NUXT_PUBLIC_DORMITORY_EMBED_URL || 'https://dorm.wustacm.com/embed',
    },
  },
  // Nuxt deliberately excludes vendor from automatic scans; register originals explicitly.
  modules: ['@pinia/nuxt', '@vueuse/nuxt', '@nuxt/image', '@bikariya/image-viewer', '@bikariya/modals', '@bikariya/shiki', () => {
    for (const file of readdirSync(fileURLToPath(new URL('./app/clarity/components', import.meta.url)))) {
      const name = file.replace(/\.vue$/, '')
      addComponent({ name: `Blog${name}`, filePath: fileURLToPath(new URL(`./app/clarity/components/${name}.vue`, import.meta.url)).replaceAll('\\', '/'), global: true })
    }
    for (const [name, path] of Object.entries({ UtilImg: 'util/Img.vue', UtilLink: 'util/Link.vue', UtilHydrateSafe: 'util/HydrateSafe.vue', ZButton: 'partial/Button.vue', PopoverLightbox: 'popover/Lightbox.vue', FeedCard: 'components/FeedCard.vue', BlogHeader: 'blog/BlogHeader.global.vue' })) {
      addComponent({ name, filePath: fileURLToPath(new URL(`./app/clarity/${path}`, import.meta.url)).replaceAll('\\', '/'), global: true })
    }
  }],
  css: ['tippy.js/dist/tippy.css', '~/assets/blog-components.scss', 'katex/dist/katex.min.css', '~/assets/xupt-variables.css', '~/assets/xupt-coder.css'],
  vite: { css: { preprocessorOptions: { scss: { additionalData: '@use "~~/vendor/blog-v3/styles/_variable.scss" as *;' } } } },
  image: { provider: 'none' },
  icon: { clientBundle: { icons: sourceIcons } },
  alias: {
    'https://esm.sh/shiki/langs': 'shiki/langs',
    'https://esm.sh/shiki/engine-oniguruma.mjs': 'shiki/engine-oniguruma',
    'https://esm.sh/shiki/wasm': 'shiki/wasm',
  },
  content: { build: { markdown: {
    remarkPlugins: {
      'remark-math': {},
      [pathToFileURL(fileURLToPath(new URL('./vendor/blog-v3/remark-plugins/remark-code-component.ts', import.meta.url))).href]: { options: { mermaid: { component: 'blog-mermaid', prop: 'code' }, 'music-abc': { component: 'blog-music-score', prop: 'abc' } } },
    },
    rehypePlugins: {
      'rehype-katex': {},
      [pathToFileURL(fileURLToPath(new URL('./vendor/blog-v3/remark-plugins/rehype-meta-slots.ts', import.meta.url))).href]: {},
    },
  } } },
  compatibilityDate: '2026-09-12',
  devtools: { enabled: false },
  docus: { assistant: { enabled: false } },
  llms: { domain: siteUrl },
  site: {
    name: 'WUST Wiki',
    url: siteUrl,
  },
  app: {
    head: {
      htmlAttrs: { lang: 'zh-CN' },
      link: [{ rel: 'icon', type: 'image/svg+xml', href: '/favicon.svg' }],
      ...(bingVerification && { meta: [{ name: 'msvalidate.01', content: bingVerification }] }),
    },
  },
  fonts: { providers: { google: false, googleicons: false, bunny: false, fontshare: false, npm: false } },
  ogImage: { enabled: false },
  mcp: { enabled: false },
  serverHandlers: indexNowPath
    ? [{
        route: indexNowPath,
        handler: fileURLToPath(new URL('./server/handlers/indexnow-key.ts', import.meta.url)).replaceAll('\\', '/'),
      }]
    : [],
  routeRules: {
    '/raw/**': { robots: 'noindex, follow' },
    '/study/labs': { redirect: { to: '/coder', statusCode: 301 } },
  },
  nitro: {
    prerender: {
      failOnError: true,
      ignore: [/\/\.navigation(?:\/|$)/],
      autoSubfolderIndex: true,
      routes: [
        '/components', '/previews/example',
        '/links', '/campus/feedback', '/study', '/life',
        ...(indexNowPath ? [indexNowPath] : []),
      ],
    },
  },
})

