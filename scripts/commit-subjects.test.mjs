import { test } from 'node:test'
import assert from 'node:assert/strict'
import { revisionsFor, validSubject } from './check-commits.mjs'

test('提交前缀允许范围和重大变更标记，要求非空主题', () => {
  for (const title of ['fix: 修正错字', 'refactor(android): 拆分课表', 'ci!: 更新工作流', 'perf(reader)!: 提前绘制']) {
    assert.equal(validSubject(title), true, title)
  }
  for (const title of ['更新文档', 'xyz: 更新', 'docs:  ', 'fix:缺空格', 'ci：检查', 'feat(): 功能']) {
    assert.equal(validSubject(title), false, title)
  }
})

test('仅检查 PR 和推送带来的提交，改写历史时不依赖旧分支头', () => {
  const pr = { base: { sha: 'base' }, head: { sha: 'tip' } }
  assert.deepEqual(revisionsFor({ pull_request: pr }), ['base..tip'])
  assert.deepEqual(revisionsFor({ before: 'base', after: 'tip' }), ['base..tip'])
  const commits = [{ id: 'a' }, { id: 'b' }]
  assert.deepEqual(revisionsFor({ forced: true, commits }), ['a', 'b'])
  assert.deepEqual(revisionsFor({ before: '0000', commits }), ['a', 'b'])
})
