// Run against a local preview with WIKI_QA_URL; Playwright and Edge are QA tools only.
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { readFileSync, mkdirSync } = require('node:fs');
const { createHash } = require('node:crypto');
const catalog = JSON.parse(readFileSync('app/data/curricula.json', 'utf8'));
const base = process.env.WIKI_QA_URL || 'http://127.0.0.1:4187';
const docYear = version => version.match(/20\d{2}/)?.[0] || '未标年级';
(async () => {
  mkdirSync('.cache/curricula-qa', { recursive: true });
  const browser = await chromium.launch({ channel: 'msedge', headless: true });
  try {
    const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', msg => { if (/hydration|Failed to resolve component/i.test(msg.text())) errors.push(msg.text()); });
    await page.goto(base + '/study/status');
    const search = page.getByRole('searchbox', { name: '搜索培养方案' });
    await search.waitFor();
    const cards = page.locator('.flat-college:not(.flat-history) .flat-card');
    const year = page.getByRole('combobox', { name: '筛选培养方案年级或版本' });
    const checkCount = async n => { await page.waitForFunction(n => document.querySelectorAll('.flat-college:not(.flat-history) .flat-card').length === n, n); };
    for (const level of ['本科', '研究生']) {
      await page.getByRole('button', { name: level, exact: true }).click();
      const records = catalog.records.filter(r => r.level === level);
      await checkCount(records.length);
      assert.equal(await cards.locator('.flat-missing').filter({ hasText: '官网原页需登录' }).count(), records.filter(r => !r.documents.length && r.status.includes('统一身份认证')).length);
      if (level === '研究生') {
        assert.equal(await page.locator('.flat-history .flat-card').count(), catalog.collections.length);
        const links = await page.locator('.flat-history-index a').evaluateAll(nodes => nodes.map(node => node.getAttribute('href')).sort());
        const expected = catalog.collections.flatMap(item => item.schemes.map(scheme => `${item.url}#page=${scheme.pdfPage}`)).sort();
        assert.deepEqual(links, expected);
      }
      await page.getByRole('checkbox', { name: '仅有资料' }).check();
      await checkCount(records.filter(r => r.documents.length).length);
      await page.getByRole('checkbox', { name: '仅有资料' }).uncheck();
      for (const value of [...new Set(records.flatMap(r => r.documents.map(d => docYear(d.version))))]) {
        await year.selectOption(value);
        await checkCount(records.filter(r => r.documents.some(d => docYear(d.version) === value)).length);
        const rendered = await cards.locator('.flat-doc .flat-meta').allTextContents();
        assert(rendered.every(text => docYear(text) === value), `wrong documents for ${level}/${value}`);
      }
      await year.selectOption('');
    }
    await year.selectOption('2018');
    await checkCount(catalog.records.filter(r => r.level === '研究生' && r.documents.some(d => docYear(d.version) === '2018')).length);
    const historicalCollections = catalog.collections.filter(item => docYear(item.version) === '2018');
    assert.equal(await page.locator('.flat-history .flat-card').count(), historicalCollections.length);
    assert.equal(await page.locator('.flat-history-index li').count(), historicalCollections.reduce((n, item) => n + item.schemes.length, 0));
    const historical = historicalCollections[0].schemes[0];
    await search.fill(historical.program);
    const headingLink = page.locator('.flat-history-index a').first();
    await headingLink.waitFor({ state: 'visible' });
    assert.match(await headingLink.getAttribute('href'), new RegExp(`#page=${historical.pdfPage}$`));
    await search.fill('');
    await page.getByRole('button', { name: '本科', exact: true }).click();
    assert.equal(await year.inputValue(), '');
    // Reviewed section links must remain searchable at the same level/year and point to the verified PDF page.
    const reviewed = JSON.parse(readFileSync('docs/curricula-supplement.json', 'utf8'));
    for (const item of reviewed.documents.filter(item => item.programPages)) {
      await page.getByRole('button', { name: item.level, exact: true }).click();
      await year.selectOption(docYear(item.version));
      for (const program of item.programs) {
        const sectionPage = item.programPages[program]?.at(-1);
        if (!sectionPage) continue;
        await search.fill(program);
        const record = catalog.records.find(r => r.level === item.level && r.college === item.college && r.program === program);
        const doc = record.documents.find(d => d.title === item.title && d.version === item.version);
        const target = `${doc.url}#page=${sectionPage}`;
        await page.locator(`.flat-card a[href="${target}"]`).first().waitFor({ state: 'attached' });
      }
    }
    const word = catalog.records.find(record => record.documents.some(doc => doc.format === 'DOCX'));
    if (word) {
      const doc = word.documents.find(doc => doc.format === 'DOCX');
      await page.getByRole('button', { name: word.level, exact: true }).click();
      await year.selectOption(docYear(doc.version));
      await search.fill(word.program);
      const link = page.locator(`.flat-card a[href="${doc.url}"][download]`).first();
      await link.waitFor({ state: 'visible' });
      assert.match(await link.getAttribute('download'), /\.docx$/);
      const downloadPromise = page.waitForEvent('download');
      await link.click();
      const download = await downloadPromise;
      assert.match(download.suggestedFilename(), /\.docx$/);
      assert.equal(await download.failure(), null);
    }
    await search.fill('');
    await page.getByRole('button', { name: '本科', exact: true }).click();
    await year.selectOption('');
    await search.fill('化学与化工学院');
    await checkCount(catalog.records.filter(r => r.level === '本科' && r.college === '化学与化工学院').length);
    const more = page.locator('.flat-more').first();
    await more.locator(':scope > summary').click();
    assert.equal(await more.getAttribute('open'), '');
    await more.locator(':scope > summary').click();
    assert.equal(await more.getAttribute('open'), null);
    await search.fill('没有这种培养方案QA');
    await checkCount(0);
    await page.getByRole('button', { name: '清除筛选', exact: true }).click();
    await checkCount(catalog.records.filter(r => r.level === '本科').length);
    assert.equal(await search.inputValue(), '');
    const anchors = page.locator('.flat-index-desktop a');
    const target = await anchors.nth(1).getAttribute('href');
    await anchors.nth(1).click();
    assert.equal(new URL(page.url()).hash, target);
    assert.equal(await page.locator(target).count(), 1);
    assert.equal(await page.getByRole('link', { name: '来源 ↗', exact: true }).first().getAttribute('target'), '_blank');
    for (const width of [1440, 390]) for (const theme of ['light', 'dark']) {
      await page.setViewportSize({ width, height: 1000 });
      await page.evaluate(theme => document.documentElement.classList.toggle('dark', theme === 'dark'), theme);
      assert.equal(await page.evaluate(() => document.documentElement.scrollWidth > innerWidth + 1), false, `${width}/${theme}: overflow`);
      if (width === 390) {
        await page.locator('.flat-index-mobile summary').click();
        assert(await page.locator('.flat-index-mobile nav').isVisible());
        await page.locator('.flat-index-mobile summary').click();
      }
      await page.screenshot({ path: `.cache/curricula-qa/${width}-${theme}.png` });
    }
    await page.emulateMedia({ reducedMotion: 'reduce' });
    assert.equal(await page.evaluate(() => getComputedStyle(document.querySelector('.flat-index-mobile .flat-chevron')).transitionDuration), '0s');
    const manifest = JSON.parse(readFileSync('docs/curricula-public-manifest.json', 'utf8'));
    for (const [name, file] of Object.entries(manifest)) {
      const response = await page.request.get(`${base}/files/curricula/${name}`);
      assert.equal(response.status(), 200, name);
      const bytes = await response.body();
      assert.equal(bytes.length, file.bytes, name);
      assert.equal(createHash('sha256').update(bytes).digest('hex'), file.sha256, name);
    }
    assert.deepEqual(errors, []);
    console.log(`Curricula browser QA passed; ${Object.keys(manifest).length} attachments served with matching SHA-256.`);
  } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
