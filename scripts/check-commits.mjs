import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

export function validSubject(subject) {
  return /^(?:feat|fix|perf|refactor|docs|chore|ci|test|build|style|revert)(?:\([^\s()]+\))?!?: \S/.test(subject)
}

function git(...args) {
  return execFileSync('git', args, { encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 })
}

export function invalidSubjects(revisions) {
  const walk = revisions.some(ref => ref.includes('..')) ? [] : ['--no-walk']
  const lines = git('log', ...walk, '--no-merges', '--format=%h %s', '--end-of-options', ...revisions, '--')
  return lines.split('\n').filter(Boolean).filter(line => !validSubject(line.slice(line.indexOf(' ') + 1)))
}

export function revisionsFor(event) {
  const pr = event.pull_request
  if (pr) return [pr.base.sha + '..' + pr.head.sha]
  if (!event.forced && !/^0+$/.test(event.before)) return [event.before + '..' + event.after]
  // A rewritten branch's old tip may be unreachable in a fresh checkout.
  // Restrict the check to commits actually introduced by the push.
  if (!event.commits?.length) return [event.after]
  return event.commits.map(commit => commit.id)
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const revisions = process.argv.length > 2 ? process.argv.slice(2)
    : revisionsFor(JSON.parse(readFileSync(process.env.GITHUB_EVENT_PATH, 'utf8')))
  const errors = invalidSubjects(revisions)
  for (const line of errors) console.error('提交标题缺少有效前缀（例如 fix: 修复问题）', line)
  if (errors.length) process.exitCode = 1
}
