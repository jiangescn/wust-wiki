const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const base = process.env.WIKI_QA_URL || 'http://127.0.0.1:4186';
(async () => {
  const browser = await chromium.launch({ channel: 'msedge', headless: true });
  try {
    const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
    for (const scheme of ['light', 'dark']) {
      await page.emulateMedia({ colorScheme: scheme });
      await page.goto(base + '/coder/blog?shuffle=false', { waitUntil: 'domcontentloaded' });
      await page.waitForFunction(() => document.querySelector('#__nuxt')?.__vue_app__?.config.globalProperties.$nuxt?.isHydrating === false);
      await page.locator('.feed-card').first().hover();
      await page.locator('.tippy-box[data-state="visible"]').waitFor();
      const style = await page.locator('.tippy-box[data-state="visible"]').evaluate(box => {
        const pick = el => { const s = getComputedStyle(el); return { color: s.color, background: s.backgroundColor, font: s.fontFamily, size: s.fontSize, padding: s.padding, radius: s.borderRadius }; };
        const probe = document.createElement('span');
        probe.style.cssText = 'color:var(--c-text-2);background:var(--ld-bg-card)';
        box.append(probe); const palette = pick(probe); probe.remove();
        return { box: pick(box), palette, content: pick(box.querySelector('.tippy-content')), title: pick(box.querySelector('h3')), domain: pick(box.querySelector('.domain')) };
      });
      assert.equal(style.box.color, style.palette.color, scheme + ': original text color');
      assert.equal(style.box.background, style.palette.background, scheme + ': original surface color');
      assert.equal(style.box.size, '12.8px');
      assert.equal(style.box.radius, '6.4px');
      assert.equal(style.box.padding, '0px');
      assert.equal(style.content.padding, '0px');
      assert.ok(style.box.font.startsWith('InterVariable'));
      assert.ok(Math.abs(parseFloat(style.title.size) - 14.976) < 0.01);
      assert.ok(style.domain.font.includes('JetBrains Mono'));
    }
    console.log('PASS: original FeedCard palette, typography, radius and padding in light/dark');
  } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exit(1); });
