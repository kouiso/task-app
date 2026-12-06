import AxeBuilder from '@axe-core/playwright';
import { expect, type Page, test } from '@playwright/test';

const PUBLIC_PAGES = [
  { name: 'login', path: '/login' },
  { name: 'register', path: '/register' },
] as const;

const AUTHENTICATED_PAGES = [
  { name: 'dashboard', path: '/dashboard' },
  { name: 'task list', path: '/task' },
  { name: 'project list', path: '/project' },
  { name: 'my tasks', path: '/my-task' },
] as const;

const axeScan = (page: Page) =>
  new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa']).analyze();

const expectNoCriticalAxeViolations = async (page: Page) => {
  const results = await axeScan(page);

  const criticalViolations = results.violations.filter(
    (violation) => violation.impact === 'critical',
  );

  // Playwright の expect には fail が無い。違反の一覧をメッセージに載せて空配列と比べる
  const summary = criticalViolations
    .map((v) => `${v.id}: ${v.description} (${v.nodes.length} node(s))`)
    .join('\n');
  expect(criticalViolations, `Critical axe violations found:\n${summary}`).toEqual([]);
};

const expectNoSeriousColorContrastViolations = async (page: Page) => {
  const results = await axeScan(page);
  const violations = results.violations.filter(
    (violation) =>
      violation.id === 'color-contrast' &&
      (violation.impact === 'serious' || violation.impact === 'critical'),
  );
  const summary = violations
    .flatMap((violation) =>
      violation.nodes.map((node) => `${node.target.join(' ')}: ${node.failureSummary}`),
    )
    .join('\n');
  expect(violations, `Color contrast violations found:\n${summary}`).toEqual([]);
};

const loginAsAdmin = async (page: Page) => {
  await page.goto('/login');
  await page.fill('#email', 'admin@example.com');
  await page.fill('#password', 'password123');
  await page.getByRole('button', { name: /ログイン|login/i }).click();
  await page.waitForURL('/dashboard', { timeout: 10000 });
};

test.describe('Accessibility: public pages', () => {
  for (const target of PUBLIC_PAGES) {
    test(`${target.name} has no critical axe violations`, async ({ page }) => {
      await page.goto(target.path);
      await expect(page.getByRole('heading')).toBeVisible();

      await expectNoCriticalAxeViolations(page);
    });
  }

  test('login form supports keyboard-only tab order', async ({ page }) => {
    await page.goto('/login');

    await expect(page.locator('#email')).toBeFocused();

    await page.keyboard.press('Tab');
    await expect(page.locator('#password')).toBeFocused();

    await page.keyboard.press('Tab');
    await expect(page.getByRole('button', { name: 'ログイン' })).toBeFocused();
  });
});

test.describe('Accessibility: authenticated pages', () => {
  test.beforeEach(async ({ page }) => {
    await loginAsAdmin(page);
  });

  for (const target of AUTHENTICATED_PAGES) {
    test(`${target.name} has no critical axe violations`, async ({ page }) => {
      await page.goto(target.path);
      await page.waitForLoadState('networkidle', { timeout: 15000 });

      await expectNoCriticalAxeViolations(page);
    });
  }

  test('mobile navigation sheet has an accessible title without Radix warnings', async ({
    page,
  }) => {
    const dialogTitleWarnings: string[] = [];
    page.on('console', (message) => {
      if (
        (message.type() === 'error' || message.type() === 'warning') &&
        (message.text().includes('DialogTitle') || message.text().includes('aria-describedby'))
      ) {
        dialogTitleWarnings.push(message.text());
      }
    });
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto('/my-task');

    await page.getByRole('button', { name: 'ナビゲーションメニューを切り替え' }).click();
    await expect(page.getByRole('dialog', { name: 'ナビゲーションメニュー' })).toBeVisible();
    expect(dialogTitleWarnings).toEqual([]);
  });

  test('my tasks have no serious color-contrast violations', async ({ page }) => {
    await page.goto('/my-task');
    await page.waitForLoadState('networkidle', { timeout: 15000 });
    await expect(page.getByRole('heading', { name: 'マイタスク' })).toBeVisible();

    await expectNoSeriousColorContrastViolations(page);
  });

  test('my task tabpanel keeps content inside the focus ring', async ({ page }) => {
    await page.goto('/my-task');
    await expect(page.getByRole('heading', { name: 'マイタスク' })).toBeVisible();

    const panel = page.getByRole('tabpanel');
    await expect(panel).toHaveCSS('padding-top', '8px');
    await expect(panel).toHaveCSS('padding-left', '8px');
  });

  test('my task filters are keyboard accessible with proper aria labels', async ({ page }) => {
    await page.goto('/my-task');
    await expect(page.getByRole('heading', { name: 'マイタスク' })).toBeVisible();

    const statusFilter = page.getByRole('tablist', { name: 'ステータスフィルター' });
    await expect(statusFilter).toBeVisible();

    // 画面の先頭からはサイドバーとヘッダーを通るので、タブの直前の要素から Tab で入る
    await page.getByRole('button', { name: 'ユーザーメニューを切り替え' }).focus();
    await page.keyboard.press('Tab');
    await expect(page.getByRole('tab', { name: 'すべて' })).toBeFocused();

    let markTaskResponsePending!: () => void;
    const taskResponsePending = new Promise<void>((resolve) => {
      markTaskResponsePending = () => resolve();
    });
    let releaseTaskResponse!: () => void;
    const taskResponseRelease = new Promise<void>((resolve) => {
      releaseTaskResponse = () => resolve();
    });
    await expect(page.getByRole('button', { name: 'タスクを編集' }).first()).toBeVisible();

    await page.route('**/api/trpc/task.getAll**', async (route) => {
      markTaskResponsePending();
      await taskResponseRelease;
      await route.continue();
    });

    const todoTasksResponse = page.waitForResponse(
      (response) => response.url().includes('task.getAll') && response.status() === 200,
    );
    await page.keyboard.press('ArrowRight');

    const todoTab = page.getByRole('tab', { name: '未対応' });
    await expect(todoTab).toBeFocused();
    await expect(todoTab).toHaveAttribute('aria-selected', 'true');

    // Radix のタブは aria-controls で tabpanel を指す。実在しなければ axe の critical 違反になる
    const panelId = await todoTab.getAttribute('aria-controls');
    if (!panelId) {
      throw new Error('選択中タブに aria-controls がありません');
    }
    await expect(page.getByRole('tabpanel')).toHaveAttribute('id', panelId);

    // 応答を保留したまま、読み込み中でもフォーカスが残り全面スピナーへ入れ替わらないことを確かめる
    await taskResponsePending;
    await expect(todoTab).toBeFocused();
    await expect(page.locator('.animate-spin')).toHaveCount(0);
    await expect(page.getByRole('tabpanel')).toHaveAttribute('aria-busy', 'true');
    await expect(page.getByText('タスクを取得しています…')).toBeVisible();
    await expect(page.getByRole('button', { name: 'タスクを編集' })).toHaveCount(0);

    // 応答を解放し、新しい一覧の反映を待ってもフォーカスが body へ落ちないことを確かめる
    releaseTaskResponse();
    await todoTasksResponse;
    await expect(page.getByRole('tabpanel')).toBeVisible();
    await expect(todoTab).toBeFocused();

    const projectFilter = page.getByRole('combobox', { name: 'プロジェクトフィルター' });
    await expect(projectFilter).toBeVisible();
  });
});

