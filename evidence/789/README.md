# #789 の確かめ（2026-12-03）

対象は `fix/789-my-task-tabs-a11y`。DB はこの worktree 専用の Docker Compose プロジェクトで起動し、seed 済みの `admin@example.com` でログインして確認した。

## E2E

```text
npx playwright test e2e/a11y.spec.ts -g "my tasks" --reporter=line
1 passed (11.0s)

npx playwright test e2e/a11y.spec.ts -g "my task filters" --reporter=line
1 passed (8.1s)
```

1本目は `/my-task` で axe の critical 違反がないこと、2本目は `すべて` から `未対応` へ矢印キーで移った後の `aria-controls`・`tabpanel`・通信完了後のフォーカスを確認する。

## 画面の録画と DOM

- 録画: [tab-focus.webm](./tab-focus.webm)
- 通信完了後の静止画: [tab-focus-after-response.png](./tab-focus-after-response.png)
- 録画中に取った DOM の値: [tab-focus-probe.json](./tab-focus-probe.json)

通信完了後の値は次のとおりです。`activeAriaControls` と `tabpanelIds[0]` が一致し、フォーカスは `role="tab"` の `未対応` に残っています。ページ全体のスピナー（`.animate-spin`）は出ていません。

```json
{
  "active": "未対応",
  "activeRole": "tab",
  "activeAriaSelected": "true",
  "activeAriaControls": "radix-_r_b_-content-TODO",
  "tabpanelIds": ["radix-_r_b_-content-TODO"],
  "spinner": false
}
```
