# Day 17: マイタスクページ（自分のタスク一覧）を作ろう

## 前回の振り返り

Day 16 ではタスクのステータス変更機能と、作業時間を手動で記録する機能を実装しました。編集ダイアログでステータスを切り替え、作業した時間を後から記録できるようになったので今日はログイン中のユーザー専用の「マイタスク」ページに取り組みます。

---

## 今日のゴール

ログイン中のユーザーに割り当てられたタスクだけを表示する「マイタスク」ページを実装します。期限別のグループ表示とステータスタブで、今やるべきことをすぐに把握できるようにします。

![マイタスクページ。ステータスタブとプロジェクトフィルターの下に「期限切れ (1)」の見出しとカード1枚が並ぶ](./screenshots/day17/my-task.png)

> **今日のゴールライン**: ログイン中の自分だけのタスクを取得し、期限グループとタブで今やることを整理できれば OK。

## なぜこれを作るのか

複数のプロジェクトに参加していると自分が何をすべきか分からなくなります。

> **例え話**: マイタスクは「個人の受信トレイ」です。3つのプロジェクトに参加していて合計20個のタスクがある場合マイタスクページを開くだけで今日やるべき3つのタスクがすぐに分かります。

### マイタスクページの構成

```mermaid
flowchart TD
    A[マイタスクページ] --> B[ステータスTabs]
    A --> C[プロジェクトフィルター]
    A --> D[期限別グループ]
    D --> E[期限切れ]
    D --> F[今日が期限]
    D --> G[今後の予定]
    D --> H[期限なし]

    B --> I["api.task.getAll({<br/>assigneeId })"]
    C --> I
    I --> J[TaskCard表示]

    style A fill:#e3f2fd
    style E fill:#ffebee
    style F fill:#fff3e0
    style G fill:#e8f5e9
```

この図で見てほしいのはステータス Tabs（B）とプロジェクトフィルター（C）がどちらも同じ `api.task.getAll`（I）へ矢印を向けている点です。絞り込みの条件が増えても呼び出す API は1本のままです。取得したタスクを期限別に振り分けるのは画面側の仕事です。サーバーへ渡す条件は「誰のタスクか」「どの状態か」「どのプロジェクトか」の3つです。だからマイタスク専用の API を新しく作らずに済みます。

### やること / やらないこと

| やること | やらないこと |
|---------|-------------|
| `getCurrentUser` で自分の ID を取得 | useSession は使わない |
| `getAll({ assigneeId })` でフィルター | 専用の API エンドポイント |
| 期限別にグループ表示 | カレンダー表示 |
| ステータス Tabs で絞り込み | 検索機能（Day 20） |
| 編集・削除を TaskDialog で | 新規作成 |

### 新しく学ぶ概念

| 概念 | 読み方 | 役割 | 例え |
|------|--------|------|------|
| Tabs | タブ | コンテンツの切り替え UI | ファイルのタブ仕切り |
| グループ表示 | — | データを条件で分類 | 手紙を「緊急・普通・後回し」に分ける |
| date-only helper | — | 日付だけの値を時刻と切り分けて扱う | 「4/17」という日付札だけを比べる |
| `useMemo` | ユーズ・メモ | 計算結果をキャッシュして再利用 | メモ帳に書いておいて変わった時だけ書き直す |

## 実装ステップ一覧

| ステップ | 作業内容 | 所要時間 |
|---------|---------|---------|
| Step 1 | ページの最小構造を作る | 3分 |
| Step 2 | 自分の ID を取得してローディング処理 | 5分 |
| Step 3 | 自分のタスクを取得する | 5分 |
| Step 4 | ステータス Tabs を作る | 5分 |
| Step 5 | プロジェクトフィルターを追加 | 5分 |
| Step 6 | TaskGroupSection コンポーネントを作る | 7分 |
| Step 7 | 期限別グループに分類する | 7分 |
| Step 8 | グループごとにカード表示 | 5分 |
| Step 9 | 編集ハンドラーを実装する | 5分 |
| Step 10 | 削除ハンドラーを実装する | 5分 |
| Step 11 | ダイアログを配置する | 3分 |
| Step 12 | 動作確認 | 3分 |

**合計時間**: 約58分です。

表と Step 見出しの分数は説明とコードを読んで中身をつかむまでの目安です。コードを打ち込む Step では打ち込む時間と詰まって調べる時間がこの分数に加わります。

開発サーバーは前の Day から動かしたまま使います。止めてあるときは `npm run dev` で起動してから `http://localhost:3000` を開きます。

---

### Step 1 : ページの最小構造を作る（3分）

**ゴール**: マイタスクページの最小完成版を作ります。このファイルに以降のステップでコードを追加していきます。

**実装**:

```typescript
// filepath: src/app/my-task/page.tsx
'use client';

import { AppLayout } from '@/component/layout/app-layout';

// マイタスクページのコンポーネント
export default function MyTasksPage() {
  return (
    <AppLayout>
      <div className="flex flex-col gap-6">
        <h1 className="text-3xl font-bold tracking-tight">
          マイタスク
        </h1>
      </div>
    </AppLayout>
  );
}
```

> Day 08 で学んだ `AppLayout` でページをラップします。サイドバーと認証ガードが自動的に適用されます。この時点で使う import だけに絞っているので未使用の警告も出ません。

**確認ポイント**:
- ファイルを保存した
- `/my-task` にアクセスして「マイタスク」と表示される
- サイドバーが表示されている

---

### Step 2 : 自分の ID を取得してローディング処理（5分）

**ゴール**: ログイン中のユーザー情報を取得し、ローディング中はスピナーを表示します。

**実装**:

まずインポートを追加します。Step 1 のインポート部分を以下に**置き換えて**ください。

```typescript
// filepath: src/app/my-task/page.tsx
'use client';

import { useCallback, useMemo, useState } from 'react';
import { AppLayout } from '@/component/layout/app-layout';
import {
  PageLoadingSpinner,
} from '@/component/ui/loading-spinner';
import {
  hasPermission, isProjectMemberRole,
  type ProjectMemberRole,
} from '@/lib/constant/roles';
import { api } from '@/trpc/react';
```

ここで取り込む道具はこれから3つの役目に分かれます。`PageLoadingSpinner` は Day 09 でも使った読み込み中のスピナーで、ユーザー情報が届くまで画面を受け持ちます。`useCallback` は Step 5 で権限判定の関数を作るときに使います。残る `hasPermission` と `isProjectMemberRole` は Step 5 で「このプロジェクトでの自分の役割」を調べるための道具です。まだ出番のない名前も並びますがインポートを何度も書き足すより先にそろえておくと差分を追いやすくなります。

次に `MyTasksPage` の `return` の**前に**以下を追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// MyTasksPage内の先頭に追加
// ログイン中のユーザー情報を取得
const { data: currentUser, isLoading: isCurrentUserLoading } =
  api.auth.getCurrentUser.useQuery();
```

`api.auth.getCurrentUser` はいま誰がログインしているかをサーバーへ聞き直す手続きです。ブラウザが持っている情報をそのまま信じず、毎回サーバーに確かめます。ここで得た `currentUser.id` がこのあと「自分のタスクだけを取る」ための鍵になります。返り値に `currentUser` と `isCurrentUserLoading` という別名を付けているのは Step 3 でタスク側の読み込み状態も受け取るからです。同じ名前が2つ並ぶとどちらの読み込み状態なのか見分けられません。

ローディング中はスピナーを表示します。`return` の**前に**以下を追加してください。

```typescript
// filepath: src/app/my-task/page.tsx
// ローディング中はスピナーを表示
if (isCurrentUserLoading) {
  return (
    <AppLayout>
      <PageLoadingSpinner />
    </AppLayout>
  );
}
```

この分岐が無いと `currentUser` がまだ届いていない一瞬のあいだに本文が描かれます。そのときタスクの取得は Step 3 の `enabled` で止まっているため画面には「タスクが0件」のときとまったく同じ見た目が出ます。読者にはどちらか区別できず、自分のタスクが消えたと誤解させます。スピナーを `AppLayout` の中に置くのはヘッダーやサイドバーを出したまま中身だけを差し替えるためです。外に置くと読み込みのたびに画面全体が消え、位置がずれたように見えます。

**確認ポイント**:
- ファイルを保存した
- ブラウザの DevTools（F12 → Network タブ）で `getCurrentUser` リクエストが飛んでいる
- ページアクセス時に一瞬スピナーが表示された後、「マイタスク」が表示される

#### 認証情報の取得方法

| 方法 | API | 用途 |
|------|-----|------|
| セッション確認 | `api.auth.getSession` | ログイン状態チェック |
| 現在のユーザー | `api.auth.getCurrentUser` | ユーザー詳細情報 |
| プロジェクト内のメンバー取得 | `api.search.getMembersByProject` | `TaskDialog` の担当者選択用 |

> `api.auth.getCurrentUser` はログイン中のユーザーの ID や名前を返します。この ID を使って「自分のタスク」を絞り込みます。

---

### Step 3 : 自分のタスクを取得する（5分）

**ゴール**: `assigneeId` でフィルターして自分のタスクだけを取得します。

**実装**:

Step 2 で追加した `currentUser` の取得と early return の**あいだ**に以下を追加します。hooks を `return` より前に置くためです。

```typescript
// filepath: src/app/my-task/page.tsx
// 自分に割り当てられたタスクだけを取得
const { data: tasks, isLoading } =
  api.task.getAll.useQuery(
    { assigneeId: currentUser?.id },
    { enabled: !!currentUser },
  );
```

このページの主役は `assigneeId: currentUser?.id` という1行です。Day 13 のタスク一覧では全員分を取っていました。今回は担当者を自分に固定して取り直します。新しい API を作らずに済むのは `getAll` がすでに担当者での絞り込みを受け付けるからです。第2引数の `enabled: !!currentUser` は `currentUser` が届くまでこの通信を止めておく指定です。これを外すと `assigneeId` は `undefined` のまま送られ、他人のタスクまで混ざった一覧が一瞬表示されます。

この書き方には弱点もあります。`currentUser` の取得そのものが失敗したときも `undefined` のままなのでタスクの通信は止まり続けます。画面には「タスクが0件」と同じ見た目が出ます。実務ではこちらの `error` も受け取って失敗したときだけ別の案内を出す形にします。

タスクキャッシュ操作用のユーティリティを追加します。tasks の取得の**下に**以下を追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// tRPCキャッシュ操作用ユーティリティ
// ⚠️ hooks はすべて early return より前に置く
const utils = api.useUtils();
```

> **React の hooks ルール**: `useQuery` や `useUtils` などの hooks はコンポーネントのトップレベルに配置し、`if` 文や `return` の後に置いてはいけません。hooks の呼び出し順序が変わるとエラーになるため early return（`if (isLoading) return ...`）は必ず全 hooks 定義の後に書きます。

ローディングの条件も更新します。Step 2 で追加した `if (isCurrentUserLoading)` を以下に**置き換えて**ください。

```typescript
// filepath: src/app/my-task/page.tsx
// 全 hooks 定義後にローディング判定（hooks の後に early return）
if (isCurrentUserLoading || isLoading) {
  return (
    <AppLayout>
      <PageLoadingSpinner />
    </AppLayout>
  );
}
```

**確認ポイント**:
- ブラウザの DevTools（F12 → Network タブ）で `getAll` リクエストに `assigneeId` パラメータが含まれている
- 自分に割り当てられたタスクだけが返る
- `npm run dev` でエラーが出ていない

> `enabled: !!currentUser` は「currentUser が取得できてから API を呼ぶ」という設定です。Day 12 で学んだパターンです。currentUser 未取得のまま呼ぶと全タスクが返ってしまいます。

#### getAll パラメータの活用

| パラメータ | 値 | 効果 |
|-----------|-----|------|
| `assigneeId` | 自分の ID | 自分のタスクだけ取得 |
| `status` | `'TODO'` | TODO のみ取得 |
| `projectId` | プロジェクト ID | 特定プロジェクトだけ |

---

### Step 4 : ステータス Tabs を作る（5分）

**ゴール**: ステータスで絞り込むタブ UI を追加します。

**実装**:

まずインポートを追加します。ファイル先頭のインポート部分に以下を**追加**してください。

