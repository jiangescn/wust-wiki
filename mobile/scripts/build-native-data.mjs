import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { nearbyPlaces, nearbyDefaultCampuses } from '../../app/data/nearby.ts'
import { campusTimes } from '../../app/utils/schedule.ts'
import { navigationCategories } from '../../app/data/navigation.ts'
import { navigationExtras, wikiLifeCategory } from '../../app/data/navigation-extra.ts'
import { homeEntries } from '../../app/data/wiki.ts'
import { buildNavigationIcons } from './build-navigation-icons.mjs'
import { contentArticleRoute, readArticleDirectory, renderedArticleTitle } from './article-directory.mjs'

const root = fileURLToPath(new URL('../../', import.meta.url))
const read = p => fs.readFileSync(path.join(root,p), 'utf8')
const json = p => JSON.parse(read('app/data/' + p + '.json'))
const articles = readArticleDirectory(read('.output/public/articles/index.html'))
for (const file of fs.globSync('**/*.md', { cwd: path.join(root, 'content') })) {
  const route = contentArticleRoute(file)
  if (route === '/' || articles[route]) continue
  const generated = path.join(root, '.output/public', route.slice(1), 'index.html')
  if (!fs.existsSync(generated)) continue
  const title = renderedArticleTitle(fs.readFileSync(generated, 'utf8'))
  if (title) articles[route] = { title }
}
const showcaseTitle = renderedArticleTitle(read('.output/public/blog-components/index.html'))
if (!showcaseTitle) throw Error('缺少离线组件示例标题')
articles['/blog-components'] = { title: showcaseTitle }
if(!articles['/campus/accommodation']) throw Error('缺少住宿正文')
const data={times:campusTimes, articles,homeEntries,places:[...nearbyDefaultCampuses,...nearbyPlaces],navigation:[...navigationCategories,wikiLifeCategory,...navigationExtras], curricula:json('curricula'), contests:{2025:json('competitions-2025'),2024:json('competitions-2024')}}
data.navigationIcons = buildNavigationIcons(data.navigation)
fs.writeFileSync(path.join(root,'mobile/assets/native.json'),JSON.stringify(data))
console.log(Object.keys(articles).length+' 篇文章；'+data.places.length+' 个地图点')
