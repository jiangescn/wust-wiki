const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');

const html = fs.readFileSync(path.join(__dirname, '../android/app/src/main/assets/geetest-verification.html'), 'utf8');
const script = html.match(/<script>([\s\S]*?)<\/script>/)[1].replace('__CAPTCHA_ID__', '"00000000000000000000000000000000"');
const validation = { lot_number: 'synthetic-lot', captcha_output: 'synthetic-output', pass_token: 'synthetic-token', gen_time: 1234567890 };

function fixture() {
  const events = [], callbacks = {};
  let loader, opened = 0, options;
  const captcha = {
    showCaptcha() { opened++; },
    getValidate() { return validation; },
  };
  for (const event of ['Ready', 'Success', 'Close', 'Fail', 'Error']) {
    captcha['on' + event] = callback => { callbacks[event] = callback; return captcha; };
  }
  const context = {
    window: {
      WikiVerification: { postMessage: value => events.push(JSON.parse(value)) },
      initGeetest4: (config, callback) => { options = config; callback(captcha); },
    },
    document: {
      createElement: () => ({}),
      head: { appendChild: element => { loader = element; } },
    },
  };
  vm.runInNewContext(script, context);
  assert.equal(loader.src, 'https://static.geetest.com/v4/gt4.js');
  return { events, callbacks, load() { loader.onload(); }, error() { loader.onerror(); }, get opened() { return opened; }, get options() { return options; } };
}

test('独立宿主加载官方组件，失败可继续，成功只回传一次凭据', () => {
  const f = fixture(); f.load();
  assert.equal(f.options.product, 'bind');
  f.callbacks.Ready();
  assert.equal(f.opened, 1);
  f.callbacks.Fail();
  assert.deepEqual(f.events.map(x => x.state), ['ready', 'failure']);
  f.callbacks.Success(); f.callbacks.Close(); f.callbacks.Success();
  assert.deepEqual(f.events.map(x => x.state), ['ready', 'failure', 'verified']);
  assert.deepEqual(f.events.at(-1).validation, { ...validation, gen_time: '1234567890' });
});

test('用户关闭验证后，迟到的成功事件不回传凭据', () => {
  const f = fixture(); f.load(); f.callbacks.Ready(); f.callbacks.Close(); f.callbacks.Success();
  assert.deepEqual(f.events.map(x => x.state), ['ready', 'cancelled']);
});

test('脚本加载失败有明确错误事件，宿主不包含宿舍查询请求', () => {
  const f = fixture(); f.error();
  assert.deepEqual(f.events, [{ state: 'error' }]);
  assert.doesNotMatch(html, /api\/query|query-form|page-shell/);
});