```typescript
// filepath: src/app/my-task/page.tsx
// インポートに追加
import { keepPreviousData } from '@tanstack/react-query';
import {
  Tabs, TabsContent, TabsList, TabsTrigger,
} from '@/component/ui/tabs';
import {
  isTaskStatus, TASK_STATUS,
  TASK_STATUS_LABELS, type TaskStatus,
} from '@/lib/constant/status';
```

次に `MyTasksPage` の**外側**（`export default function MyTasksPage()` の前、ファイルのトップレベル）に定数を定義します。

```typescript
// filepath: src/app/my-task/page.tsx
// コンポーネントの外側に定数を定義
const ACTIVE_STATUSES: TaskStatus[] = [
  TASK_STATUS.TODO,
  TASK_STATUS.IN_PROGRESS,
  TASK_STATUS.IN_REVIEW,
  TASK_STATUS.DONE,
];
```

この配列はタブに並べるステータスと、その並び順の両方を決めています。`'TODO'` という文字列を直接書かず、`TASK_STATUS.TODO` を使います。Day 13 から続けている書き方です。定数にしておくと綴りの間違いは TypeScript が先に止めてくれます。`CANCELLED` は個別タブに入れません。取り消し済みだけを選ぶ場面は少ないためです。ただし「すべて」は絞り込みを外すので、取り消し済みのタスクも一覧に残ります。

```typescript
// filepath: src/app/my-task/page.tsx
// ステータス定数からタブを動的に生成
const STATUS_TABS: {
  label: string;
  value: TaskStatus | 'all';
}[] = [
  { label: 'すべて', value: 'all' },
  ...ACTIVE_STATUSES.map((status) => ({
    label: TASK_STATUS_LABELS[status],
    value: status,
  })),
];
```

`STATUS_TABS` を手で4行書き並べず、`ACTIVE_STATUSES` から作っているところが肝心です。タブのラベルは `TASK_STATUS_LABELS` から引くので日本語の表記を変えたいときも、この画面には手を入れずに済みます。先頭の `{ label: 'すべて', value: 'all' }` だけ別に書いてあるのはこれがステータスではなく「絞り込みなし」を表す特別な値だからです。型を `TaskStatus | 'all'` と書いてあるのも、その特別扱いを型の上で示すためです。

`MyTasksPage` 内の `currentUser` 取得の**前に**state を追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// タブの選択状態を管理
const [activeTab, setActiveTab] =
  useState<TaskStatus | 'all'>('all');
```

選んでいるタブを `useState` で覚えます。初期値は `'all'` なのでページを開いた直後は全ステータスのタスクが並びます。この state は次のブロックで `useQuery` の引数につなぎます。だからタブを押すだけで絞り込み条件が変わり、tRPC がタスクを取り直します。押されたタブの中身を自分で数える処理は要りません。

Step 3 の `useQuery` を以下に**置き換えて**ください。ステータスフィルターを追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// ステータスフィルターを追加した版
const { data: tasks, isLoading } =
  api.task.getAll.useQuery(
    {
      assigneeId: currentUser?.id,
      status: activeTab === 'all'
        ? undefined : activeTab,
    },
    {
      enabled: !!currentUser,
      // タブや絞り込みを変えるたびに isLoading が true に戻ると、
      // ページ全体がスピナーに替わってタブのフォーカスが消える。
      // 前の結果はローディング判定のためだけに保持し、別条件の一覧としては出さない。
      placeholderData: keepPreviousData,
    },
  );
```

`status: activeTab === 'all' ? undefined : activeTab` は「すべて」タブのときだけ条件そのものを外す書き方です。ここで `'all'` をそのままサーバーへ送るとリクエストが失敗します。`task.getAll` の `status` は `TODO` や `DONE` といった決まった値しか受け取らないので `'all'` は入力チェックの段階で弾かれるからです。0件が返るのではなく、エラーになります。絞り込みを外したいときは値を空にするのではなく項目ごと `undefined` にする、と覚えてください。そして `useQuery` の引数に `activeTab` が入ったのでタブを押すたびにこの query は新しい条件で走り直します。取り直しの処理を自分で書く場所はありません。

`placeholderData: keepPreviousData` は次の結果が届くまで前の結果を内部へ残す指定です。この指定が無いとタブを押すたびに `isLoading` が `true` へ戻ります。Step 3 の分岐はページ全体をスピナーへ替えるので、キーボードで選んでいたタブそのものが画面から外れます。フォーカスとはキーボードの入力を受け取っている要素のことです。タブが外れると矢印キーでの移動を続けられません。内部へ残った前の結果は前の絞り込み条件の一覧なので、新しいタブの一覧としては出しません。出してしまうと、たとえば「未対応」を選んだのに「進行中」のタスクを編集できてしまいます。

前の結果を画面へ混ぜないため、query の下に `visibleTasks` も追加します。取得中は空配列にし、取得済みのときだけ `tasks` を使います。

```typescript
// filepath: src/app/my-task/page.tsx
// 前の条件の一覧を新しいタブへ出さない
const visibleTasks = useMemo(() => {
  // 保持データは前の絞り込み条件の一覧なので、選んだタブの内容として出すと
  // 別ステータスのタスクを操作できてしまう。応答が来るまでは一覧を出さない。
  return isPlaceholderData ? [] : (tasks ?? []);
}, [isPlaceholderData, tasks]);
```

`isPlaceholderData` が `true` のあいだは前の条件の結果なので、一覧そのものを空にします。カードを残すと別ステータスのタスクを編集できてしまうため、見た目は取得中へ統一します。`false` へ戻れば新しい条件の `tasks` がそのまま使われます。

JSX の `<h1>` タグの**下に**タブ UI を追加します。

```typescript
{/* filepath: src/app/my-task/page.tsx */}
{/* フィルターエリアとタブパネルのコンテナ */}
<Tabs
  value={activeTab}
  onValueChange={(v) => {
    if (v === 'all' || isTaskStatus(v)) setActiveTab(v);
  }}
  className="flex flex-col gap-6"
>
  <div className="flex flex-col sm:flex-row gap-4 items-center">
    <TabsList className="w-full sm:w-auto">
      {STATUS_TABS.map((tab) => (
        <TabsTrigger key={tab.label} value={tab.value}>
          {tab.label}
        </TabsTrigger>
      ))}
    </TabsList>
  </div>

  {/* タブは aria-controls で tabpanel を指すので、選んでいるタブの一覧を TabsContent で包む */}
  <TabsContent value={activeTab} aria-busy={isPlaceholderData} className="mt-0 flex flex-col gap-6 p-2">
    {/* タスク一覧は Step 8 でここへ追加します */}
  </TabsContent>
</Tabs>
```

`TabsContent` は選んでいるタブの中身を入れる箱です。Radix UI のタブは `aria-controls` という属性で中身の id を指します。Step 8 までは中身が空ですが要素だけは先に置きます。こうしておくと一覧を足す場所が決まり、タブと中身の結び付きも保たれます。

> `onValueChange` が渡してくる値は `string` なので `isTaskStatus(v)` 型ガードで `TaskStatus` 型かを判定してから `setActiveTab` に渡します。`as TaskStatus` のような型アサーションは使わず、実行時に値を検証します。

**確認ポイント**:
- タブが横並びで表示される
- タブ切り替え後、DevTools の Network タブで `getAll` の入力と Response が選んだステータスに変わることを確認する。カードの表示は Step 8 の後に確認する
- `npm run dev` でエラーが出ていない

下の画像は Step 8 まで書き終えた完成後の画面です。赤枠の中がこの Step で足したタブです。いまの自分の画面には右上のプロジェクト絞り込みも、下のカードもまだ出ていません。絞り込みは Step 5、期限別の見出しとカードは Step 7 と Step 8 で足します。

![完成後のマイタスクページ。赤枠の中に「すべて」「未対応」「進行中」「レビュー中」「完了」の5つのタブが横並びになっている](./screenshots/day17/status-tabs.png)

---

### Step 5 : プロジェクトフィルターを追加（5分）

**ゴール**: プロジェクトでも絞り込めるようにします。

**実装**:

インポートを追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// インポートに追加
import {
  Select, SelectContent, SelectItem,
  SelectTrigger, SelectValue,
} from '@/component/ui/select';
```

`Select` は Day 13 のタスク一覧でも使った shadcn/ui のドロップダウンです。5つの名前を一度に取り込むのはこの部品が入れ物・引き金・中身・項目・表示文字と、役割ごとに分かれているためです。ブラウザ標準の `<select>` タグ1つで済ませない代わりに、開いたときの見た目や項目の並びを細かく作り込めます。

選んだプロジェクトを覚える state を追加します。置き場所は Step 4 で追加した `activeTab` の `useState` の**すぐ下**です。`currentUser` の取得よりも上になります。

```typescript
// filepath: src/app/my-task/page.tsx
// activeTab の useState のすぐ下に追加
// プロジェクトフィルターの状態管理
const [filterProject, setFilterProject] =
  useState<string>('all');
```

ここまで上に置くのはこの Step の後半で書き換える tasks の `useQuery` が `filterProject` を読むからです。`const` で作った名前は宣言した行より上では使えません。この state を hooks の最後（`utils` の下）に置いたとします。書き換えた `useQuery` の行はそれより上にあるので `Block-scoped variable 'filterProject' used before its declaration` という型エラーが出ます。ブラウザで開くと `Cannot access 'filterProject' before initialization` というエラーが出てページが表示されません。

プロジェクト一覧の取得は Step 2 で追加した `currentUser` の取得の**すぐ下**に追加します。tasks の取得よりも上です。

```typescript
// filepath: src/app/my-task/page.tsx
// currentUser の取得のすぐ下に追加
// プロジェクト一覧を取得
const { data: projects } =
  api.project.getAll.useQuery();
```

`projects` はドロップダウンの選択肢と次に作るロールの対応表の両方で使います。サーバーから取るものを上にまとめておくと下の計算がどのデータを使っているかを追いやすくなります。

TaskCard の編集・削除ボタンの表示可否はログインユーザーがそのタスクの属するプロジェクトで何のロールかによって決まります。プロジェクトごとのロールを引けるようにしておきます。置き場所は `const utils = api.useUtils();` の**下**です。ローディング判定の `if` よりは上になります。中で `currentUser` と `projects` の両方を読むのでこの2つより下に置きます。

```typescript
// filepath: src/app/my-task/page.tsx
// プロジェクトごとのログインユーザー自身のロールを引けるようにする
const myRoleByProject = useMemo(() => {
  const map = new Map<string, ProjectMemberRole>();
  const userId = currentUser?.id;
  if (!userId || !projects) {
    return map;
  }
  for (const project of projects) {
    const me = project.members?.find(
      (member) => member.userId === userId,
    );
    if (me && isProjectMemberRole(me.role)) {
      map.set(project.id, me.role);
    }
  }
  return map;
}, [projects, currentUser?.id]);
```

ここで作っているのはプロジェクト ID を渡すと自分のロールが返ってくる対応表です。マイタスクは複数のプロジェクトのタスクが混ざりうる画面です。初期データでは1プロジェクト分しか並びませんがプロジェクトを増やすとこの対応表が効いてきます。カードを描くたびに `projects` の配列を端から探すとタスクの件数だけ探し直しが起きます。先に `Map` へ入れておけばあとは1件ずつ引くだけで済みます。`useMemo` で包んであるのはこの対応表を再描画のたびに作り直させないためです。第2引数の `[projects, currentUser?.id]` に挙げた2つが変わったときだけ、中の処理がもう一度走ります。`isProjectMemberRole(me.role)` を通してから `Map` へ入れているのはデータベースから来た文字列を `as` で型に押し込まず、実行時に確かめてから使うためです。

続けてそのロールから編集・削除の権限を判定する関数を `myRoleByProject` の**下に**追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// ロールから編集・削除の権限を判定する
const canEditProject = useCallback(
  (projectId: string) => {
    const role = myRoleByProject.get(projectId);
    return role ? hasPermission(role, 'canEdit') : false;
  },
  [myRoleByProject],
);

const canDeleteProject = useCallback(
  (projectId: string) => {
    const role = myRoleByProject.get(projectId);
    return role ? hasPermission(role, 'canDelete') : false;
  },
  [myRoleByProject],
);
```

> Day 13 のタスク一覧ページと同じパターンです。`myRoleByProject` でプロジェクト ID からロールを引き、`canEditProject` / `canDeleteProject` でそのロールに編集・削除の権限があるかを判定します。閲覧者（VIEWER）ロールのプロジェクトでは両方 `false` になります。

