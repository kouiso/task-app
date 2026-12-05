// #789 の変更前後の画面とフォーカスを同じ手順で撮る。変更前は main の page.tsx、変更後は PR の head を dev サーバーで動かして実行する。
// 使い方: OUT_DIR=/tmp/designdiff-789 node evidence/789/designdiff-capture.mjs <before|after> <dev サーバーの port>
// 事前に seed 済みの DB（admin@example.com）と、その DB を向いた next dev が要る。

import fs from 'node:fs';
import AxeBuilder from '@axe-core/playwright';
import { chromium } from 'playwright';

const [label, port] = process.argv.slice(2);
const out = process.env.OUT_DIR ?? '/tmp/designdiff-789';
fs.mkdirSync(out, { recursive: true });
const base = `http://localhost:${port}`;
const probe = {};
const browser = await chromium.launch({ args: ['--js-flags=--stack_size=8192'] });
const ctx = await browser.newContext({
  viewport: { width: 1280, height: 760 },
  deviceScaleFactor: 1,
});
const page = await ctx.newPage();

await page.goto(`${base}/login`);
await page.fill('#email', 'admin@example.com');
await page.fill('#password', 'password123');
await page.getByRole('button', { name: /ログイン|login/i }).click();
await page.waitForURL('**/dashboard', { timeout: 60000 });

const state = () =>
  page.evaluate(() => {
    const a = document.activeElement;
    const sel = document.querySelector('[role=tab][aria-selected=true]');
    const cid = sel?.getAttribute('aria-controls') ?? null;
    return {
      active:
        a?.getAttribute('role') === 'tab'
          ? `tab:${a.textContent}`
          : (a?.getAttribute('role') ?? a?.tagName),
      ariaControls: cid,
      controlsExists: cid ? !!document.getElementById(cid) : false,
      tabpanels: [...document.querySelectorAll('[role=tabpanel]')].map((p) => p.id),
      spinner: document.querySelectorAll('.animate-spin').length,
      loadingMsg: /取得しています/.test(document.body.innerText),
      emptyMsg: /条件に合うタスクはありません/.test(document.body.innerText),
      taskTitles: [...document.querySelectorAll('main h3, main [data-task-title]')]
        .map((e) => e.textContent)
        .slice(0, 6),
    };
  });

const settle = async () => {
  await page.waitForLoadState('networkidle', { timeout: 30000 });
  await page.waitForTimeout(400);
};
const shoot = (n) => page.screenshot({ path: `${out}/${label}-${n}.png` });

async function hold() {
  let release;
  const gate = new Promise((r) => {
    release = r;
  });
  let pending;
  const reached = new Promise((r) => {
    pending = r;
  });
  let released = false;
  await page.route('**/api/trpc/task.getAll**', async (route) => {
    if (released) return route.fallback();
    pending();
    await gate;
    await route.fallback();
  });
  return {
    release: async () => {
      released = true;
      release();
    },
    reached,
  };
}

// 1. 初期表示
await page.goto(`${base}/my-task`);
await page.getByRole('heading', { name: 'マイタスク' }).waitFor();
await settle();
await shoot('01-initial');
probe.initial = await state();
probe.axeInitial = (
  await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa']).analyze()
).violations.map((v) => ({
  id: v.id,
  impact: v.impact,
  nodes: v.nodes.length,
  targets: v.nodes.map((n) => n.target.join(' ')).slice(0, 9),
  detail: v.nodes[0]?.any?.[0]?.message,
}));

// 2. 0件の「完了」を取得済みにして、応答を止めたまま「進行中」へ
await page.getByRole('tab', { name: '完了' }).click();
await settle();
probe.doneLoaded = await state();
const h1 = await hold();
await page.getByRole('tab', { name: '進行中' }).click();
await h1.reached;
await page.waitForTimeout(500);
await shoot('02-pending-from-empty');
probe.pendingFromEmpty = await state();
await h1.release();
await settle();
await shoot('03-after-response');
probe.afterResponse = await state();

// 3. 一覧が残っているタブ（すべて）から未取得の「未対応」へ
await page.getByRole('tab', { name: 'すべて' }).click();
await settle();
const h2 = await hold();
await page.getByRole('tab', { name: '未対応' }).click();
await h2.reached;
await page.waitForTimeout(500);
await shoot('04-pending-from-list');
probe.pendingFromList = await state();
await h2.release();
await settle();

// 4. キーボードのフォーカスリング
await page.getByRole('tab', { name: '未対応' }).focus();
await page.keyboard.press('ArrowLeft');
await page.keyboard.press('ArrowRight');
await page.waitForTimeout(300);
await shoot('05-tab-focus-ring');
probe.tabFocus = await state();
await page.keyboard.press('Tab');
await page.waitForTimeout(300);
await shoot('06-after-tab-key');
probe.afterTabKey = await page.evaluate(() => {
  const a = document.activeElement;
  return {
    tag: a?.tagName,
    role: a?.getAttribute('role'),
    text: (a?.textContent ?? '').slice(0, 30),
    cls: a?.className?.toString().slice(0, 80),
  };
});
await page.keyboard.press('Tab');
await page.waitForTimeout(300);
await shoot('06b-panel-focus');
probe.afterTab2 = await page.evaluate(() => {
  const a = document.activeElement;
  return {
    tag: a?.tagName,
    role: a?.getAttribute('role'),
    id: a?.id,
    outline: getComputedStyle(a).boxShadow.slice(0, 80),
  };
});
probe.axeAfter = (
  await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa']).analyze()
).violations.map((v) => ({
  id: v.id,
  impact: v.impact,
  nodes: v.nodes.length,
  targets: v.nodes.map((n) => n.target.join(' ')).slice(0, 9),
  detail: v.nodes[0]?.any?.[0]?.message,
}));

// 5. 狭い画面
await page.setViewportSize({ width: 390, height: 800 });
await page.getByRole('tab', { name: 'すべて' }).click();
await settle();
await shoot('07-mobile');

fs.writeFileSync(`${out}/${label}-probe.json`, JSON.stringify(probe, null, 2));
await browser.close();
