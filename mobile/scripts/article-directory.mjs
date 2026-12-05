import { parse } from 'parse5'

const attr = (node, key) => node.attrs?.find(item => item.name === key)?.value
const all = (node, match) => [...(match(node) ? [node] : []), ...(node.childNodes || []).flatMap(child => all(child, match))]
const plain = node => node.nodeName === '#text' ? node.value : (node.childNodes || []).map(plain).join('')

export const contentArticleRoute = file => '/' + file.replaceAll('\\', '/').split('/').map(part => part.replace(/^\d+\./, '')).join('/').replace(/\.md$/, '').replace(/(?:^|\/)index$/, '')

export function renderedArticleTitle(source) {
  const heading = all(parse(source), node => node.tagName === 'h1')[0]
  return heading ? plain(heading).trim() : ''
}

export function readArticleDirectory(source) {
  const lists = all(parse(source), node => attr(node, 'class')?.split(/\s+/).includes('wiki-article-list'))
  if (!lists.length) throw Error('文章目录为空')
  const articles = {}
  for (const link of lists.flatMap(list => all(list, node => node.tagName === 'a'))) {
    const route = attr(link, 'href')
    if (!route || !route.startsWith('/') || route.split('/').some(part => part.startsWith('.'))) continue
    articles[route] = { title: plain(link).trim() }
  }
  return articles
}