**確認ポイント**:
- `myRoleByProject` / `canEditProject` / `canDeleteProject` が定義できた
- `npm run dev` でエラーが出ていない

Step 4 の `useQuery` を以下に**置き換えて**ください。場所はそのままで中身だけを入れ替えます。プロジェクトフィルターを追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// プロジェクトフィルターも追加した最終版
const { data: tasks, isLoading } =
  api.task.getAll.useQuery(
    {
      assigneeId: currentUser?.id,
      status: activeTab === 'all'
        ? undefined : activeTab,
      projectId: filterProject === 'all'
        ? undefined : filterProject,
    },
    {
      enabled: !!currentUser,
      // タブや絞り込みを変えるたびに isLoading が true に戻ると、
      // ページ全体がスピナーに替わってタブのフォーカスが消える。
      // 前の結果はローディング判定のためだけに保持し、別条件の一覧としては出さない。
      placeholderData: keepPreviousData,
    },
  );
```

`projectId` の行が増えても形は `status` のときとまったく同じです。「`'all'` なら `undefined`」という同じ判断を、条件ごとに1行ずつ並べています。絞り込みが3つ4つに増えてもこの形のまま足していけます。`useQuery` の第1引数に並んだ値のどれか1つでも変われば tRPC はその組み合わせで取り直します。だからタブとドロップダウンを同時に使った絞り込みも、追加の処理なしで動きます。

Step 4 で追加した `</TabsList>` の**下に**（フィルター行の `</div>` の前に）Select を追加します。

```typescript
{/* filepath: src/app/my-task/page.tsx */}
{/* プロジェクトフィルターのSelect UI */}
<div className="ml-auto w-full sm:w-[200px]">
  <Select
    value={filterProject}
    onValueChange={setFilterProject}>
    <SelectTrigger>
      <SelectValue
        placeholder="すべてのプロジェクト" />
    </SelectTrigger>
    <SelectContent>
      <SelectItem value="all">
        すべてのプロジェクト
      </SelectItem>
      {projects?.map((p) => (
        <SelectItem key={p.id} value={p.id}>
          {p.name}
        </SelectItem>
      ))}
    </SelectContent>
  </Select>
</div>
```

> Day 13 のタスク一覧と同じフィルターパターンです。Tabs（ステータス）と Select（プロジェクト）を組み合わせて複数条件で絞り込みます。

**確認ポイント**:
- プロジェクト選択ドロップダウンがタブの右側に表示される
- 選択後、DevTools の Network タブで `getAll` の入力に選んだ `projectId` が入り、Response がそのプロジェクトのタスクだけになることを確認する。カードの表示は Step 8 の後に確認する
- `npm run dev` でエラーが出ていない

---

### Step 6 : TaskGroupSection コンポーネントを作る（7分）

**ゴール**: タスクをグループごとに表示する共通コンポーネントを作ります。このコンポーネントは同じファイル内に定義します。

**実装**:

まずインポートを追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// インポートに追加
import { TaskCard } from '@/component/task/task-card';
import type { TaskPriority }
  from '@/lib/constant/priority';
import { cn } from '@/lib/utils';
```

`MyTasksPage` の**外側**（`STATUS_TABS` 定数の下、`export default function` の前）に Props 型を定義します。

```typescript
// filepath: src/app/my-task/page.tsx
// グループセクションのProps型定義
interface TaskGroupSectionProps {
  title: string;
  titleClassName?: string;
  tasks: Array<{
    id: string;
    title: string;
    description: string | null;
    status: TaskStatus;
    priority: TaskPriority;
    dueDate: Date | null;
    assignee: {
      name: string | null;
      email: string;
      avatar: string | null;
    } | null;
    projectId: string;
    timeSpentMinutes: number;
  }>;
```

残りは親から受け取る関数と判定です。`onEdit` と `onDelete` はボタンを押したときの処理、
`onTimeLogSuccess` は時間を記録できたときの合図です。
`canEditProject` と `canDeleteProject` はそのプロジェクトで編集や削除をしてよいかを返します。

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
  onEdit: (id: string) => void;
  onDelete: (id: string) => void;
  onTimeLogSuccess: () => void;
  canEditProject: (projectId: string) => boolean;
  canDeleteProject: (projectId: string) => boolean;
}
```

> `tasks` の型は `api.task.getAll` が返す配列の要素に合わせています。`TaskCard` コンポーネントが受け取る props と一致させることで、型エラーなくデータを渡せます。

#### TaskGroupSectionProps の解説

| プロパティ | 型 | 役割 |
|-----------|-----|------|
| `title` | `string` | グループのタイトル（「期限切れ」等） |
| `titleClassName` | `string?` | タイトルの色クラス（赤・オレンジ等） |
| `tasks` | `Array<...>` | 表示するタスクの配列 |
| `onEdit` | `(id: string) => void` | 編集ボタン押下時のコールバック |
| `onDelete` | `(id: string) => void` | 削除ボタン押下時のコールバック |
| `onTimeLogSuccess` | `() => void` | 作業時間の記録に成功したときの合図 |
| `canEditProject` | `(projectId: string) => boolean` | プロジェクト ID から編集可否を判定する関数 |
| `canDeleteProject` | `(projectId: string) => boolean` | プロジェクト ID から削除可否を判定する関数 |

先に作業時間を記録したあとに一覧を取り直すための関数を用意します。
これは `MyTasksPage` の中で使うので**Step 5 で書いた `canDeleteProject` の下**へ追加してください。
このあと作る `TaskGroupSection` の中ではありません。

```typescript
// filepath: src/app/my-task/page.tsx
// MyTasksPage 内: canDeleteProject の下に追加
const handleTimeLogSuccess =
  useCallback(() => {
    utils.task.getAll.invalidate();
  }, [utils.task.getAll]);
```

この関数が無いとマイタスク画面で作業時間を記録しても表示が変わりません。
`TaskCard` は記録に成功したことを親へ伝えるだけなので取り直しは親側で行います。
`utils` は Step 3 で書いた `const utils = api.useUtils();` をそのまま使います。

Props 型の**下に**コンポーネント本体を追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// タスクが0件なら何も表示しない
const TaskGroupSection = ({
  title, titleClassName,
  tasks, onEdit, onDelete,
  onTimeLogSuccess,
  canEditProject, canDeleteProject,
}: TaskGroupSectionProps) => {
  if (tasks.length === 0) return null;

  return (
    <div className="space-y-4">
      <h2 className={cn(
        'text-xl font-semibold flex items-center gap-2',
        titleClassName,
      )}>
        {title} ({tasks.length})
      </h2>
```

最初の `if (tasks.length === 0) return null;` がこのコンポーネントで一番効いている1行です。`null` を返すとそのグループは見出しごと画面から消えます。期限切れのタスクが1件もない人の画面に「期限切れ (0)」という見出しだけ残ると読む人はそこで一瞬とまどいます。この判断をコンポーネントの中に置いたので呼び出す側は4つのグループをただ並べるだけで済みます。見出しに `({tasks.length})` と件数を添えているのは開かなくても量が分かるようにするためです。

続けてタスクカードのグリッド表示部分です。上のコードブロックの `</h2>` の**直後に**追加してください。

```typescript
{/* filepath: src/app/my-task/page.tsx */}
{/* TaskGroupSection のグリッド表示部分 */}
      <div className="grid gap-6 sm:grid-cols-2
        lg:grid-cols-3 xl:grid-cols-4">
        {tasks.map((task) => (
          <TaskCard
            key={task.id}
            id={task.id}
            title={task.title}
            description={task.description}
            status={task.status}
            priority={task.priority}
            dueDate={task.dueDate}
            assignee={task.assignee}
            onEdit={onEdit}
            onDelete={onDelete}
            onTimeLogSuccess={onTimeLogSuccess}
            canEdit={canEditProject(task.projectId)}
            canDelete={canDeleteProject(task.projectId)}
            timeSpentMinutes={task.timeSpentMinutes}
          />
        ))}
```

`))}` で `map` を閉じ、`</div>` を2つ、`);` で `return` を閉じ、最後の `};` で `TaskGroupSection` そのものを閉じます。開いた順と逆に閉じるのはこの教材で何度も出てくる決まりです。

```typescript
      {/* filepath: src/app/my-task/page.tsx（同じファイルの続き） */}
      </div>
    </div>
  );
};
```

> `canEditProject` / `canDeleteProject` は `MyTasksPage` から渡された関数です。`TaskGroupSection` 自身はロールを判定せず、渡された関数をそのまま `task.projectId` に適用するだけにすることで、権限ロジックが1か所（`MyTasksPage`）にまとまります。渡し忘れると `TaskCard` のデフォルト値（`true`）が使われ、閲覧者（VIEWER）にも編集・削除ボタンが表示されてしまいます。

> `cn()` は `clsx` + `tailwind-merge` のユーティリティです。条件付きでクラス名を結合できます。`titleClassName` に `"text-destructive"` を渡すとタイトルが赤色になります。

> `timeSpentMinutes` を渡しているのはカードに出る「合計作業時間」を実際の記録に合わせるためです。渡さないと `TaskCard` の既定値 0 が使われ、時間を記録済みのタスクでも `0m` と表示されます。「時間記録」ボタンで記録すると `onTimeLogSuccess` が `MyTasksPage` の `handleTimeLogSuccess` を呼び、一覧を取り直すので数字はその場で変わります。

**確認ポイント**:
- ファイルを保存した
- `npm run dev` でエラーが出ていない
- まだ画面に変化はない（次の Step で使う）

---

### ここまでのインポート一覧（中間確認）

ここまでの Step 1〜6 で追加したインポートをまとめます。ファイル先頭が以下の状態になっていることを確認してください。

| インポート元 | インポート内容 | 追加 Step |
|-------------|---------------|---------|
| `react` | `useCallback`, `useMemo`, `useState` | Step 2 |
| `@/lib/constant/roles` | `hasPermission`, `isProjectMemberRole`, `ProjectMemberRole`（type） | Step 2 |
| `@/component/layout/app-layout` | `AppLayout` | Step 1 |
| `@/component/ui/loading-spinner` | `PageLoadingSpinner` | Step 2 |
| `@/trpc/react` | `api` | Step 2 |
| `@tanstack/react-query` | `keepPreviousData` | Step 4 |
| `@/component/ui/tabs` | `Tabs`, `TabsContent`, `TabsList`, `TabsTrigger` | Step 4 |
| `@/lib/constant/status` | `isTaskStatus`, `TASK_STATUS`, `TASK_STATUS_LABELS`, `TaskStatus` | Step 4 |
| `@/component/ui/select` | `Select`, `SelectContent`, `SelectItem`, `SelectTrigger`, `SelectValue` | Step 5 |
| `@/component/task/task-card` | `TaskCard` | Step 6 |
| `@/lib/constant/priority` | `TaskPriority`（type） | Step 6 |
| `@/lib/utils` | `cn` | Step 6 |

**確認ポイント**:
- 上記のインポートがすべて揃っている
- `npm run dev` でインポートエラーが出ていない

---

### Step 7 : 期限別グループに分類する（7分）

**ゴール**: タスクを期限で4つのグループに分類します。完成版のコードと同じ `dateOnlyFromValue()` / `localDateOnly()` を使い、日付だけを比較します。

**実装**:

