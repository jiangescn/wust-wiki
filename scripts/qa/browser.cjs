// Browser checks are optional. Load Playwright only when a check actually runs.
async function withBrowser(check, { port = 4178, args } = {}, chromium = require('playwright').chromium) {
  const base = (process.env.WIKI_QA_URL || `http://127.0.0.1:${port}`).replace(/\/+$/, '')
  const browser = await chromium.launch({ channel: 'msedge', headless: true, args })
  const errors = []
  const watch = page => page.on('pageerror', error => errors.push(error.message))
  try {
    await check({ browser, base, errors, watch })
  } finally {
    await browser.close()
  }
}

function runCheck(check, options) {
  withBrowser(check, options).catch(error => {
    console.error(error)
    process.exitCode = 1
  })
}

module.exports = { runCheck, withBrowser }
