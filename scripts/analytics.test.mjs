import assert from 'node:assert/strict'
import test from 'node:test'
import { publicPageView } from '../app/analytics/privacy.ts'

const view = url => publicPageView({ type: 'pageview', url })

test('public page views contain only the canonical origin and path', () => {
  assert.equal(view('/?code=example').url, 'https://wiki.wustacm.com/')
  assert.equal(view('https://wiki.wustacm.com/coder/?q=example#profile').url, 'https://wiki.wustacm.com/coder')
})

test('analytics excludes queries for personal records, unknown routes, other hosts and events', () => {
  for (const path of ['/study/curriculum', '/study/grades', '/study/gpa', '/study/course-grade-stats',
    '/campus/accommodation', '/previews/schedule-login', '/auth', '/new', 'https://preview.example/']) {
    assert.equal(view(path), null)
  }
  assert.equal(publicPageView({ type: 'event', url: '/' }), null)
})