インポートを追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// インポートに追加（日付 helper）
import {
  dateOnlyFromValue,
  dateOnlyToUtcStartIso,
  localDateOnly,
} from '@/lib/date';
```

Step 5 で置き換えた tasks の `useQuery` の**下に**以下を追加します。`useMemo` の中の処理も最後に書く依存配列も `tasks` を読むからです。Step 5 の `filterProject` と同じで `tasks` も宣言した行より上では使えません。tasks の取得より上に置くと `Block-scoped variable 'tasks' used before its declaration` という型エラーが出ます。`currentUser` や `projects` の取得のすぐ下もこの範囲に入ります。

この日のまとめに載せる完成コードでは同じ `groupedTasks` がハンドラーより後ろに置かれています。置いてよいのは tasks の `useQuery` より下でローディング判定の `if` より上の範囲です。`if` より下に置けないのは Step 3 で見た hooks のルールがあるためです。この範囲の中なら位置が違っても動きは変わりません。並びが違っても写し間違いではありません。

`useMemo` で4グループに分類するロジックを追加します。入力は `tasks` ではなく、前の条件の結果を外した `visibleTasks` にします。比較に使う「今日」のキーも、この中で作ります。

```typescript
// filepath: src/app/my-task/page.tsx
// タスクを期限別に4グループへ振り分ける前半
const groupedTasks = useMemo(() => {
  const overdue: typeof tasks = [];
  const today: typeof tasks = [];
  const upcoming: typeof tasks = [];
  const noDueDate: typeof tasks = [];
  const todayKey = localDateOnly(new Date());

  for (const t of visibleTasks) {
    if (!t.dueDate) {
      noDueDate.push(t);
      continue;
    }

    const dueDateKey = dateOnlyFromValue(t.dueDate);

    if (dueDateKey === todayKey) {
      today.push(t);
    } else if (dueDateKey < todayKey) {
      overdue.push(t);
    } else {
      upcoming.push(t);
    }
  }
```

`localDateOnly(new Date())` はいまのブラウザの日付を `2026-04-17` のような文字列にそろえて返します。時刻を落として日付だけにするのがねらいです。`new Date()` のまま比べると同じ「今日」でも 9時00分 と 18時30分 は別物として扱われ、今日が期限のタスクは1件も一致しません。文字列にそろえてしまえば比較は普通の文字列の大小で足ります。`2026-04-16` は `2026-04-17` より小さい、という並びが日付の前後とそのまま一致するからです。

`todayKey` は振り分けを計算するときの日付です。依存配列は `[visibleTasks]` なので日付が変わっただけでは再計算されません。日をまたいで開いたままにした場合はページを再読み込みしてください。

振り分けの順番には意味があります。先に `!t.dueDate` を見て期限なしを抜き、そのあとで期限ありのタスクだけを3つに分けます。こうすると以降の比較では `dueDate` が必ず存在するので値が無い場合を毎回確かめずに済みます。`continue` は「この1件はここまで次のタスクへ」という合図です。比較そのものは `dateOnlyFromValue()` で `YYYY-MM-DD` にそろえてから行うため時刻やタイムゾーンの違いに振り回されません。等しければ今日、小さければ期限切れ、それ以外が今後の予定になります。

```mermaid
flowchart TB
    T["visibleTasks: 1本の配列"] --> Q1{"dueDate はあるか"}
    Q1 -->|"無い"| N["noDueDate"]
    Q1 -->|"有る"| Q2{"todayKey と比べる"}
    Q2 -->|"同じ"| TD["today"]
    Q2 -->|"小さい"| OV["overdue"]
    Q2 -->|"大きい"| UP["upcoming"]
```

1本の配列が4つの箱へ割れます。上の分岐を先に置くのはここから下では `dueDate` が必ず存在すると決まるからです。順番を入れ替えると期限なしのタスクを日付として比べることになります。

```typescript
// filepath: src/app/my-task/page.tsx
// 同じ useMemo の続き
  return { overdue, today, upcoming, noDueDate };
}, [visibleTasks]);
```

`return` を `useMemo` の中に置いたので4つの配列は `visibleTasks` が変わったときだけ作り直されます。その条件を決めているのが最後の依存配列 `[visibleTasks]` です。ここを `[]` にするとまだ何も届いていない空の状態で結果が固定され、タスクが届いても画面は空のままになります。逆に `useMemo` を外すと描き直しのたびに全件の振り分けをやり直します。ここで省けるのはその計算です。`React.memo` を使っていない今の構成では描き直しの回数そのものは変わりません。

**確認ポイント**:
- ファイルを保存した
- `npm run dev` でエラーが出ていない
- `MyTasksPage` の中で、`groupedTasks` の `useMemo` を閉じた直後に `console.log(groupedTasks);` を一時的に追加する
- ページを再読み込みし、DevTools（F12キー → Console タブ）で4つの配列を確認する
- 確認が終わったらその `console.log` は必ず削除する

#### なぜ date-only helper を使うのか

| 方法 | 問題点 | 推奨度 |
|------|--------|--------|
| `dueDate === now` | 時刻まで完全一致が必要で、ほぼ一致しない | ❌ |
| `new Date(t.dueDate) < new Date()` | タイムゾーン境界で前日・翌日にずれやすい | △ |
| `dateOnlyFromValue()` / `localDateOnly()` | `YYYY-MM-DD` にそろえて安全に比較できる | ✅ |

> 完成版のコードでは `dueDate` を
> `new Date()` にして比較するのではなく、
> `dateOnlyFromValue()` と `localDateOnly()` で
> `YYYY-MM-DD` に正規化して比較します。
> こうするとタイムゾーン境界で前日・翌日に
> ずれる事故を防げます。

#### 4つのグループ

| グループ・表示 | 条件 |
|---------------|------|
| **期限切れ**<br>色: 赤<br>意味: 期限切れ。すぐ対応 | 期限 < 今日 |
| **今日が期限**<br>色: オレンジ<br>意味: 今日中にやること | `dateOnlyFromValue(期限) === localDateOnly(今日)` |
| **今後の予定**<br>色: 通常<br>意味: 今後の予定 | 期限 > 今日 |
| **期限なし**<br>色: 通常<br>意味: 期限未設定 | 期限なし |

---

### Step 8 : グループごとにカード表示（5分）

**ゴール**: Step 6 で作った `TaskGroupSection` を使い、各グループのタスクを表示します。

**実装**:

Step 9・10 でハンドラーを本実装しますが先に JSX を書くために仮の関数を用意します。

```typescript
// filepath: src/app/my-task/page.tsx
// 仮実装（Step 9 で handleEdit、
// Step 10 で handleDelete を本実装に置換する）
const handleEdit = (taskId: string) => {
  void taskId;
};
const handleDelete = (_taskId: string) => {};
```

> `const` は同一スコープで再宣言できません。Step 9・10 では上の2つの仮関数を**削除してから**本実装を書いてください。

**確認ポイント**: `npm run dev` で TypeScript エラーが出ていないことを確認します。

Step 4 で用意した `{/* タスク一覧は Step 8 でここへ追加します */}` を消し、その場所へ4つのグループを順番に追加します。

```typescript
{/* filepath: src/app/my-task/page.tsx */}
{/* 期限切れグループ（赤色タイトル） */}
<TaskGroupSection
  title="期限切れ"
  titleClassName="text-destructive"
  tasks={groupedTasks.overdue ?? []}
  onEdit={handleEdit}
  onDelete={handleDelete}
  onTimeLogSuccess={handleTimeLogSuccess}
  canEditProject={canEditProject}
  canDeleteProject={canDeleteProject}
/>

{/* 今日が期限のグループ（オレンジ色タイトル） */}
<TaskGroupSection
  title="今日が期限"
  titleClassName="text-orange-500"
  tasks={groupedTasks.today ?? []}
  onEdit={handleEdit}
  onDelete={handleDelete}
  onTimeLogSuccess={handleTimeLogSuccess}
  canEditProject={canEditProject}
  canDeleteProject={canDeleteProject}
/>
```

`titleClassName` に渡している色がこの2つの違いです。期限切れは `text-destructive` で赤、今日が期限は `text-orange-500` でオレンジにします。同じ `TaskGroupSection` を色違いで使い回せるのは Step 6 で見出しの色をコンポーネントの中に固定せず、外から受け取る形にしておいたからです。4つの配列は `[]` で初期化されるので実際には必ず配列です。末尾の `?? []` は値が無い場合にも空配列を渡す防御的な指定ですが、このコードでは無くても型検査を通ります。

```typescript
{/* filepath: src/app/my-task/page.tsx */}
{/* 今後の予定グループ */}
<TaskGroupSection
  title="今後の予定"
  tasks={groupedTasks.upcoming ?? []}
  onEdit={handleEdit}
  onDelete={handleDelete}
  onTimeLogSuccess={handleTimeLogSuccess}
  canEditProject={canEditProject}
  canDeleteProject={canDeleteProject}
/>

{/* 期限なしグループ */}
<TaskGroupSection
  title="期限なし"
  tasks={groupedTasks.noDueDate ?? []}
  onEdit={handleEdit}
  onDelete={handleDelete}
  onTimeLogSuccess={handleTimeLogSuccess}
  canEditProject={canEditProject}
  canDeleteProject={canDeleteProject}
/>
```

今後の予定と期限なしには `titleClassName` を渡していません。色を付けないのは、急ぎではないからです。4つ全部を目立たせるとどれから手を付ければよいか分からなくなります。色で急かすのは赤とオレンジの2つだけにとどめます。並べる順番も上から「期限切れ・今日・今後・期限なし」と、締め切りが近い順にしてあります。画面を開いた人の目が最初に届く場所へ、いちばん急ぐタスクを置くためです。

タスクが0件の場合のメッセージも追加します。先に Step 4 で書いた useQuery の分割代入へ `isPlaceholderData` を足します。先頭の行をこの形に書き換えてください。

```typescript
// filepath: src/app/my-task/page.tsx
// 先頭行に isPlaceholderData を足す
const { data: tasks, isLoading, isPlaceholderData } =
```

`isPlaceholderData` は取得中のデータが `placeholderData` で残した前回の結果かどうかを返します。`true` のあいだは新しい条件の通信が終わっていません。前の結果は別の絞り込み条件の一覧なので `visibleTasks` では外し、カードと編集ボタンを出しません。`isPlaceholderData` を先に見ると、通信中に前回の件数で「条件に合うタスクはありません」と断言するのを防げます。

```typescript
{/* filepath: src/app/my-task/page.tsx */}
{/* タスクが0件の場合のメッセージ表示 */}
{(isPlaceholderData || (tasks && tasks.length === 0)) && (
  <div className="flex flex-col
    items-center justify-center py-12
    text-center text-muted-foreground">
    <p>
      {isPlaceholderData
        ? 'タスクを取得しています…'
        : '条件に合うタスクはありません'}
    </p>
  </div>
)}
```

取得中はカードを出さず「タスクを取得しています…」が出ます。結果が届いて本当に0件のときだけ「条件に合うタスクはありません」へ切り替わります。

Step 4 に置いた `</TabsContent>` と `</Tabs>` は消さずに残します。4つのグループと0件の案内はどちらも `TabsContent` の中に入ります。

> `TaskGroupSection` はタスク配列が空なら `null` を返すので空のグループは自動的に非表示になります。全グループが空の場合だけ0件の案内が表示されます。

**確認ポイント**:
- 初期データのままなら「期限切れ」グループにカードが1枚だけ並ぶ
- 残り3グループは中身が無いので非表示になる

この「1枚」は初期データを触っていない場合の数です。Day 14 で自分を担当者にしたタスクを作っていれば増え、Day 15 で「デザインモックアップ作成」を消していれば0枚になります。枚数が違っても実装の誤りではありません。グループの見出しが期限に応じて出ることだけを確かめてください。
- タスクが0件の場合は「条件に合うタスクはありません」と表示される

![赤字の「期限切れ (1)」の見出しの下にカードが1枚。中身のないグループは見出しごと出ていない](./screenshots/day17/task-groups.png)

---

### Step 9 : 編集ハンドラーを実装する（5分）

**ゴール**: タスクカードの編集ボタンでダイアログを開く機能を実装します。Day 15 で学んだ編集パターンと同じです。

**実装**:

インポートを追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// インポートに追加
import {
  TaskDialog, type TaskFormData,
} from '@/component/task/task-dialog';
import { taskToFormData }
  from '@/lib/task-form';
```

編集ダイアログは Day 14 で作り Day 15 で編集に対応させた `TaskDialog` をそのまま使い、マイタスク専用の編集画面は作りません。同じ形のダイアログが画面の数だけ増えると入力欄を1つ足すたびに全部を直す作業が発生します。`taskToFormData` はサーバーから来たタスクを `TaskDialog` が受け取れる形へ変える関数です。期限は `Date` 型のままでは入力欄に入らないのでその詰め替えをこの関数へ任せます。

`MyTasksPage` 内に state・mutation・ハンドラーを追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// 編集ダイアログの状態管理
// （early return より前のhook定義ブロックに追加）
const [dialogOpen, setDialogOpen] =
  useState(false);
const [editingTask, setEditingTask] =
  useState<TaskFormData | undefined>(undefined);
```

状態を2つに分けているのは役割が違うからです。`dialogOpen` はダイアログが開いているかどうかだけを持ち、`editingTask` は「いまどのタスクを編集中か」を持ちます。1つにまとめて「中身があれば開く」としても動きはしますが閉じる途中で中身が消え、ダイアログが一瞬空になります。`editingTask` の初期値が `undefined` なのは `TaskDialog` が `initialData` の有無で新規と編集を見分けるためです。

```typescript
// filepath: src/app/my-task/page.tsx
// 更新ミューテーション（utils は Step 3 で追加済み）
const updateMutation =
  api.task.update.useMutation({
    onSuccess: () => {
      utils.task.getAll.invalidate();
      setDialogOpen(false);
    },
  });