test.describe('Accessibility: dialog focus trap', () => {
  test.beforeEach(async ({ page }) => {
    await loginAsAdmin(page);
  });

  test('task dialog traps focus and closes on Escape', async ({ page }) => {
    await page.goto('/task');
    await page.waitForLoadState('networkidle', { timeout: 15000 });

    const newTaskButton = page
      .getByRole('button', { name: /新規タスク|新しいタスク|タスク作成|追加/i })
      .first();
    await expect(newTaskButton).toBeVisible();
    await newTaskButton.click();

    const dialog = page.getByRole('dialog');
    await expect(dialog).toBeVisible({ timeout: 5000 });

    // Focus should move into dialog after open
    const firstFocusable = dialog
      .locator('input, select, textarea, button, [tabindex]:not([tabindex="-1"])')
      .first();
    await expect(firstFocusable).toBeVisible();

    // Tab through dialog — focus should stay inside (dialog remains open)
    await page.keyboard.press('Tab');
    await page.keyboard.press('Tab');
    await page.keyboard.press('Tab');
    await expect(dialog).toBeVisible();

    // Escape should close the dialog
    await page.keyboard.press('Escape');
    await expect(dialog).not.toBeVisible({ timeout: 3000 });

    // Focus should return to the opener button
    await expect(newTaskButton).toBeFocused();
  });

  test('project dialog traps focus and closes on Escape', async ({ page }) => {
    await page.goto('/project');
    await page.waitForLoadState('networkidle', { timeout: 15000 });

    const newProjectButton = page
      .getByRole('button', { name: /新規プロジェクト|プロジェクト作成|追加/i })
      .first();
    await expect(newProjectButton).toBeVisible();
    await newProjectButton.click();

    const dialog = page.getByRole('dialog');
    await expect(dialog).toBeVisible({ timeout: 5000 });

    // Tab through dialog — focus should stay inside
    await page.keyboard.press('Tab');
    await page.keyboard.press('Tab');

    await expect(dialog).toBeVisible();

    // Escape should close the dialog
    await page.keyboard.press('Escape');
    await expect(dialog).not.toBeVisible({ timeout: 3000 });

    await expect(newProjectButton).toBeFocused();
  });

  test('delete confirm alert dialog restores focus on Cancel and Escape', async ({ page }) => {
    await page.goto('/project');
    await page.waitForLoadState('networkidle', { timeout: 15000 });

    const deleteButton = page.getByRole('button', { name: /を削除$/ }).first();
    await expect(deleteButton).toBeVisible();
    await deleteButton.click();

    const alertDialog = page.getByRole('alertdialog');
    await expect(alertDialog).toBeVisible({ timeout: 5000 });

    await alertDialog.getByRole('button', { name: 'キャンセル' }).click();
    await expect(alertDialog).not.toBeVisible({ timeout: 3000 });
    await expect(deleteButton).toBeFocused();

    await deleteButton.click();
    await expect(alertDialog).toBeVisible({ timeout: 5000 });
    await page.keyboard.press('Escape');
    await expect(alertDialog).not.toBeVisible({ timeout: 3000 });
    await expect(deleteButton).toBeFocused();
  });
});
