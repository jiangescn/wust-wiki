import { joinURL } from 'ufo'

export function useCanonicalPage(path?: string) {
  const route = useRoute()
  const site = useSiteConfig()
  useHead(() => ({
    link: site.url ? [{ rel: 'canonical', href: joinURL(site.url, path ?? route.path) }] : [],
  }))
}