```

Step 8 で書いた `const handleEdit = (taskId: string) => {` から `};` までの3行を**削除して**、以下で**置き換えて**ください。

```typescript
// filepath: src/app/my-task/page.tsx
// 編集ハンドラー（taskToFormDataで変換）
const handleEdit = (taskId: string) => {
  const task =
    tasks?.find((t) => t.id === taskId);
  if (task) {
    setEditingTask(taskToFormData(task));
    setDialogOpen(true);
  }
};
```

> `taskToFormData` は Day 15 で学んだユーティリティ関数です。日付のフォーマット変換などを共通化しているため各ページで手動変換する必要がありません。

**確認ポイント**:
- ファイルを保存した
- `npm run dev` でエラーが出ていない
- まだダイアログは配置していないので Step 11 で動作確認する

---

### Step 10 : 削除ハンドラーを実装する（5分）

**ゴール**: タスクカードの削除ボタンで確認ダイアログを表示し、削除する機能を実装します。

**実装**:

インポートを追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// インポートに追加
import { DeleteConfirmDialog }
  from '@/component/ui/delete-confirm-dialog';
import toast from 'react-hot-toast';
```

削除の確認を `window.confirm()` で済ませないのには理由があります。ブラウザが出すあの小さな窓は見た目を変えられず、表示している間はページの他の操作も止まります。`DeleteConfirmDialog` は Day 01 の scaffold で配布済みの共通部品です。Day 11 のプロジェクト削除で初めて呼び出し、Day 15 のタスク削除でも同じものを使いました。中身を自分で書いたことは一度もありません。アプリの他の画面と同じ見た目で確認を出せます。通信中は確認ボタンを押せなくする仕組みも入っているため同じタスクを2回消しに行く事故を防げます。

`MyTasksPage` 内に state・mutation・ハンドラーを追加します。

```typescript
// filepath: src/app/my-task/page.tsx
// 削除ダイアログの状態管理（early return より前に追加）
const [deleteDialogOpen, setDeleteDialogOpen] =
  useState(false);
const [deleteTargetId, setDeleteTargetId] =
  useState<string | null>(null);
```

`deleteTargetId` は確認ダイアログで「はい」が押されるまで消す相手を覚えておく置き場です。削除ボタンを押した時点ではまだ消さず、ID を控えてダイアログを開くだけにします。この2段構えは Day 15 の削除と同じ形です。取り消せない操作では必ず「対象を覚える」と「実行する」を分けます。初期値を `null` にしておくとまだ相手が決まっていない状態と、決まった状態を区別できます。

```typescript
// filepath: src/app/my-task/page.tsx
// 削除ミューテーション（utils は Step 3 で追加済み）
const deleteMutation =
  api.task.delete.useMutation({
    onSuccess: () => {
      utils.task.getAll.invalidate();
      setDeleteDialogOpen(false);
      setDeleteTargetId(null);
    },
    onError: (error) => {
      toast.error(error.message
        || 'タスクの削除に失敗しました');
    },
  });
```

削除に失敗したときは確認画面が閉じてもカードが一覧に残ります。`onError` でも理由を表示し、押した操作が無視されたように見える状態を防ぎます。通信後の結果を断定できない場合の扱いは Day 26 で追加します。

Step 8 の `const handleDelete = (_taskId: string) => {}` を**削除して**、以下で**置き換えて**ください。

```typescript
// filepath: src/app/my-task/page.tsx
// 削除ハンドラー（確認ダイアログを表示）
const handleDelete = (taskId: string) => {
  setDeleteTargetId(taskId);
  setDeleteDialogOpen(true);
};
```

> `window.confirm()` ではなく `DeleteConfirmDialog` コンポーネントを使います。Day 15 と見た目をそろえられますし、`isPending` のあいだボタンを無効にして二重送信も防げます。

**確認ポイント**:
- ファイルを保存した
- `npm run dev` でエラーが出ていない

---

### Step 11 : ダイアログを配置する（3分）

**ゴール**: 編集ダイアログと削除確認ダイアログを JSX に配置します。

**実装**:

まずフォーム送信ハンドラーを追加します。Step 9 で定義した `updateMutation` を使います。

```typescript
// filepath: src/app/my-task/page.tsx
// フォーム送信ハンドラー（Step 9 の updateMutation に依存）
const handleSubmit = (data: TaskFormData) => {
  if (data.id) {
    updateMutation.mutate({
      id: data.id,
      title: data.title,
      description: data.description ?? null,
      status: data.status,
      priority: data.priority,
      dueDate: data.dueDate
        ? dateOnlyToUtcStartIso(
            data.dueDate
          )
        : null,
      estimatedHours:
        data.estimatedHours ?? null,
      projectId: data.projectId,
      assigneeId: data.assigneeId ?? null,
      expectedUpdatedAt:
        data.expectedUpdatedAt,
    });
  }
};
```

> `expectedUpdatedAt` は Day 15 と同じ楽観ロック用の値です。編集画面を開いてから保存するまでの間に、他の人が同じタスクを更新していたらサーバーが CONFLICT エラーで知らせてくれます。

`projectId` も一緒に送るのはダイアログでプロジェクトを選び直せるからです。ここに含めないと画面上では移動できたように見えても保存後の一覧では元のプロジェクトのままになります。

JSX の `</div>`（メインコンテンツの閉じタグ）の**下に** `TaskDialog` を配置します。

```typescript
{/* filepath: src/app/my-task/page.tsx */}
{/* 編集ダイアログの配置 */}
<TaskDialog
  open={dialogOpen}
  onClose={() => setDialogOpen(false)}
  onSubmit={handleSubmit}
  initialData={editingTask}
  projects={projects ?? []}
/>
```

`TaskDialog` は選択中のプロジェクトに合わせて
`search.getMembersByProject` を内部で呼びます。
このページからメンバー一覧を渡す必要はありません。

`TaskDialog` の**下に** `DeleteConfirmDialog` を配置します。

```typescript
{/* filepath: src/app/my-task/page.tsx */}
{/* 削除確認ダイアログの配置 */}
<DeleteConfirmDialog
  open={deleteDialogOpen}
  onOpenChange={setDeleteDialogOpen}
  onConfirm={() => {
    if (deleteTargetId) {
      deleteMutation.mutate({
        id: deleteTargetId,
      });
    }
  }}
  isPending={deleteMutation.isPending}
/>
```

> タスク一覧ページ（Day 15）とまったく同じパターンです。`TaskDialog` と `DeleteConfirmDialog` を再利用することで、どのページからでも同じ UI で編集・削除できます。

**確認ポイント**:
- 編集ボタンをクリックするとダイアログが開く
- 削除ボタンをクリックすると確認ダイアログが表示される
- 編集を保存すると一覧が自動で更新される
- 削除を確認すると一覧が自動で更新される

---

### Step 12 : 動作確認（3分）

**ゴール**: マイタスクページの全機能を確認します。

開発サーバーが動いていればそのまま使います。止めてあるときだけ次のコマンドで起動します。

```bash
# filepath: ターミナル
# 停止している場合だけ起動する
npm run dev
```

`http://localhost:3000/my-task` を開きます。

以下の項目を順番に確認してください。

1. `/my-task` にアクセスする
2. ローディングスピナーが一瞬表示された後、タスクが表示される
3. 自分のタスクだけが表示される
4. ステータスタブで絞り込みできる
5. プロジェクトフィルターで絞り込みできる
6. 期限切れグループに赤い見出しが出る（枚数は自分の作ったタスク次第）
7. 編集ボタンでダイアログが開く
8. 削除ボタンで確認→削除される

**確認ポイント**:
- 他の人のタスクは表示されない
- フィルタリングが正しく動作する
- 期限別グループが正しく分類される
- 編集・削除が正常に動作する

![ステータスタブで「進行中」を選び、その状態のタスクだけに絞り込んだマイタスクページ](./screenshots/day17/my-task-in-progress.png)

---

### Pro パターンで書こう（自分のタスクをステータス別にまとめる）

並び順の定義を1か所に集約すると順序を変更するときに修正箇所が1点に絞られます。
なぜ並び順の定義を1か所に集約するのかを **Before/After** で見比べてみましょう。

#### Before（改善前のコード）

```typescript
// filepath: 読み比べ用サンプル（実ファイルには対応しません）
import {
  TASK_STATUS,
  TASK_STATUS_LABELS,
  type TaskStatus,
} from '@/lib/constant/status';

type MyTask = {
  id: string;
  title: string;
  status: TaskStatus;
};

type StatusTaskGroups = {
  todo: MyTask[];
  inProgress: MyTask[];
  inReview: MyTask[];
  done: MyTask[];
};

function groupTasksByStatus(
  tasks: MyTask[],
): StatusTaskGroups {
  const groups: StatusTaskGroups = {
    todo: [],
```

**読み比べ用**: ここは写経しません。続けてコードを読み進めましょう。

`StatusTaskGroups` という型に、`todo` から `done` まで4つの入れ物を手で書き並べています。ステータスの一覧がここで1回目の登場です。このあと同じ4つが `switch` にも、表示用の配列にも出てきます。同じ知識が何か所に散らばるか、を数えながら読み進めてください。

```typescript
// filepath: 読み比べ用サンプル（続き・実ファイルには対応しません）
    inProgress: [],
    inReview: [],
    done: [],
  };

  for (const task of tasks) {
    switch (task.status) {
      case TASK_STATUS.TODO:
        groups.todo.push(task);
        break;
      case TASK_STATUS.IN_PROGRESS:
        groups.inProgress.push(task);
        break;
      case TASK_STATUS.IN_REVIEW:
        groups.inReview.push(task);
        break;
      case TASK_STATUS.DONE:
        groups.done.push(task);
        break;
      default:
        break;
    }
  }

```

`switch` の分岐が2回目です。`TASK_STATUS.TODO` なら `groups.todo` へ、というつなぎ方を同じ形で4回書いています。ここに `CANCELLED` を足したくなったら型・初期値・分岐の3か所すべてに追記が要ります。1か所でも忘れるとそのステータスのタスクはどの配列にも入らず、画面から静かに消えます。

```typescript
// filepath: 読み比べ用サンプル（続き・実ファイルには対応しません）
  return groups;
}
```

**読み比べ用**: ここは写経しません。続けてコードを読み進めましょう。`switch` での仕分けはここまでで、次のブロックでは出来上がった `groups` から画面に並べるセクションを組み立てます。

```typescript
// filepath: 読み比べ用サンプル（続き・実ファイルには対応しません）
function buildStatusSections(tasks: MyTask[]) {
  const groups = groupTasksByStatus(tasks);

  return [
    {
      title: TASK_STATUS_LABELS.TODO,
      tasks: groups.todo,
    },
    {
      title: TASK_STATUS_LABELS.IN_PROGRESS,
      tasks: groups.inProgress,
    },
    {
      title: TASK_STATUS_LABELS.IN_REVIEW,
      tasks: groups.inReview,
    },
    {
      title: TASK_STATUS_LABELS.DONE,
      tasks: groups.done,
    },
  ];
}
```

**読み比べ用**: ここは写経しません。続けてコードを読み進めましょう。

3回目がこの戻り値の配列です。画面に出す並び順を決めているのはここだけです。`switch` の `case` を入れ替えても表示の順番は変わらず、この配列を入れ替えたときだけ変わります。同じ4つが3か所に散っているせいで、どこを直せば何が変わるのかが読み取りにくくなっています。

**このコードの問題点**:

- `switch` と `return` の配列で、同じステータス順を2回管理している
- `CANCELLED` など別のグループを足すと型・初期値・分岐・表示配列を全部直す必要がある
- グループ対象のステータスがコード全体に散らばり、並び順の意図が見えにくい

#### After（プロが書くコード）

import と `MyTask` の型は Before と同じです。

```typescript
// filepath: 読み比べ用サンプル（実ファイルには対応しません）
type StatusSection = {
  status: TaskStatus;
  title: string;
  tasks: MyTask[];
};

const MY_TASK_STATUS_ORDER: TaskStatus[] = [
  TASK_STATUS.TODO,
  TASK_STATUS.IN_PROGRESS,
  TASK_STATUS.IN_REVIEW,
  TASK_STATUS.DONE,
];
```

