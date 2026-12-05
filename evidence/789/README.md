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

## 前後の画面の比較（designdiff 相当）

- 撮った日: 2026-12-05
- 変更後: head `08050cde`（`fix/789-my-task-tabs-a11y`）
- 変更前: `origin/main` の `src/app/my-task/page.tsx`。このブランチは `origin/main` を取り込み済みなので、2つの差は `page.tsx` の差分だけです。
- 比較先に Figma のフレームを選ばなかった理由: issue #789 の「FigmaデザインURL」は「なし」で、リポジトリにも `/my-task` の Figma フレームの指定がありません。そのため、変更前の画面と比べました。
- 道具: この環境に designdiff の CLI が無かったので、Playwright の撮影、ImageMagick の画素比較、`shot-annotate` の注釈で代えました。撮影の手順は [designdiff-capture.mjs](./designdiff-capture.mjs)、撮影中の DOM の値は [designdiff-probe.json](./designdiff-probe.json) です。DB は専用の Docker Compose で起動し、seed 済みの `admin@example.com` でログインしました。画面の幅は 1280px で、最後の1枚だけ 390px です。

### 応答待ち中

`完了`（0件）を取得済みにしてから `task.getAll` の応答を止め、`進行中` へ切り替えた間の画面です。左が変更前、右が変更後です。

![変更前と変更後の応答待ち中の画面](./designdiff-pending.png)

- 変更前: ページ全体がスピナーに替わり、見出しとタブが消えます。フォーカスは `body` に落ちます。
- 変更後: タブが残り、フォーカスは `進行中` のタブにあります。前回の0件が残っている間は、「条件に合うタスクはありません」ではなく「タスクを取得しています…」を出します。

### 変わらない所

- 読み込み済みの `すべて`（1280px）と、応答が届いた後の `進行中`（1280px）は、変更前後の画像の差が 0 画素です（`magick compare -metric AE`）。
- 390px では、タブ列が全幅になりました（`TabsList` に `w-full` を付けたため）。下のプロジェクト絞り込みと幅がそろいます。タブ名の間隔が少し広がるだけで、折り返しやはみ出しはありません。

### DOM の値（変更前 → 変更後）

- axe の critical 違反: `aria-valid-attr-value` が1件 → 0件
- 選んでいるタブの `aria-controls` が指す要素: 無し → 有り（`tabpanel` の id と一致）
- 応答待ち中にフォーカスがある要素: `body` → `進行中` のタブ
- 応答待ち中のページ全体のスピナー（`.animate-spin`）: 1個 → 0個
- axe の `color-contrast`（serious）: 9か所 → 9か所。サイドバーのリンク、見出し「期限切れ」、期限切れのバッジなどで、変更前から同じです。この PR の範囲外です。

### デザイナー目線の確認

キーボードの Tab 順、フォーカスの枠、`aria-controls` の参照先は期待どおりでした。タブに矢印キーで移ると、紫のフォーカス枠がタブに出ます。直すほどの崩れはありませんでした。次の2点は should として残します。直すと Day 17・Day 26 の教材とスナップショットの同期が要るため、この PR では直していません。

1. 前の一覧にタスクがあるまま別のタブへ移ると、応答待ちの間は別ステータスのタスクが新しいタブの `tabpanel` に出ます。下の画像では、選んだタブは `未対応` ですが、`進行中` のタスクが出ています。編集と削除のボタンも押せます。一覧を薄くする、操作を止める、`aria-busy` を付ける、のどれかが要ります。本文の「残るリスク」と同じ件です。

   ![未対応を選んだ応答待ちの間、進行中のタスクが出ている画面](./designdiff-stale-list.png)

2. `tabpanel` が Tab キーの停止位置に加わりました。Radix の `TabsContent` の既定（`tabindex="0"`）です。フォーカスの枠が見出し「期限切れ」の文字に接して見えます。`TabsContent` に内側の余白を付けるか、枠の見え方を直すかを決めてください。

   ![tabpanel にフォーカスが当たった画面](./designdiff-panel-focus.png)
