import assert from 'node:assert/strict'
import test from 'node:test'
import { contentArticleRoute, readArticleDirectory, renderedArticleTitle } from './article-directory.mjs'

test('分类目录逐组收集文章，包括后续分组的住宿正文', () => {
  const source = `<main>
    <ul class="wiki-article-list"><li><a href="/coder">俱乐部</a></li></ul>
    <section><ul class="wiki-article-list"><li><a href="/campus/accommodation">住宿生活</a></li></ul></section>
    <ul class="wiki-article-list wiki-article-group"><li><a href="/changelog">更新日志</a></li></ul>
  </main>`
  assert.deepEqual(readArticleDirectory(source), {
    '/coder': { title: '俱乐部' },
    '/campus/accommodation': { title: '住宿生活' },
    '/changelog': { title: '更新日志' },
  })
})

test('只收集目录内的文章，保留正文标题并排除隐藏路径', () => {
  const source = `<nav><a href="/outside">快捷入口</a></nav>
    <ul class="wiki-article-list"><li><a href="/study/grades"> 成绩<strong>查询</strong> </a></li>
    <li><a href="/campus/.navigation">隐藏项</a></li></ul>`
  assert.deepEqual(readArticleDirectory(source), { '/study/grades': { title: '成绩查询' } })
})

test('内容路径在 Windows 和 Linux 上生成相同路由', () => {
  assert.equal(contentArticleRoute('1.campus/3.accommodation.md'), '/campus/accommodation')
  assert.equal(contentArticleRoute('1.campus\\3.accommodation.md'), '/campus/accommodation')
  assert.equal(contentArticleRoute('4.coder/1.index.md'), '/coder')
  assert.equal(contentArticleRoute('about.md'), '/about')
})

test('辅助文章从实际生成页取得标题', () => {
  assert.equal(renderedArticleTitle('<main><h1> 贡献<strong>指南</strong> </h1></main>'), '贡献指南')
})