**読み比べ用**: ここは写経しません。続けてコードを読み進めましょう。

4つのステータスが `MY_TASK_STATUS_ORDER` の1か所へまとまりました。この配列がそのまま表示の並び順にもなります。Before で3回書いていた同じ知識が1回になったので `CANCELLED` を足したくなったらこの配列へ1行加えるだけで済みます。分岐と表示はその1行に付いてきます。Step 4 の `ACTIVE_STATUSES` からタブを作った書き方と、考え方は同じです。次のブロックで、この配列から表示セクションを組み立てます。

```typescript
// filepath: 読み比べ用サンプル（続き・実ファイルには対応しません）
function buildStatusSections(
  tasks: MyTask[],
): StatusSection[] {
  const sectionMap = new Map<TaskStatus, StatusSection>(
    MY_TASK_STATUS_ORDER.map((status) => [
      status,
      {
        status,
        title: TASK_STATUS_LABELS[status],
        tasks: [],
      },
    ]),
  );

  for (const task of tasks) {
    sectionMap.get(task.status)?.tasks.push(task);
  }

  return [...sectionMap.values()];
}
```

**このコードの強み**:

- ステータスの並び順が `MY_TASK_STATUS_ORDER` に集約される
- `Map` によって「ステータス → 表示セクション」の対応をそのまま表現できる
- 新しい表示グループを追加するときは並び順の配列にステータスを足すだけで済む

#### 覚えておきたいエッセンス

`switch` は少数分岐なら分かりやすいです。でも「キーごとに入れ物を持つ」処理なら `Map` のほうが意図に近いです。
グループ化は分岐ではなく、対応表として考えると読みやすくなります。

## 完成コード全体

今日触ったファイルは `src/app/my-task/page.tsx` の1つだけです。このリポジトリの `src/` は ZIP に入っていません。見比べる相手は自分が書いたファイルです。12個の Step で同じファイルへ書き足し続けたので途中でどこへ貼ったか分からなくなった場合は以下のコードと見比べてください。Step で書いた断片を順に並べたあとの最後のブロックが Day 17 終了時点の全文です。

| ファイル | 役割 | 対応する Step |
|---------|------|--------------|
| `src/app/my-task/page.tsx` | 自分のタスクを絞り込み、期限別に並べる画面 | Step 1 から Step 11 |

### `src/app/my-task/page.tsx`

**画面部品のインポート**:

```typescript
// filepath: src/app/my-task/page.tsx
// 画面部品のインポート
'use client';

import { keepPreviousData } from '@tanstack/react-query';
import { useCallback, useMemo, useState } from 'react';
import toast from 'react-hot-toast';
import { AppLayout } from '@/component/layout/app-layout';
import { TaskCard } from '@/component/task/task-card';
import {
  TaskDialog, type TaskFormData,
} from '@/component/task/task-dialog';
import { DeleteConfirmDialog }
  from '@/component/ui/delete-confirm-dialog';
import {
  PageLoadingSpinner,
} from '@/component/ui/loading-spinner';
import {
  Select, SelectContent, SelectItem,
  SelectTrigger, SelectValue,
} from '@/component/ui/select';
import {
  Tabs, TabsContent, TabsList, TabsTrigger,
} from '@/component/ui/tabs';
```

**判定と変換のインポート**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 判定と変換のインポート
import type { TaskPriority }
  from '@/lib/constant/priority';
import {
  hasPermission, isProjectMemberRole,
  type ProjectMemberRole,
} from '@/lib/constant/roles';
import {
  isTaskStatus, TASK_STATUS,
  TASK_STATUS_LABELS, type TaskStatus,
} from '@/lib/constant/status';
import {
  dateOnlyFromValue,
  dateOnlyToUtcStartIso,
  localDateOnly,
} from '@/lib/date';
import { taskToFormData }
  from '@/lib/task-form';
import { cn } from '@/lib/utils';
import { api } from '@/trpc/react';
```

**タブの定義**:

```typescript
// filepath: src/app/my-task/page.tsx
// タブの定義
const ACTIVE_STATUSES: TaskStatus[] = [
  TASK_STATUS.TODO,
  TASK_STATUS.IN_PROGRESS,
  TASK_STATUS.IN_REVIEW,
  TASK_STATUS.DONE,
];
const STATUS_TABS: {
  label: string;
  value: TaskStatus | 'all';
}[] = [
  { label: 'すべて', value: 'all' },
  ...ACTIVE_STATUSES.map((status) => ({
    label: TASK_STATUS_LABELS[status],
    value: status,
  })),
];
```

**グループ表示に渡す値の型**:

```typescript
// filepath: src/app/my-task/page.tsx
// グループ表示に渡す値の型
interface TaskGroupSectionProps {
  title: string;
  titleClassName?: string;
  tasks: Array<{
    id: string;
    title: string;
    description: string | null;
    status: TaskStatus;
    priority: TaskPriority;
    dueDate: Date | null;
    assignee: {
      name: string | null;
      email: string;
      avatar: string | null;
    } | null;
    projectId: string;
    timeSpentMinutes: number;
  }>;
```

**グループ表示が受け取る関数**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// グループ表示が受け取る関数
  onEdit: (id: string) => void;
  onDelete: (id: string) => void;
  onTimeLogSuccess: () => void;
  canEditProject: (projectId: string) => boolean;
  canDeleteProject: (projectId: string) => boolean;
}
```

**グループ表示の見出し**:

```typescript
// filepath: src/app/my-task/page.tsx
// グループ表示の見出し
const TaskGroupSection = ({
  title, titleClassName,
  tasks, onEdit, onDelete,
  onTimeLogSuccess,
  canEditProject, canDeleteProject,
}: TaskGroupSectionProps) => {
  if (tasks.length === 0) return null;

  return (
    <div className="space-y-4">
      <h2 className={cn(
        'text-xl font-semibold flex items-center gap-2',
        titleClassName,
      )}>
        {title} ({tasks.length})
      </h2>
```

**グループ表示のカード生成**:

```typescript
      {/* filepath: src/app/my-task/page.tsx（同じファイルの続き） */}
      {/* グループ表示のカード生成 */}
      <div className="grid gap-6 sm:grid-cols-2
        lg:grid-cols-3 xl:grid-cols-4">
        {tasks.map((task) => (
          <TaskCard
            key={task.id}
            id={task.id}
            title={task.title}
            description={task.description}
            status={task.status}
            priority={task.priority}
            dueDate={task.dueDate}
            assignee={task.assignee}
            onEdit={onEdit}
            onDelete={onDelete}
            onTimeLogSuccess={onTimeLogSuccess}
            canEdit={canEditProject(task.projectId)}
            canDelete={canDeleteProject(task.projectId)}
            timeSpentMinutes={task.timeSpentMinutes}
          />
        ))}
```

**グループ表示の閉じタグ**:

```typescript
      {/* filepath: src/app/my-task/page.tsx（同じファイルの続き） */}
      {/* グループ表示の閉じタグ */}
      </div>
    </div>
  );
};
```

**画面の状態**:

```typescript
// filepath: src/app/my-task/page.tsx
// 画面の状態
export default function MyTasksPage() {
  const [activeTab, setActiveTab] =
    useState<TaskStatus | 'all'>('all');
  const [filterProject, setFilterProject] =
    useState<string>('all');
  const [dialogOpen, setDialogOpen] =
    useState(false);
  const [editingTask, setEditingTask] =
    useState<TaskFormData | undefined>(undefined);
  const [deleteDialogOpen, setDeleteDialogOpen] =
    useState(false);
  const [deleteTargetId, setDeleteTargetId] =
    useState<string | null>(null);
```

**サーバーからの取得**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// サーバーからの取得
  const { data: currentUser, isLoading: isCurrentUserLoading } =
    api.auth.getCurrentUser.useQuery();
  const { data: projects } =
    api.project.getAll.useQuery();
  const { data: tasks, isLoading, isPlaceholderData } =
    api.task.getAll.useQuery(
      {
        assigneeId: currentUser?.id,
        status: activeTab === 'all'
          ? undefined : activeTab,
        projectId: filterProject === 'all'
          ? undefined : filterProject,
      },
      {
        enabled: !!currentUser,
        // タブや絞り込みを変えるたびに isLoading が true に戻ると、
        // ページ全体がスピナーに替わってタブのフォーカスが消える。
        // 前の結果はローディング判定のためだけに保持し、別条件の一覧としては出さない。
        placeholderData: keepPreviousData,
      },
    );

  const utils = api.useUtils();
```

**プロジェクトごとの自分のロール**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// プロジェクトごとの自分のロール
  const myRoleByProject = useMemo(() => {
    const map = new Map<string, ProjectMemberRole>();
    const userId = currentUser?.id;
    if (!userId || !projects) {
      return map;
    }
    for (const project of projects) {
      const me = project.members?.find(
        (member) => member.userId === userId,
      );
      if (me && isProjectMemberRole(me.role)) {
        map.set(project.id, me.role);
      }
    }
    return map;
  }, [projects, currentUser?.id]);
```

**編集と削除の可否**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 編集と削除の可否
  const canEditProject = useCallback(
    (projectId: string) => {
      const role = myRoleByProject.get(projectId);
      return role
        ? hasPermission(role, 'canEdit') : false;
    },
    [myRoleByProject],
  );

