import { createRequire } from 'node:module'
import { resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

// Use the CLI shipped with Nuxt, with state separate from builds and type checks.
const requireNuxt = createRequire(import.meta.resolve('nuxt/package.json'))
const { runCommand } = await import(pathToFileURL(requireNuxt.resolve('@nuxt/cli')).href)
const root = fileURLToPath(new URL('../', import.meta.url))
const state = resolve(root, '.cache/wiki-preview')

await runCommand('dev', [
  '--cwd', root,
  '--host', '127.0.0.1',
  '--port', '4408',
  ...process.argv.slice(2),
  '--no-fork',
], {
  overrides: {
    buildDir: resolve(state, 'nuxt'),
    content: {
      _localDatabase: { type: 'sqlite', filename: resolve(state, 'content.sqlite') },
      database: { type: 'sqlite', filename: resolve(state, 'runtime.sqlite') },
    },
  },
})
