// Optional browser integration check: requires Playwright and an installed Edge.
// Start the dev/static server first; set WIKI_QA_URL to its origin.
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const base = process.env.WIKI_QA_URL || 'http://127.0.0.1:4178';
(async () => {
  const browser = await chromium.launch({ channel: 'msedge', headless: true });
  try {
    const context = await browser.newContext({ viewport: { width: 1440, height: 1000 }, permissions: ['clipboard-read', 'clipboard-write'] });
    const page = await context.newPage();
    const errors = [], warnings = [];
    page.on('pageerror', error => errors.push(error.message));
    page.on('console', message => { if (/hydration|Failed to resolve|Missing required prop/i.test(message.text())) warnings.push(message.text()); });
    async function visit(route) {
      const response = await page.goto(base + route, { waitUntil: 'domcontentloaded' });
      assert.equal(response.status(), 200);
      await page.waitForFunction(() => document.querySelector('#__nuxt')?.__vue_app__?.config.globalProperties.$nuxt?.isHydrating === false);
    }
    await visit('/coder/');
    assert.equal(await page.locator('.lab-list > .card').count(), 21);
    assert.equal(await page.locator('h1').count(), 1);
    assert.equal(await page.locator('h1').innerText(), '武科大俱乐部');
    assert.equal(await page.locator('.coder-contribute-aside').count(), 0);
    const contribute = page.locator('.coder-contribute a[href="https://github.com/jiangescn/wust-wiki/issues"]');
    assert.equal(await contribute.count(), 1);
    assert.match(await contribute.textContent(), /补充社团信息/);
    const contributeHoverColor = await page.evaluate(() => {
      const flatten = rules => rules.flatMap(rule => rule.cssRules ? [rule, ...flatten([...rule.cssRules])] : [rule]);
      const rules = flatten([...document.styleSheets].flatMap((sheet) => {
        try {
          return [...sheet.cssRules];
        } catch {
          return [];
        }
      }));
      return rules.find(rule => rule.selectorText?.includes('.coder-contribute') && rule.selectorText.includes(':hover'))?.style.color;
    });
    assert.equal(contributeHoverColor, 'var(--ui-primary)');
    const acm = page.locator('#lab-ACM');
    assert.equal(await acm.locator('.face').evaluate(el => getComputedStyle(el).transitionDuration), '0.3s');
    assert.equal(await acm.locator('.face .avatar-el').getAttribute('src'), 'https://p.qlogo.cn/gh/1057735398/1057735398/0/');
    await acm.hover();
    await page.waitForFunction(() => getComputedStyle(document.querySelector('#lab-ACM .face')).transform.startsWith('matrix3d(-1'));
    assert.equal(await acm.locator('.face').evaluate(el => getComputedStyle(el).backfaceVisibility), 'hidden');
    await acm.locator('.back .tip').click();
    await page.waitForFunction(async () => await navigator.clipboard.readText() === '1057735398');
    assert.equal(await acm.locator('a').filter({ hasText: '官网' }).getAttribute('href'), 'https://blog.wustacm.com/');
    assert.equal(await acm.locator('.back').getByText('计算机学院').count(), 1);
    assert.equal(await acm.locator('.back').getByText('教三楼30512').count(), 1);
    for (const [id, qq] of [
      ['器乐队', '160239004'],
      ['青协', '1023101261'],
      ['信息安全', '1098248242'],
      ['校报记者团', '1709167853'],
      ['虚拟现实', '1109012649'],
      ['知行思政', '1108499364'],
      ['排球协会', '780198314'],
      ['短视频中心', '1097833120'],
      ['美育中心', '1107862126'],
      ['合唱团', '1018545862'],
      ['台球协会', '558754340'],
      ['广播站', '978942021'],
      ['音乐与吉他', '882910095'],
      ['coding', '574643292'],
      ['向日葵计划', '1012238436'],
      ['羽毛球', '1039394170'],
    ]) {
      const card = page.locator(`#lab-${id}`);
      assert.equal(await card.count(), 1);
      assert.equal(await card.locator('.face .avatar-el').getAttribute('src'), `https://p.qlogo.cn/gh/${qq}/${qq}/0/`);
    }
    async function shuffle(selector) {
      const old = await page.locator(selector).evaluateAll(nodes => nodes.map(el => el.id));
      await page.locator('.shuffle-btn').click();
      await page.waitForFunction(sel => document.querySelectorAll(`${sel}.v-move`).length > 0, selector);
      assert.notDeepEqual(await page.locator(selector).evaluateAll(nodes => nodes.map(el => el.id)), old);
    }
    fs.mkdirSync('.cache', { recursive: true });
    await page.screenshot({ path: '.cache/xupt-labs-desktop.png', animations: 'disabled' });
    await visit('/coder/blog?shuffle=false');
    assert.equal(await page.locator('.blogs .feed-card').count(), 7);
    const blogContribute = page.locator('.coder-contribute a[href="https://github.com/jiangescn/wust-wiki/issues"]');
    assert.equal(await blogContribute.count(), 1);
    assert.match(await blogContribute.textContent(), /补充博客信息/);
    const blogs = JSON.parse(fs.readFileSync('app/data/coder/blog.json', 'utf8'));
    for (const blog of blogs) {
      const card = page.locator('.blogs .feed-card').filter({ has: page.locator('.author', { hasText: blog.author }) });
      assert.equal(await card.getAttribute('href'), blog.link);
      assert.equal(await card.locator('.avatar img').getAttribute('src'), blog.avatar);
      await card.hover();
      const tooltip = page.locator('[data-tippy-root] .tippy-box[data-state="visible"]');
      await tooltip.waitFor();
      assert.ok((await tooltip.textContent()).includes(blog.desc));
      assert.ok((await tooltip.textContent()).includes(blog.title));
      if (blog.comment) {
        assert.ok((await tooltip.locator('.desc-content p').nth(1).textContent()).includes(blog.comment));
        assert.equal(await tooltip.locator('.desc-content p').nth(1).locator('.iconify').count(), 1);
      }
      for (const arch of blog.archs || []) {
        const marker = tooltip.locator(`.arch[title="${arch}"]`);
        assert.equal(await marker.count(), 1);
        assert.ok(await marker.evaluate(el => getComputedStyle(el).maskImage !== 'none' || el.tagName.toLowerCase() === 'svg'));
      }
      assert.equal(await tooltip.locator('.date').count(), 0);
      await page.mouse.move(1, 900);
      await tooltip.waitFor({ state: 'hidden' });
    }
    await page.locator('.shuffle-btn').click();
    assert.equal(await page.locator('.blogs .feed-card').count(), blogs.length);
    await page.screenshot({ path: '.cache/xupt-blogs-desktop.png', animations: 'disabled' });
    for (const route of ['/coder/', '/coder/blog']) {
      await page.setViewportSize({ width: 390, height: 844 });
      await visit(route);
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
      await page.emulateMedia({ colorScheme: 'dark' });
      await page.waitForFunction(() => document.documentElement.classList.contains('dark'));
      await page.screenshot({ path: `.cache/xupt-${route.includes('blog') ? 'blogs' : 'labs'}-mobile-dark.png`, animations: 'disabled' });
    }
    const touch = await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true });
    const mobile = await touch.newPage();
    await mobile.goto(base + '/coder/', { waitUntil: 'domcontentloaded' });
    await mobile.waitForFunction(() => document.querySelector('#__nuxt')?.__vue_app__?.config.globalProperties.$nuxt?.isHydrating === false);
    await mobile.locator('#lab-ACM').tap();
    await mobile.waitForFunction(() => getComputedStyle(document.querySelector('#lab-ACM .face')).transform.startsWith('matrix3d(-1'));
    await touch.close();
    await visit('/');
    assert.equal(await page.locator('a.wiki-entry').count(), 14);
    assert.equal(await page.getByRole('button', { name: /安卓 App.*扫码或下载 APK/ }).count(), 1);
    await page.locator('.wiki-entry[href="/coder/blog"]').click();
    await page.locator('.blogs .feed-card').first().waitFor();
    await visit('/campus');
    assert.ok(await page.locator('main h1').count());
    await page.setViewportSize({ width: 1440, height: 1000 });
    await visit('/study/contest');
    const clubsEntry = page.getByRole('link', { name: '社团与爱好', exact: true }).first();
    assert.equal(await clubsEntry.getAttribute('href'), '/coder');
    await clubsEntry.click();
    await page.waitForURL(url => url.pathname.replace(/\/$/, '') === '/coder');
    await page.locator('.lab-list > .card').first().waitFor();
    await page.goto(base + '/study/clubs');
    await page.waitForURL(url => url.pathname.replace(/\/$/, '') === '/coder');
    assert.equal(await page.locator('h1').innerText(), '武科大俱乐部');
    console.log(JSON.stringify({ errors, warnings }));
    assert.deepEqual(errors, []); assert.deepEqual(warnings, []);
    console.log('PASS: WUST lab cards, original 3D flip, group avatars, clipboard, links, blog animations, dark/mobile and both routes');
  } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exit(1); });
