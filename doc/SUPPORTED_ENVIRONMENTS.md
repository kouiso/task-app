# Supported Environments

このドキュメントは TaskApp 教材と開発環境のサポート対象を明文化するものです。
Day01 の環境構築手順、`README.md`、CI/ローカル検証の前提条件はこの表に合わせます。

## サポート対象

| 項目 | サポート対象 | 固定・確認元 | 確認コマンド |
|------|--------------|--------------|--------------|
| OS | macOS 13 以上 | Day01 setup E2E の対象 | `sw_vers` |
| OS | Windows 11 + WSL2 | Day01 setup E2E の対象 | `wsl.exe --version` / `lsb_release -a` |
| OS | Ubuntu 22.04 LTS | Day01 setup E2E の対象 | `lsb_release -a` |
| Node.js | 26.x | `.mise.toml` の `node = "26.15.0"` / `package.json` の `engines.node = "26.x"` | `node -v` |
| npm | 11.x | Node.js 26.15.0 に同梱 | `npm -v` |
| PostgreSQL | 16-alpine | `docker-compose.yml` の `postgres:16-alpine` | `docker compose ps` |
| Docker runtime | Docker Desktop / OrbStack / Docker Engine | ローカル PostgreSQL 起動に使用 | `docker -v` / `docker compose version` |
| エディタ | VS Code 推奨 | 教材本文の操作説明に合わせる | `code --version` |

## バージョン管理方針

- mise を使う場合は、同梱の `.mise.toml` を `mise trust` で許可してから `mise install` を実行します。
- mise を使わない場合は Day 01 の OS 別手順で Node.js 26 を導入します。
- npm は 11.x をサポート対象にします。
- PostgreSQL はローカルに直接インストールせず、`docker-compose.yml` の `postgres:16-alpine` を使います。
- macOS は Docker Desktop または OrbStack を使います。Windows は WSL2 上で Docker Desktop 連携を有効にしてください。
- Ubuntu は Docker Engine と Docker Compose plugin を使います。

## Day01 Setup E2E 確認項目

各 OS で Day01 の環境構築が成立することを確認するときは、次の手順を実行し、結果を PR または証跡ファイルに残します。

| 確認 | コマンド | 成功条件 |
|------|----------|----------|
| Node.js 固定 | `mise trust && mise install && node -v` | `v26.15.0` が表示される |
| npm 確認 | `npm -v` | `11.` で始まるバージョンが表示される |
| 依存関係インストール | `npm install` | エラーなく完了する |
| PostgreSQL 起動 | `docker compose up -d` | `db` と `test-db` が起動する |
| Prisma 生成 | `npm run db:generate` | Prisma Client 生成が成功する |
| アプリ起動 | `npm run dev` | `http://localhost:3000` が表示できる |
| テスト DB 確認 | `npm test` | Vitest が実行できる |

## OS 別の注意点

### macOS 13 以上

- Docker Desktop または OrbStack のどちらかを起動してから `docker compose up -d` を実行します。
- Apple Silicon / Intel のどちらも Docker の Linux コンテナ上で `postgres:16-alpine` を使います。

### Windows 11 + WSL2

- 作業ディレクトリは WSL2 の Linux ファイルシステム側に置きます。
- Docker Desktop の WSL integration を有効にします。
- コマンドは WSL2 のシェルから実行します。

### Ubuntu 22.04 LTS

- Ubuntu（WSL2 を含む）では Node.js 26 の起動に `libatomic1` が必要です。入っていなければ `sudo apt-get install -y libatomic1` を実行します。
- [Docker 公式の Ubuntu 手順](https://docs.docker.com/engine/install/ubuntu/)で Docker Engine を導入します。
- `docker-compose-plugin` も導入し、`docker compose version` で確認します。
- 権限エラーが出る場合は、ユーザーを `docker` グループへ追加し、シェルを開き直してください。

## サポート外

- Node.js 26.x 以外
- npm 11.x 以外
- PostgreSQL 15 以下、または Docker 以外で直接起動した PostgreSQL
- Windows の PowerShell / cmd.exe だけでの実行
- Ubuntu 20.04 以下または 24.04 以上を前提にした未検証環境
