import { createCipheriv, createDecipheriv, createHmac, randomBytes } from 'node:crypto'
import { chmodSync, mkdirSync, readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { join } from 'node:path'

export function openAcademicSessionStorage(directory, keyFile) {
  if (!directory && !keyFile) return undefined
  if (!directory || !keyFile) throw new Error('Both SCHEDULE_SESSION_DIR and SCHEDULE_SESSION_KEY_FILE are required')
  const key = readFileSync(keyFile)
  if (key.length !== 32) throw new Error('Academic session key must contain 32 bytes')
  const { DatabaseSync } = createRequire(import.meta.url)('node:sqlite')
  mkdirSync(directory, { recursive: true, mode: 0o700 })
  const path = join(directory, 'academic-sessions.sqlite')
  const db = new DatabaseSync(path)
  chmodSync(path, 0o600)
  db.exec('PRAGMA journal_mode=WAL; PRAGMA synchronous=FULL; CREATE TABLE IF NOT EXISTS sessions (id TEXT PRIMARY KEY, expires_at INTEGER NOT NULL, data BLOB NOT NULL)')
  const first = db.prepare('SELECT id, expires_at, data FROM sessions LIMIT 1')
  const find = db.prepare('SELECT id, expires_at, data FROM sessions WHERE id = ?')
  const save = db.prepare('INSERT OR REPLACE INTO sessions (id, expires_at, data) VALUES (?, ?, ?)')
  const remove = db.prepare('DELETE FROM sessions WHERE id = ?')
  const keyFor = token => createHmac('sha256', key).update('academic/session/' + token).digest('hex')
  const binding = (id, expiresAt) => Buffer.from(id + ':' + expiresAt)

  function decrypt(row) {
    const blob = Buffer.from(row.data)
    const cipher = createDecipheriv('aes-256-gcm', key, blob.subarray(0, 12))
    cipher.setAAD(binding(row.id, row.expires_at))
    cipher.setAuthTag(blob.subarray(12, 28))
    const data = JSON.parse(Buffer.concat([cipher.update(blob.subarray(28)), cipher.final()]).toString('utf8'))
    if (!/^[a-f\d]{64}$/.test(data.token) || keyFor(data.token) !== row.id) throw new Error('Invalid academic session record')
    return { ...data, expiresAt: row.expires_at }
  }

  try {
    const sample = first.get()
    if (sample) decrypt(sample)
  } catch (err) {
    db.close()
    throw err
  }

  return {
    load(token) {
      const row = find.get(keyFor(token))
      return row ? decrypt(row) : undefined
    },
    save(token, { origin, expiresAt, teaching }) {
      const id = keyFor(token)
      const nonce = randomBytes(12)
      const cipher = createCipheriv('aes-256-gcm', key, nonce)
      cipher.setAAD(binding(id, expiresAt))
      const data = Buffer.concat([cipher.update(JSON.stringify({ token, origin, teaching })), cipher.final()])
      save.run(id, expiresAt, Buffer.concat([nonce, cipher.getAuthTag(), data]))
    },
    remove(token) { remove.run(keyFor(token)) },
    close() { db.close() },
  }
}
