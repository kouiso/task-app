#!/usr/bin/env bash
set -euo pipefail

# 「答え合わせ用の完成コード」ZIP の検査。build-answer-zip.sh が ZIP を確定する前に呼ぶ。
# 見るのは3つ。必要な物が入っている事、入れてはいけない物が1件も無い事、
# 販売ページの約束（src/・prisma/・Vitest のテスト）の数が0でない事。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
ZIP_PATH="${1:-${PROJECT_ROOT}/task-app-answer.zip}"
TOP="task-app-answer"

if [ ! -f "${ZIP_PATH}" ]; then
  echo "答え合わせ用 ZIP が見つかりません: ${ZIP_PATH}" >&2
  exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/answer-check.XXXXXX")"
trap 'rm -rf "${WORK}"' EXIT
ENTRIES="${WORK}/entries.txt"
unzip -Z1 "${ZIP_PATH}" > "${ENTRIES}"

fail=0
report() { echo "答え合わせ用 ZIP の検査に落ちました: $1" >&2; fail=1; }

# 先頭の階層は1つだけ。展開した時に作業フォルダへ散らばらないようにする。
if grep -qvE "^${TOP}/" "${ENTRIES}"; then
  report "先頭が ${TOP}/ でない項目があります"
fi

required_entries=(
  "${TOP}/README.md"
  "${TOP}/.env.example"
  "${TOP}/package.json"
  "${TOP}/package-lock.json"
  "${TOP}/tsconfig.json"
  "${TOP}/vitest.config.ts"
  "${TOP}/next.config.ts"
  "${TOP}/docker-compose.yml"
  "${TOP}/prisma/schema.prisma"
  "${TOP}/src/test/setup.ts"
  "${TOP}/src/server/api/root.ts"
  "${TOP}/prisma.config.ts"
  "${TOP}/postcss.config.js"
  "${TOP}/tailwind.config.js"
  "${TOP}/.npmrc"
  "${TOP}/patches/next+15.5.29.patch"
  "${TOP}/prisma/migrations/migration_lock.toml"
)
for entry in "${required_entries[@]}"; do
  if ! grep -Fxq -- "${entry}" "${ENTRIES}"; then
    report "必要なファイルがありません: ${entry}"
  fi
done

# 入れてはいけない物。項目名の途中の階層でも、末尾のファイル名でも当てる。
forbidden_pattern='(^|/)(\.git|\.github|\.husky|\.claude|\.agents|\.copilot|\.gemini|\.cursor|\.mcp\.json|\.devcontainer|node_modules|\.next|AGENTS\.md|CLAUDE\.md|CLAUDE\.local\.md|GEMINI\.md|copilot-instructions\.md|\.cursorrules|\.clinerules|\.windsurfrules|\.aider[^/]*|(handoff|audit|evidence|reports|prompt|material)[^/]*\.md|handoff|audit|evidence|reports|prompt|material|edu-creator|edu-config\.yaml|skills-lock\.json|context-mode-guidance[^/]*|\.env|\.env\.[^/]*|id_rsa[^/]*|id_ed25519[^/]*|[^/]*\.pem|[^/]*\.key|[^/]*\.p12|[^/]*\.db|[^/]*\.db-[a-z]+|[^/]*\.sqlite3?(-[a-z]+)?|\.DS_Store)(/|$)'
# .env.example だけは見本として許す。
forbidden_hits="$(grep -iE "${forbidden_pattern}" "${ENTRIES}" | grep -vxF "${TOP}/.env.example" || true)"
if [ -n "${forbidden_hits}" ]; then
  report "入れてはいけない項目があります:"
  echo "${forbidden_hits}" >&2
fi

# 中身の走査。鍵の本体や、よくある秘密の形が文面に入っていないかを見る。
unzip -q "${ZIP_PATH}" -d "${WORK}/x"
secret_hits="$(grep -rIlE -e '-----BEGIN [A-Z ]*PRIVATE KEY-----' -e 'ghp_[A-Za-z0-9]{30,}' -e 'AKIA[0-9A-Z]{16}' -e 'xox[abp]-[A-Za-z0-9-]{20,}' -e 'sk-[A-Za-z0-9_-]{32,}' -e 'github_pat_[A-Za-z0-9_]{30,}' -e 'npm_[A-Za-z0-9]{36}' "${WORK}/x" || true)"
if [ -n "${secret_hits}" ]; then
  report "秘密に見える文字列を含むファイルがあります:"
  echo "${secret_hits}" >&2
fi

# 写経の土台の DB（25532・25533・taskapp_test・user:password）への接続が1か所でも残ると、
# 読者の学習用 DB を消す恐れがある。ZIP 全体で0件でなければならない。
db_hits="$(grep -rIlE -e 'localhost:2553[23]' -e 'user:password@' -e 'taskapp_test' -e '2553[23]' "${WORK}/x" || true)"
if [ -n "${db_hits}" ]; then
  report "写経の土台のデータベースと同じ接続先が残っています:"
  echo "${db_hits}" >&2
fi

src_count="$(grep -cE "^${TOP}/src/.+[^/]$" "${ENTRIES}" || true)"
prisma_count="$(grep -cE "^${TOP}/prisma/.+[^/]$" "${ENTRIES}" || true)"
test_count="$(grep -cE "^${TOP}/src/.+\.test\.tsx?$" "${ENTRIES}" || true)"
total_count="$(grep -vc '/$' "${ENTRIES}" || true)"
[ "${src_count}" -gt 0 ] || report "src/ のファイルが0件です"
[ "${prisma_count}" -gt 0 ] || report "prisma/ のファイルが0件です"
[ "${test_count}" -gt 0 ] || report "Vitest のテストが0件です"

if [ "${fail}" -ne 0 ]; then
  exit 1
fi
echo "答え合わせ用 ZIP の検査に通りました: 全 ${total_count} 項目 / src ${src_count} / prisma ${prisma_count} / テスト ${test_count} / 入れてはいけない項目 0"
