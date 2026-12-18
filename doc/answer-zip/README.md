# task-app 答え合わせ用の完成コード

この ZIP は30日間の教材で作るタスク管理アプリの完成コードです。Day 30 まで写経した後に、自分のコードと見比べるために使います。

## 写経の土台の ZIP との違い

| | 写経の土台の ZIP | この ZIP（答え合わせ用の完成コード） |
|---|---|---|
| 使う時期 | Day 1 から。ここへ手を動かして写経します | 写経した後、または詰まった時 |
| 中身 | 土台を組み立てるスクリプトとひな形 | 完成したアプリの src/・prisma/・Vitest のテスト |
| 先に開く | 写経の土台の README | この README |

写経の途中で完成コードを丸ごと写すと、手を動かして覚える学びが減ります。まず自分で書き、合わない所だけ見比べてください。

## 入っている物

- `src/` 完成したアプリ本体（画面・API・Vitest のテスト）
- `prisma/` データベースの定義（`schema.prisma`）と変更の履歴（`migrations/`）
- `package.json` と `package-lock.json` 必要なライブラリの一覧と、版の固定
- `docker-compose.yml` 開発用とテスト用の PostgreSQL

## 動かす手順

必要な物は Node.js 26.x、npm 11.x、Docker（`docker compose` が使えること）です。展開したフォルダ `task-app-answer/` の中で、上から順に実行します。

この ZIP のデータベースは、写経の土台のデータベースとは別です。ポートは 25542・25543、データベース名は `taskapp_answer`・`taskapp_answer_test` で、写経用のデータベースが動いたままでも試せます。

```bash
# 1. 環境変数の見本をコピーする
cp .env.example .env

# 2. ライブラリを入れる（package-lock.json の版どおりに入ります）
npm ci

# 3. データベースを起動する（開発用 db とテスト用 test-db）
docker compose up -d --wait db test-db

# 4. データベースに表を作る
npx prisma migrate deploy

# 5. 型を点検する
npm run type-check

# 6. テストを流す（test-db を使います）
npm test

# 7. ビルドする
npm run build
```

手順 5〜7 がエラーなく終われば、完成コードが手元で動く状態です。

アプリを開く時は初期データを入れてから開発サーバーを起動します。

```bash
npm run db:seed
npm run dev
```

`npm run db:seed` は、消す対象のデータベースを表示して「続行しますか？ [y/N]」と聞きます。対象が `localhost:25542/taskapp_answer` であることを確かめてから `y` を入力します。ポートが `25542` ではない時や、データベース名が `taskapp_answer` ではない時は、別のデータベースなので `N` を入力してください。

ブラウザで http://localhost:3000 を開きます。管理者のメールは `.env` の `_DEVELOPER_EMAIL` が空なら `admin@example.com` で、初期パスワードは `password123` です。

## 後片付け

```bash
docker compose down
```

データベースの中身も消す時は `docker compose down -v` を使います。

## 注意

- `.env` の値はこのパソコンの中だけで使う見本です。公開するアプリでは `JWT_SECRET` を必ず変えてください。
- この ZIP の中身は教材を買った方の学習用です。再配布しないでください。
