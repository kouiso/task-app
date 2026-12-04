# #789 の確かめ

- 再確認: 2026-12-05、head `d666b8eb`（E2E 2本・「取得しています…」の画面）
- 初回: 2026-12-03（録画・静止画・DOM の値。証跡を足した commit は `27814ab5`。7fb57a47 より前に撮ったもの）

対象は `fix/789-my-task-tabs-a11y`。下の E2E の結果は head `d666b8eb` で取り直した。DB はこの worktree 専用の Docker Compose プロジェクトで起動し、seed 済みの `admin@example.com` でログインして確認した。

## E2E

```text
npx playwright test e2e/a11y.spec.ts -g "my tasks" --reporter=line
1 passed (10.0s)

npx playwright test e2e/a11y.spec.ts -g "my task filters" --reporter=line
1 passed (7.1s)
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

## 前の一覧を残している間の画面（head `d666b8eb`）

録画・静止画・DOM の値は 7fb57a47 より前に撮ったので、`isPlaceholderData` で文言を変えた後の画面は次の1枚で示す。

- 静止画: [tab-loading-placeholder.png](./tab-loading-placeholder.png)

手順は、`完了`（0件）を取得済みにしてから `task.getAll` の応答を保留し、`進行中`（タスクあり）へ切り替えた。保留中の値は次のとおり。0件の断定（「条件に合うタスクはありません」）は出ず、フォーカスは `進行中` のタブに残り、ページ全体のスピナーも出ていない。

```json
{
  "head": "d666b8eb",
  "from": "完了",
  "to": "進行中",
  "focused": "tab:進行中",
  "loadingMessage": 1,
  "emptyAssertion": 0,
  "spinner": false
}
```