  const canDeleteProject = useCallback(
    (projectId: string) => {
      const role = myRoleByProject.get(projectId);
      return role
        ? hasPermission(role, 'canDelete') : false;
    },
    [myRoleByProject],
  );
```

**記録の成功と保存の通信**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 記録の成功と保存の通信
  const handleTimeLogSuccess =
    useCallback(() => {
      utils.task.getAll.invalidate();
    }, [utils.task.getAll]);

  const updateMutation =
    api.task.update.useMutation({
      onSuccess: () => {
        utils.task.getAll.invalidate();
        setDialogOpen(false);
      },
    });
```

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 削除の通信
  const deleteMutation =
    api.task.delete.useMutation({
      onSuccess: () => {
        utils.task.getAll.invalidate();
        setDeleteDialogOpen(false);
        setDeleteTargetId(null);
      },
      onError: (error) => {
        toast.error(error.message
          || 'タスクの削除に失敗しました');
      },
    });
```

**編集と削除のハンドラー**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 編集と削除のハンドラー
  const handleEdit = (taskId: string) => {
    const task =
      tasks?.find((t) => t.id === taskId);
    if (task) {
      setEditingTask(taskToFormData(task));
      setDialogOpen(true);
    }
  };

  const handleDelete = (taskId: string) => {
    setDeleteTargetId(taskId);
    setDeleteDialogOpen(true);
  };
```

**保存の中身**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 保存の中身
  const handleSubmit = (data: TaskFormData) => {
    if (data.id) {
      updateMutation.mutate({
        id: data.id,
        title: data.title,
        description: data.description ?? null,
        status: data.status,
        priority: data.priority,
        dueDate: data.dueDate
          ? dateOnlyToUtcStartIso(
              data.dueDate
            )
          : null,
        estimatedHours:
          data.estimatedHours ?? null,
        projectId: data.projectId,
        assigneeId: data.assigneeId ?? null,
        expectedUpdatedAt:
          data.expectedUpdatedAt,
      });
    }
  };
```

**前の条件の一覧の除外**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 前の条件の一覧を新しいタブへ出さない
  const visibleTasks = useMemo(() => {
    // 保持データは前の絞り込み条件の一覧なので、選んだタブの内容として出すと
    // 別ステータスのタスクを操作できてしまう。応答が来るまでは一覧を出さない。
    return isPlaceholderData ? [] : (tasks ?? []);
  }, [isPlaceholderData, tasks]);
```

**期限別の振り分け**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 期限別の振り分け
  const groupedTasks = useMemo(() => {
    const overdue: typeof tasks = [];
    const today: typeof tasks = [];
    const upcoming: typeof tasks = [];
    const noDueDate: typeof tasks = [];
    const todayKey = localDateOnly(new Date());

    for (const t of visibleTasks) {
      if (!t.dueDate) {
        noDueDate.push(t);
        continue;
      }

      const dueDateKey = dateOnlyFromValue(t.dueDate);

      if (dueDateKey === todayKey) {
        today.push(t);
      } else if (dueDateKey < todayKey) {
        overdue.push(t);
      } else {
        upcoming.push(t);
      }
    }
```

**振り分けの結果とローディング**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 振り分けの結果とローディング
    return { overdue, today, upcoming, noDueDate };
  }, [visibleTasks]);

  if (isCurrentUserLoading || isLoading) {
    return (
      <AppLayout>
        <PageLoadingSpinner />
      </AppLayout>
    );
  }
```

**画面の外枠と見出し**:

```typescript
// filepath: src/app/my-task/page.tsx（同じファイルの続き）
// 画面の外枠と見出し
  return (
    <AppLayout>
      <div className="flex flex-col gap-6">
        <h1 className="text-3xl font-bold tracking-tight">
          マイタスク
        </h1>
```

**ステータスタブ**:

```typescript
        {/* filepath: src/app/my-task/page.tsx（同じファイルの続き） */}
        {/* ステータスタブ */}
        <Tabs
          value={activeTab}
          onValueChange={(v) => {
            if (v === 'all' || isTaskStatus(v))
              setActiveTab(v);
          }}
          className="flex flex-col gap-6"
        >
          <div className="flex flex-col sm:flex-row gap-4 items-center">
            <TabsList className="w-full sm:w-auto">
              {STATUS_TABS.map((tab) => (
                <TabsTrigger
                  key={tab.label}
                  value={tab.value}>
                  {tab.label}
                </TabsTrigger>
              ))}
            </TabsList>
```

**プロジェクトの絞り込み**:

```typescript
            {/* filepath: src/app/my-task/page.tsx（同じファイルの続き） */}
            {/* プロジェクトの絞り込み */}
            <div className="ml-auto w-full sm:w-[200px]">
              <Select
                value={filterProject}
                onValueChange={setFilterProject}>
                <SelectTrigger>
                  <SelectValue
                    placeholder="すべてのプロジェクト" />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="all">
                    すべてのプロジェクト
                  </SelectItem>
                  {projects?.map((p) => (
                    <SelectItem key={p.id} value={p.id}>
                      {p.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
          </div>
          {/* タブは aria-controls で tabpanel を指すので、選んでいるタブの一覧を TabsContent で包む */}
          <TabsContent value={activeTab} aria-busy={isPlaceholderData} className="mt-0 flex flex-col gap-6 p-2">
```

**期限が近い2グループ**:

```typescript
            {/* filepath: src/app/my-task/page.tsx（同じファイルの続き） */}
            {/* 期限が近い2グループ */}
            <TaskGroupSection
              title="期限切れ"
              titleClassName="text-destructive"
              tasks={groupedTasks.overdue ?? []}
              onEdit={handleEdit}
              onDelete={handleDelete}
              onTimeLogSuccess={handleTimeLogSuccess}
              canEditProject={canEditProject}
              canDeleteProject={canDeleteProject}
            />

            <TaskGroupSection
              title="今日が期限"
              titleClassName="text-orange-500"
              tasks={groupedTasks.today ?? []}
              onEdit={handleEdit}
              onDelete={handleDelete}
              onTimeLogSuccess={handleTimeLogSuccess}
              canEditProject={canEditProject}
              canDeleteProject={canDeleteProject}
            />
```

**急がない2グループ**:

```typescript
            {/* filepath: src/app/my-task/page.tsx（同じファイルの続き） */}
            {/* 急がない2グループ */}
            <TaskGroupSection
              title="今後の予定"
              tasks={groupedTasks.upcoming ?? []}
              onEdit={handleEdit}
              onDelete={handleDelete}
              onTimeLogSuccess={handleTimeLogSuccess}
              canEditProject={canEditProject}
              canDeleteProject={canDeleteProject}
            />

            <TaskGroupSection
              title="期限なし"
              tasks={groupedTasks.noDueDate ?? []}
              onEdit={handleEdit}
              onDelete={handleDelete}
              onTimeLogSuccess={handleTimeLogSuccess}
              canEditProject={canEditProject}
              canDeleteProject={canDeleteProject}
            />
```

**1件も無いときの案内**:

```typescript
            {/* filepath: src/app/my-task/page.tsx（同じファイルの続き） */}
            {/* 1件も無いときの案内 */}
            {(isPlaceholderData || (tasks && tasks.length === 0)) && (
              <div className="flex flex-col
                items-center justify-center py-12
                text-center text-muted-foreground">
                <p>
                  {isPlaceholderData
                    ? 'タスクを取得しています…'
                    : '条件に合うタスクはありません'}
                </p>
              </div>
            )}
          </TabsContent>
        </Tabs>
      </div>
```

**2つのダイアログ**:

```typescript
      {/* filepath: src/app/my-task/page.tsx（同じファイルの続き） */}
      {/* 2つのダイアログ */}
      <TaskDialog
        open={dialogOpen}
        onClose={() => setDialogOpen(false)}
        onSubmit={handleSubmit}
        initialData={editingTask}
        projects={projects ?? []}
      />

      <DeleteConfirmDialog
        open={deleteDialogOpen}
        onOpenChange={setDeleteDialogOpen}
        onConfirm={() => {
          if (deleteTargetId) {
            deleteMutation.mutate({
              id: deleteTargetId,
            });
          }
        }}
        isPending={deleteMutation.isPending}
      />
    </AppLayout>
  );
}
```

<!-- code-block-length-exception: complete-copy-unit -->
```typescript
// filepath: src/app/my-task/page.tsx
// 完成版: ファイル全体
'use client';

import { keepPreviousData } from '@tanstack/react-query';
import { useCallback, useMemo, useState } from 'react';
import toast from 'react-hot-toast';
import { AppLayout } from '@/component/layout/app-layout';
import { TaskCard } from '@/component/task/task-card';
import {
  TaskDialog, type TaskFormData,
} from '@/component/task/task-dialog';
import { DeleteConfirmDialog }
  from '@/component/ui/delete-confirm-dialog';
import {
  PageLoadingSpinner,
} from '@/component/ui/loading-spinner';
import {
  Select, SelectContent, SelectItem,
  SelectTrigger, SelectValue,
} from '@/component/ui/select';
import {
  Tabs, TabsContent, TabsList, TabsTrigger,
} from '@/component/ui/tabs';

import type { TaskPriority }
  from '@/lib/constant/priority';
import {
  hasPermission, isProjectMemberRole,
  type ProjectMemberRole,
} from '@/lib/constant/roles';
import {
  isTaskStatus, TASK_STATUS,
  TASK_STATUS_LABELS, type TaskStatus,
} from '@/lib/constant/status';
import {
  dateOnlyFromValue,
  dateOnlyToUtcStartIso,
  localDateOnly,
} from '@/lib/date';
import { taskToFormData }
  from '@/lib/task-form';
import { cn } from '@/lib/utils';
import { api } from '@/trpc/react';

const ACTIVE_STATUSES: TaskStatus[] = [
  TASK_STATUS.TODO,
  TASK_STATUS.IN_PROGRESS,
  TASK_STATUS.IN_REVIEW,
  TASK_STATUS.DONE,
];
const STATUS_TABS: {
  label: string;
  value: TaskStatus | 'all';
}[] = [
  { label: 'すべて', value: 'all' },
  ...ACTIVE_STATUSES.map((status) => ({
    label: TASK_STATUS_LABELS[status],
    value: status,
  })),
];

interface TaskGroupSectionProps {
  title: string;
  titleClassName?: string;
  tasks: Array<{
    id: string;
    title: string;
    description: string | null;
    status: TaskStatus;
    priority: TaskPriority;
    dueDate: Date | null;
    assignee: {
      name: string | null;
      email: string;
      avatar: string | null;
    } | null;
    projectId: string;
    timeSpentMinutes: number;
  }>;

  onEdit: (id: string) => void;
  onDelete: (id: string) => void;
  onTimeLogSuccess: () => void;
  canEditProject: (projectId: string) => boolean;
  canDeleteProject: (projectId: string) => boolean;
}

const TaskGroupSection = ({
  title, titleClassName,
  tasks, onEdit, onDelete,
  onTimeLogSuccess,
  canEditProject, canDeleteProject,
}: TaskGroupSectionProps) => {
  if (tasks.length === 0) return null;

  return (
    <div className="space-y-4">
      <h2 className={cn(
        'text-xl font-semibold flex items-center gap-2',
        titleClassName,
      )}>
        {title} ({tasks.length})
      </h2>

      <div className="grid gap-6 sm:grid-cols-2
        lg:grid-cols-3 xl:grid-cols-4">
        {tasks.map((task) => (
          <TaskCard
            key={task.id}
            id={task.id}
            title={task.title}
            description={task.description}
            status={task.status}
            priority={task.priority}
            dueDate={task.dueDate}
            assignee={task.assignee}
            onEdit={onEdit}
            onDelete={onDelete}
            onTimeLogSuccess={onTimeLogSuccess}
            canEdit={canEditProject(task.projectId)}
            canDelete={canDeleteProject(task.projectId)}
            timeSpentMinutes={task.timeSpentMinutes}
          />
        ))}

      </div>
    </div>
  );
};

export default function MyTasksPage() {
  const [activeTab, setActiveTab] =
    useState<TaskStatus | 'all'>('all');
  const [filterProject, setFilterProject] =
    useState<string>('all');
  const [dialogOpen, setDialogOpen] =
    useState(false);
  const [editingTask, setEditingTask] =
    useState<TaskFormData | undefined>(undefined);
  const [deleteDialogOpen, setDeleteDialogOpen] =
    useState(false);
  const [deleteTargetId, setDeleteTargetId] =
    useState<string | null>(null);

  const { data: currentUser, isLoading: isCurrentUserLoading } =
    api.auth.getCurrentUser.useQuery();
  const { data: projects } =
    api.project.getAll.useQuery();
  const { data: tasks, isLoading, isPlaceholderData } =
    api.task.getAll.useQuery(
      {
        assigneeId: currentUser?.id,
        status: activeTab === 'all'
          ? undefined : activeTab,
        projectId: filterProject === 'all'
          ? undefined : filterProject,
      },
      {
        enabled: !!currentUser,
        // タブや絞り込みを変えるたびに isLoading が true に戻ると、
        // ページ全体がスピナーに替わってタブのフォーカスが消える。
        // 前の結果はローディング判定のためだけに保持し、別条件の一覧としては出さない。
        placeholderData: keepPreviousData,
      },
    );

  const utils = api.useUtils();

  const myRoleByProject = useMemo(() => {
    const map = new Map<string, ProjectMemberRole>();
    const userId = currentUser?.id;
    if (!userId || !projects) {
      return map;
    }
    for (const project of projects) {
      const me = project.members?.find(
        (member) => member.userId === userId,
      );
      if (me && isProjectMemberRole(me.role)) {
        map.set(project.id, me.role);
      }
    }
    return map;
  }, [projects, currentUser?.id]);

  const canEditProject = useCallback(
    (projectId: string) => {
      const role = myRoleByProject.get(projectId);
      return role
        ? hasPermission(role, 'canEdit') : false;
    },
    [myRoleByProject],
  );

  const canDeleteProject = useCallback(
    (projectId: string) => {
      const role = myRoleByProject.get(projectId);
      return role
        ? hasPermission(role, 'canDelete') : false;
    },
    [myRoleByProject],
  );

  const handleTimeLogSuccess =
    useCallback(() => {
      utils.task.getAll.invalidate();
    }, [utils.task.getAll]);

  const updateMutation =
    api.task.update.useMutation({
      onSuccess: () => {
        utils.task.getAll.invalidate();
        setDialogOpen(false);
      },
    });

  const deleteMutation =
    api.task.delete.useMutation({
      onSuccess: () => {
        utils.task.getAll.invalidate();
        setDeleteDialogOpen(false);
        setDeleteTargetId(null);
      },
      onError: (error) => {
        toast.error(error.message
          || 'タスクの削除に失敗しました');
      },
    });

  const handleEdit = (taskId: string) => {
    const task =
      tasks?.find((t) => t.id === taskId);
    if (task) {
      setEditingTask(taskToFormData(task));
      setDialogOpen(true);
    }
  };

  const handleDelete = (taskId: string) => {
    setDeleteTargetId(taskId);
    setDeleteDialogOpen(true);
  };

  const handleSubmit = (data: TaskFormData) => {
    if (data.id) {
      updateMutation.mutate({
        id: data.id,
        title: data.title,
        description: data.description ?? null,
        status: data.status,
        priority: data.priority,
        dueDate: data.dueDate
          ? dateOnlyToUtcStartIso(
              data.dueDate
            )
          : null,
        estimatedHours:
          data.estimatedHours ?? null,
        projectId: data.projectId,
        assigneeId: data.assigneeId ?? null,
        expectedUpdatedAt:
          data.expectedUpdatedAt,
      });
    }
  };

  const visibleTasks = useMemo(() => {
  // 保持データは前の絞り込み条件の一覧なので、選んだタブの内容として出すと
  // 別ステータスのタスクを操作できてしまう。応答が来るまでは一覧を出さない。
  return isPlaceholderData ? [] : (tasks ?? []);
}, [isPlaceholderData, tasks]);

const groupedTasks = useMemo(() => {
    const overdue: typeof tasks = [];
    const today: typeof tasks = [];
    const upcoming: typeof tasks = [];
    const noDueDate: typeof tasks = [];
    const todayKey = localDateOnly(new Date());

    for (const t of visibleTasks) {
      if (!t.dueDate) {
        noDueDate.push(t);
        continue;
      }

      const dueDateKey = dateOnlyFromValue(t.dueDate);

      if (dueDateKey === todayKey) {
        today.push(t);
      } else if (dueDateKey < todayKey) {
        overdue.push(t);
      } else {
        upcoming.push(t);
      }
    }

    return { overdue, today, upcoming, noDueDate };
  }, [visibleTasks]);

  if (isCurrentUserLoading || isLoading) {
    return (
      <AppLayout>
        <PageLoadingSpinner />
      </AppLayout>
    );
  }

  return (
    <AppLayout>
      <div className="flex flex-col gap-6">
        <h1 className="text-3xl font-bold tracking-tight">
          マイタスク
        </h1>

        <Tabs
          value={activeTab}
          onValueChange={(v) => {
            if (v === 'all' || isTaskStatus(v))
              setActiveTab(v);
          }}
          className="flex flex-col gap-6"
        >
          <div className="flex flex-col sm:flex-row gap-4 items-center">
            <TabsList className="w-full sm:w-auto">
              {STATUS_TABS.map((tab) => (
                <TabsTrigger
                  key={tab.label}
                  value={tab.value}>
                  {tab.label}
                </TabsTrigger>
              ))}
            </TabsList>

            <div className="ml-auto w-full sm:w-[200px]">
              <Select
                value={filterProject}
                onValueChange={setFilterProject}>
                <SelectTrigger>
                  <SelectValue
                    placeholder="すべてのプロジェクト" />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="all">
                    すべてのプロジェクト
                  </SelectItem>
                  {projects?.map((p) => (
                    <SelectItem key={p.id} value={p.id}>
                      {p.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
          </div>
          {/* タブは aria-controls で tabpanel を指すので、選んでいるタブの一覧を TabsContent で包む */}
          <TabsContent value={activeTab} aria-busy={isPlaceholderData} className="mt-0 flex flex-col gap-6 p-2">
            <TaskGroupSection
              title="期限切れ"
              titleClassName="text-destructive"
              tasks={groupedTasks.overdue ?? []}
              onEdit={handleEdit}
              onDelete={handleDelete}
              onTimeLogSuccess={handleTimeLogSuccess}
              canEditProject={canEditProject}
              canDeleteProject={canDeleteProject}
            />

            <TaskGroupSection
              title="今日が期限"
              titleClassName="text-orange-500"
              tasks={groupedTasks.today ?? []}
              onEdit={handleEdit}
              onDelete={handleDelete}
              onTimeLogSuccess={handleTimeLogSuccess}
              canEditProject={canEditProject}
              canDeleteProject={canDeleteProject}
            />

            <TaskGroupSection
              title="今後の予定"
              tasks={groupedTasks.upcoming ?? []}
              onEdit={handleEdit}
              onDelete={handleDelete}
              onTimeLogSuccess={handleTimeLogSuccess}
              canEditProject={canEditProject}
              canDeleteProject={canDeleteProject}
            />

            <TaskGroupSection
              title="期限なし"
              tasks={groupedTasks.noDueDate ?? []}
              onEdit={handleEdit}
              onDelete={handleDelete}
              onTimeLogSuccess={handleTimeLogSuccess}
              canEditProject={canEditProject}
              canDeleteProject={canDeleteProject}
            />

            {(isPlaceholderData || (tasks && tasks.length === 0)) && (
              <div className="flex flex-col
                items-center justify-center py-12
                text-center text-muted-foreground">
                <p>
                  {isPlaceholderData
                    ? 'タスクを取得しています…'
                    : '条件に合うタスクはありません'}
                </p>
              </div>
            )}
          </TabsContent>
        </Tabs>
      </div>

      <TaskDialog
        open={dialogOpen}
        onClose={() => setDialogOpen(false)}
        onSubmit={handleSubmit}
        initialData={editingTask}
        projects={projects ?? []}
      />

      <DeleteConfirmDialog
        open={deleteDialogOpen}
        onOpenChange={setDeleteDialogOpen}
        onConfirm={() => {
          if (deleteTargetId) {
            deleteMutation.mutate({
              id: deleteTargetId,
            });
          }
        }}
        isPending={deleteMutation.isPending}
      />
    </AppLayout>
  );
}
```

## 今日のまとめ

Day 17 はここまでです。自分が担当しているタスクだけを抜き出してステータスや期限ごとに見渡せる専用ページが動くようになりました。

- [ ] `getCurrentUser` で自分の ID を取得できた
- [ ] `getAll({ assigneeId })` で自分のタスク取得
- [ ] `PageLoadingSpinner` でローディング表示を実装した
- [ ] Tabs でステータスフィルターを実装できた
- [ ] `dateOnlyFromValue()` / `localDateOnly()` で期限別グループ表示を実装できた
- [ ] TaskDialog を使って編集・削除できた

## つまずきポイント
| エラー / 問題 | 原因 | 解決方法 |
|--------------|------|---------|
| 自分以外のタスクも一覧に出る | `assigneeId` に `currentUser?.id` を渡していない | 画面で他人名のタスクが混ざるのを確認する。`src/app/my-task/page.tsx` の `api.task.getAll.useQuery` の引数に `assigneeId: currentUser?.id` を足す |
| ログイン済みなのにタスクが0件のまま | `currentUser` の取得前に `useQuery` が空で走っている | 画面でログイン直後に空になるのを確認する。`src/app/my-task/page.tsx` の `useQuery` に `{ enabled: !!currentUser }` を足す |
| 今日のタスクが出ない、違う日が出る | `Date` の時刻・タイムゾーンまで比較している | エディタで `src/app/my-task/page.tsx` の今日判定を見る。`dateOnlyFromValue()` か `localDateOnly()` で `YYYY-MM-DD` にそろえる |
| 編集ボタンを押しても編集画面が開かない | Step 8 の仮 `handleEdit` が残っている | エディタで `src/app/my-task/page.tsx` の `handleEdit` を探し、Step 9 の手順で本実装に置き換える |
| `Block-scoped variable 'filterProject' used before its declaration.` | `filterProject` を `useState` の宣言より上で使っている | `npx tsc --noEmit` の出力でファイル名と行番号を見る。`src/app/my-task/page.tsx` で `filterProject` の `useState` をそれを使う `useQuery` より上に置く |
| `Cannot access 'filterProject' before initialization` | 宣言より上での参照がブラウザに出た形 | Console タブにこの文が出てページが真っ白になる。`src/app/my-task/page.tsx` で `filterProject` の `useState` を先に置く |
| `Block-scoped variable 'tasks' used before its declaration.` | `tasks` を `useQuery` の宣言より上で使っている | `npx tsc --noEmit` の出力でファイル名と行番号を見る。`src/app/my-task/page.tsx` で tasks の `useQuery` を `useMemo` より上に置く |
| `Rendered fewer hooks than expected.` | hooks の呼び出しが条件分岐や早期 return の後に来ている | Console タブにこの文が出る。`src/app/my-task/page.tsx` で `useState` と `useQuery` を早期 return より上の同じ順番に戻す |

## 今日学んだ用語

| 用語 | 意味 |
|------|------|
| `getCurrentUser` | ログイン中のユーザー情報を取得 |
| `Tabs` | コンテンツを切り替える UI コンポーネント |
| `dateOnlyFromValue` | `Date` や ISO 文字列から `YYYY-MM-DD` を取り出す helper |
| `localDateOnly` | ブラウザのローカル日付を `YYYY-MM-DD` で作る helper |
| `useMemo` | 計算結果をキャッシュして再利用するフック |
| `TaskGroupSection` | タスクをグループごとに表示する共通コンポーネント |
| `cn()` | 条件付きで CSS クラス名を結合するユーティリティ |

## 理解チェック

今日書いたコードを見ながら答えてみてください。答えは各問のすぐ下にあります。

**Q1. `api.task.getAll.useQuery` の第2引数に書いた `{ enabled: !!currentUser }` は何を止めていますか。**

A. `currentUser` がサーバーから届くまでタスクを取りに行く通信そのものを送らせません。止めないと `assigneeId` は `undefined` のまま送られ、担当者の絞り込みが外れた一覧を一瞬だけ表示します。自分のタスクを見に来た画面へ、他人のタスクが混ざって見えることになります。

**Q2. `groupedTasks` の `useMemo` の依存配列を `[tasks]` から `[]` に変えると画面はどうなりますか。**

A. 初回の `tasks` だけで振り分け、その後のデータ変更を反映しなくなります。初回が読み込み中なら空の配列のままです。キャッシュがあれば最初のタスクは出ますが追加や編集を反映できません。`[tasks]` はタスクのデータが変わったときに再計算するための指定です。

**Q3. 期限の比較に `new Date(t.dueDate) < new Date()` ではなく `dateOnlyFromValue()` と `localDateOnly()` を使うのはなぜですか。**

A. `Date` のまま比べると時刻まで比較されるためです。同じ「今日」でも9時と18時30分では別の値になり、今日が期限のタスクが1件も一致しません。時間帯の境目で前日や翌日へずれることもあります。`YYYY-MM-DD` の文字列にそろえてしまえば文字列の大小がそのまま日付の前後と一致します。

## 追加課題：期限なしグループへ移ることを確かめる

理解チェック Q2 の再計算を、期限の変更で確かめます。タスクのデータが変わると所属する表示グループも変わります。

前提はマイタスクが表示できることです。タスク一覧ページ（`/task`）で「課題17」というタスクを作り、担当者を自分、期限を今日に設定してください。

マイタスクのステータスとプロジェクトを「すべて」にし、「今日が期限」に課題用タスクが出ることを確認します。

課題用タスクを編集し、期限だけを空にして更新します。「期限なし」のグループへ移ることを確かめてください。

`src/app/my-task/page.tsx` の `groupedTasks` を読み、期限が無いタスクを入れる配列と、再計算のきっかけになる依存配列を指さして説明します。

表示されない場合は担当者がログイン中の自分か、絞り込みが残っていないかを確認します。確認後は課題用タスクを削除してください。コードは変更しません。

## 次回予告

Day 18 ではタスクにコメントを投稿する機能を実装します。チームメンバーとタスクについてコミュニケーションを取れるようになります。

---

## 次に読むもの

- 前の日: [Day 16](./day16_ステータス変更・時間記録.md)
- 次の日: [Day 18](./day18_コメント投稿.md)
- 全体の地図: [学びのロードマップ](./00-1_学びのロードマップ.md)
- 目次: [カリキュラム目次](./00_カリキュラム目次.md)
- 詰まったとき: [トラブルシューティング](./appendix_トラブルシューティング.md)
- 言葉の意味: [用語集](./appendix_用語集.md)

<!-- textlint-disable ja-technical-writing/ja-no-mixed-period, ja-technical-writing/no-doubled-conjunction, ja-technical-writing/no-exclamation-question-mark -->

---

## 奥付

| | |
|---|---|
| タイトル | Day 17: マイタスクページ（自分のタスク一覧）を作ろう |
| 著者 | 磯貝光佑 |
| 版 | 第1版（2026年9月19日） |

© 2026 磯貝光佑

本書は購入者個人の利用に限ります。本書に掲載されたコードの写経、および自分のプロジェクトへの転用・改変は自由です。本書（PDF・Markdown）および付属コードの再配布・転売・第三者との共有は形態を問わず禁止します。

<!-- textlint-enable ja-technical-writing/ja-no-mixed-period, ja-technical-writing/no-doubled-conjunction, ja-technical-writing/no-exclamation-question-mark -->
