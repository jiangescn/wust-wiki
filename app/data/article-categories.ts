import type { ContentNavigationItem, DocsCollectionItem } from '@nuxt/content'

export const articleCategories = [
  { id: 'school', title: '了解学校', paths: ['/campus', '/campus/major', '/campus/map', '/campus/anecdote'] },
  { id: 'enrollment', title: '新生入学', paths: ['/campus/enrollment', '/campus/anti-fraud'] },
  { id: 'study', title: '学习与学业', paths: ['/study/curriculum', '/study/grades', '/study/course-grade-stats', '/study/status', '/study/contest'] },
  { id: 'life', title: '校园生活', paths: ['/campus/accommodation', '/campus/apps', '/life/delivery', '/life/food', '/life/nearby'] },
  { id: 'community', title: '社团与交流', paths: ['/coder', '/life/groups', '/coder/blog'] },
  { id: 'about', title: '关于本站', paths: ['/about', '/contributing'] },
]

export const changelogPath = '/changelog'

export const directoryShortcuts = [
  { title: '武科大导航', path: '/navigation', exact: true },
  { title: '全部文章', path: '/articles', exact: true },
]

export type DirectoryPage = Pick<DocsCollectionItem, 'path' | 'title' | 'status' | 'updated'>

export function getArticleDirectory(pages: DirectoryPage[]) {
  const byPath = new Map(pages.map(page => [page.path, page]))
  const groups = articleCategories.map(category => ({
    id: category.id,
    title: category.title,
    pages: category.paths.flatMap(path => {
      const page = byPath.get(path)
      return page ? [page] : []
    }),
  }))
  return { groups, changelog: byPath.get(changelogPath) }
}

export function buildDirectoryNavigation(pages: DirectoryPage[]): ContentNavigationItem[] {
  const { groups, changelog } = getArticleDirectory(pages)
  return [
    ...directoryShortcuts,
    ...groups.map(group => ({
      title: group.title,
      path: `/articles#${group.id}`,
      children: group.pages.map(page => ({ ...page, exact: true })),
    })),
    ...(changelog ? [{ ...changelog, exact: true }] : []),
  ]
}
