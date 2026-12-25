import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { nearbyPlaces, nearbyDefaultCampuses } from '../../app/data/nearby.ts'
import { campusTimes } from '../../app/utils/schedule.ts'
import { navigationCategories, searchShortcuts } from '../../app/data/navigation.ts'
import { navigationExtras, wikiLifeCategory } from '../../app/data/navigation-extra.ts'
import { homeEntries } from '../../app/data/wiki.ts'
import { buildNavigationIcons } from './build-navigation-icons.mjs'
import { contentArticleRoute, readArticleDirectory, renderedArticleTitle } from './article-directory.mjs'

const root = fileURLToPath(new URL('../../', import.meta.url))
const site = path.resolve(process.env.WIKI_READER_SITE || path.join(root, '.output/public'))
const read = p => fs.readFileSync(path.resolve(root,p), 'utf8')
const json = p => JSON.parse(read('app/data/' + p + '.json'))
const articles = readArticleDirectory(read(path.join(site, 'articles/index.html')))
for (const file of fs.globSync('**/*.md', { cwd: path.join(root, 'content') })) {
  const route = contentArticleRoute(file)
  if (route === '/' || articles[route]) continue
  const generated = path.join(site, route.slice(1), 'index.html')
  if (!fs.existsSync(generated)) continue
  const title = renderedArticleTitle(fs.readFileSync(generated, 'utf8'))
  // Keep unlisted drafts reachable through direct offline links, without
  // turning them into additional recommendations in the campus directory.
  const draft = /^status:\s*draft\s*$/m.test(read('content/' + file).split(/\r?\n---/)[0])
  if (title) articles[route] = draft ? { title, unlisted: true } : { title }
}
const showcaseTitle = renderedArticleTitle(read(path.join(site, 'blog-components/index.html')))
if (!showcaseTitle) throw Error('缺少离线组件示例标题')
articles['/blog-components'] = { title: showcaseTitle }
if(!articles['/campus/accommodation']) throw Error('缺少住宿正文')
const data={times:campusTimes, articles,homeEntries,places:[...nearbyDefaultCampuses,...nearbyPlaces],navigation:[...navigationCategories,wikiLifeCategory,...navigationExtras], curricula:json('curricula'), contests:{2025:json('competitions-2025'),2024:json('competitions-2024')}}
data.shortcuts = [
  { title: '平均分', icon: 'lucide:chart-no-axes-combined', description: '按教师和课程查平均分、及格率等', url: '/study/course-grade-stats', keywords: ['课程成绩统计', '成绩统计', '课程均分', '及格率', '满绩率'] },
  { title: '上课时间', icon: 'lucide:clock', description: '黄家湖与青山校区作息', url: '/tools/times', keywords: ['作息'] },
  ...searchShortcuts.map(({ native, ...link }) => ({ ...link, ...native })),
]
data.navigationIcons = buildNavigationIcons([...data.navigation, { icon: 'search', links: data.shortcuts }])
fs.writeFileSync(path.join(root,'mobile/assets/native.json'),JSON.stringify(data))
console.log(Object.keys(articles).length+' 篇文章；'+data.places.length+' 个地图点')
