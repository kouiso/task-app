#!/usr/bin/env bash
set -euo pipefail

# 「答え合わせ用の完成コード」ZIP（task-app-answer.zip）を作る。
# 写経の土台の ZIP（build-zip.sh）は、完成アプリの src/ と prisma/ を入れない。
# 読者が Day 1 から自分で書くためである。こちらは逆に、読者が写経の後で自分の
# コードと見比べるための完成品だけを入れる。2つの ZIP は役目が違うので、スクリプトも分ける。
#
# 集め方は git で追跡中のファイルだけを、下の許可リストで絞る。作業ツリーに
# .env・鍵・DB の実体・AI 用の設定が落ちていても、追跡していなければ入らない。
# 追跡中でも許可リストに無い物（.claude・AGENTS.md・material・handoff・*.db など）は入らない。
# 何度実行しても同じ結果になるよう冪等に設計してある。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ZIP_NAME="task-app-answer.zip"
TOP_DIR="task-app-answer"
OUTPUT_ZIP="${PROJECT_ROOT}/${ZIP_NAME}"
BUILD_PARENT="$(mktemp -d "${TMPDIR:-/tmp}/task-app-answer-package.XXXXXX")"
BUILD_DIR="${BUILD_PARENT}/${TOP_DIR}"
CANDIDATE_PARENT="$(mktemp -d "${PROJECT_ROOT}/.${ZIP_NAME}.XXXXXX")"
CANDIDATE_ZIP="${CANDIDATE_PARENT}/${ZIP_NAME}"

cleanup() {
  rm -rf "${BUILD_PARENT}"
  rm -rf "${CANDIDATE_PARENT}"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

echo "=== task-app 答え合わせ用 ZIP ビルド開始 ==="
echo "プロジェクトルート: ${PROJECT_ROOT}"

mkdir -p "${BUILD_DIR}"

# 完成アプリを動かすのに要る物。リポジトリ直下のファイルと、ディレクトリ単位の2種類。
included_files=(
  "package.json"
  "package-lock.json"
  ".npmrc"
  ".node-version"
  ".mise.toml"
  "tsconfig.json"
  "next.config.ts"
  "postcss.config.js"
  "tailwind.config.js"
  "components.json"
  "vitest.config.ts"
  "prisma.config.ts"
)
included_directories=(
  "src"
  "prisma"
  "patches"
  "public"
)

# ZIP 専用の文面。リポジトリの README.md は写経の土台の案内なので、そのまま入れない。
answer_readme="${PROJECT_ROOT}/doc/answer-zip/README.md"
answer_env="${PROJECT_ROOT}/doc/answer-zip/env.example"
answer_compose="${PROJECT_ROOT}/doc/answer-zip/docker-compose.yml"

reject_source_symlinks() {
  local relative_path="$1"
  local source_path="${PROJECT_ROOT}/${relative_path}"
  while [ "${source_path}" != "${PROJECT_ROOT}" ]; do
    if [ -L "${source_path}" ]; then
      echo "配布元にシンボリックリンクがあります: ${relative_path}" >&2
      return 1
    fi
    source_path="$(dirname "${source_path}")"
  done
}

# 作業ツリーでなく git の追跡一覧から集める。git が使えない場所では作らず止まる。
if ! git -C "${PROJECT_ROOT}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "git の作業ツリーの外では作れません（追跡中のファイルだけを集めるため）" >&2
  exit 1
fi

tracked_list="${BUILD_PARENT}/tracked.list"
git -C "${PROJECT_ROOT}" ls-files -z -- "${included_files[@]}" "${included_directories[@]}" > "${tracked_list}"

copied=0
while IFS= read -r -d '' relative_path; do
  # DB の実体と、環境変数の実ファイルは、追跡中でも入れない。
  # 拡張子の大文字小文字は問わない（macOS の bash 3.2 でも動くよう tr で小文字にする）。
  lower_path="$(printf '%s' "${relative_path}" | tr '[:upper:]' '[:lower:]')"
  case "${lower_path}" in
    *.db|*.db-journal|*.db-wal|*.db-shm|*.sqlite|*.sqlite-journal|*.sqlite-wal|*.sqlite-shm|*.sqlite3|*.sqlite3-journal|*.sqlite3-wal|*.sqlite3-shm|.env|.env.*|*/.env|*/.env.*|*.pem|*.key|*.p12) continue ;;
  esac
  reject_source_symlinks "${relative_path}"
  mkdir -p "${BUILD_DIR}/$(dirname "${relative_path}")"
  cp -p "${PROJECT_ROOT}/${relative_path}" "${BUILD_DIR}/${relative_path}"
  copied=$((copied + 1))
done < "${tracked_list}"

if [ "${copied}" -eq 0 ]; then
  echo "追跡中の配布ファイルが1件もありません" >&2
  exit 1
fi

for file in "${answer_readme}" "${answer_env}" "${answer_compose}"; do
  reject_source_symlinks "${file#"${PROJECT_ROOT}/"}"
  if [ ! -f "${file}" ]; then
    echo "必要な配布ファイルが見つかりません: ${file#"${PROJECT_ROOT}/"}" >&2
    exit 1
  fi
done
cp -p "${answer_readme}" "${BUILD_DIR}/README.md"
cp -p "${answer_env}" "${BUILD_DIR}/.env.example"
# docker-compose.yml も専用の物を入れる。リポジトリの物は写経の土台の DB（25532・25533）と同じ
# ポート・DB 名なので、そのまま入れると読者の学習用 DB とぶつかる。
cp -p "${answer_compose}" "${BUILD_DIR}/docker-compose.yml"

# 設定が無い時の既定値にも写経の土台の DB が残っているので、答え合わせ用の値に置き換える。
# .env が無いまま npm test を流しても、読者の学習用 DB には届かない。
rewrite_db_default() {
  local file="$1"
  [ -f "${file}" ] || return 0
  sed -e "s#user:password@#answer:answer@#g" \
      -e "s#taskapp_test#taskapp_answer_test#g" \
      -e "s#25533#25543#g" \
      "${file}" > "${file}.rewritten"
  mv "${file}.rewritten" "${file}"
}
rewrite_db_default "${BUILD_DIR}/vitest.config.ts"
rewrite_db_default "${BUILD_DIR}/src/test/setup.ts"

# ---- ZIP 作成 ----
# 既存の ZIP は、新しい候補が検査に通るまで残す。途中で止まっても直前の正常な成果物を失わない。
cd "${BUILD_PARENT}"
zip -qrX "${CANDIDATE_ZIP}" "${TOP_DIR}" -x "*.DS_Store"

bash "${PROJECT_ROOT}/scripts/curriculum-qa/check-answer-package.sh" "${CANDIDATE_ZIP}"
mv -f "${CANDIDATE_ZIP}" "${OUTPUT_ZIP}"

ZIP_SIZE=$(du -sh "${OUTPUT_ZIP}" | cut -f1)
FILE_COUNT=$(unzip -Z1 "${OUTPUT_ZIP}" | grep -vc '/$' || true)
echo ""
echo "=== ビルド完了 ==="
echo "出力ファイル: ${OUTPUT_ZIP}"
echo "ZIP サイズ: ${ZIP_SIZE}"
echo "配布ファイル数: ${FILE_COUNT}"
