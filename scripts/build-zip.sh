#!/usr/bin/env bash
set -euo pipefail

# このスクリプトは販売用ZIP（task-app-curriculum-v1.1.zip）を作るためにある。
# 商品は「教材PDF 36冊」と「写経用の土台（この ZIP）」の2点で、読者は PDF を
# 見ながらこの ZIP へ写経する。だからここに梱包するのは、ZIP 展開後に
# scaffold-from-scratch.sh が土台を組み立てるのに要るものだけである。
# 何度実行しても同じ結果になるよう冪等に設計してある。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
BUILD_PARENT="$(mktemp -d "${TMPDIR:-/tmp}/task-app-curriculum-package.XXXXXX")"
BUILD_DIR="${BUILD_PARENT}/task-app"
ZIP_NAME="task-app-curriculum-v1.1.zip"
OUTPUT_ZIP="${PROJECT_ROOT}/${ZIP_NAME}"
CANDIDATE_PARENT="$(mktemp -d "${PROJECT_ROOT}/.${ZIP_NAME}.XXXXXX")"
CANDIDATE_ZIP="${CANDIDATE_PARENT}/${ZIP_NAME}"

cleanup() {
  rm -rf "${BUILD_PARENT}"
  rm -rf "${CANDIDATE_PARENT}"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

echo "=== task-app 販売用ZIP ビルド開始 ==="
echo "プロジェクトルート: ${PROJECT_ROOT}"
echo "ビルド一時ディレクトリ: ${BUILD_DIR}"

mkdir -p "${BUILD_DIR}"

# ---- scaffold 補助ファイル ----
# 完成アプリの package.json / src / prisma は入れない。
# これらがあると scaffold-from-scratch.sh が create-next-app をスキップし、
# Day 01 の説明と実際の開始状態が食い違うためである。
required_files=(
  "README.md"
  ".env.example"
  ".mise.toml"
  ".node-version"
  "doc/SUPPORTED_ENVIRONMENTS.md"
  "scripts/scaffold-from-scratch.sh"
  "scripts/verify-scaffold-database.cjs"
  "patches/next+15.5.29.patch"
)

reject_source_symlinks() {
  local relative_path="$1"
  local source_path="${PROJECT_ROOT}/${relative_path}"
  # 末端だけの確認では doc/ などのリンク経由で外部データをコピーしてしまう。
  while [ "${source_path}" != "${PROJECT_ROOT}" ]; do
    if [ -L "${source_path}" ]; then
      echo "配布元にシンボリックリンクがあります: ${relative_path}" >&2
      return 1
    fi
    source_path="$(dirname "${source_path}")"
  done
}

for relative_path in "${required_files[@]}"; do
  reject_source_symlinks "${relative_path}"
  source_path="${PROJECT_ROOT}/${relative_path}"
  if [ ! -f "${source_path}" ]; then
    echo "必要な配布ファイルが見つかりません: ${relative_path}" >&2
    exit 1
  fi
  mkdir -p "${BUILD_DIR}/$(dirname "${relative_path}")"
  cp -p "${source_path}" "${BUILD_DIR}/${relative_path}"
done

# material/ は ZIP に入れない。読者は PDF を見ながらこの土台へ写経するので、
# 同じ内容の原稿 Markdown と、PDF へ焼き込み済みの画面写真は使い道が無い。
# 集めた後に外すのではなく最初から集めん。build ディレクトリに置かなければ
# 混入の経路そのものが無くなる。

support_directories=(
  "_app-api-trpc"
  "_app-base"
  "_app-components"
  "_constants"
  "_docker"
  "_lib-base"
  "_lib-utils"
  "_prisma"
  "_seed"
  "_server-base"
  "_server-routers"
  "_trpc-base"
  "_ui-components"
)

for directory in "${support_directories[@]}"; do
  reject_source_symlinks "scripts/${directory}"
  source_directory="${PROJECT_ROOT}/scripts/${directory}"
  if [ ! -d "${source_directory}" ]; then
    echo "必要な scaffold 補助ディレクトリが見つかりません: scripts/${directory}" >&2
    exit 1
  fi
  # zip はリンク先を読み込むため、補助ツリー内のリンクも配布対象にできない。
  source_symlink="$(find "${source_directory}" -type l -print -quit)"
  if [ -n "${source_symlink}" ]; then
    echo "scaffold 補助ディレクトリにシンボリックリンクがあります: scripts/${directory}" >&2
    exit 1
  fi
  mkdir -p "${BUILD_DIR}/scripts/${directory}"
  if [ "${directory}" = "_server-routers" ]; then
    rsync -a \
      --exclude="project.ts" \
      --exclude="task.ts" \
      --exclude="search.ts" \
      --exclude="comment.ts" \
      --exclude="report.ts" \
      --exclude="user.ts" \
      "${source_directory}/" "${BUILD_DIR}/scripts/${directory}/"
  else
    rsync -a "${source_directory}/" "${BUILD_DIR}/scripts/${directory}/"
  fi
done

# ---- 写経の型チェック画面（#816・実験のおまけ） ----
# tsc.wasm は 52MB で jsdelivr の上限を超えるので CDN 配信できず、gzip+base64 の
# JS として ZIP にだけ同梱する。生成物はリポジトリに入れない（差分が読めなくなるので）。
reject_source_symlinks "typecheck/index.html"
mkdir -p "${BUILD_DIR}/typecheck"
cp -p "${PROJECT_ROOT}/typecheck/index.html" "${BUILD_DIR}/typecheck/index.html"
bash "${PROJECT_ROOT}/scripts/build-typecheck-wasm.sh" "${BUILD_DIR}/typecheck"

# ---- ZIP 作成 ----
# 既存の販売用 ZIP は、新しい候補が検査に通るまで残す。途中で必要ファイルが
# 欠けたり割り込まれたりしても、直前の正常な成果物を失わないためである。
cd "${BUILD_PARENT}"
# 除外を足すときは、必ずこの zip 側に書く。sale_package.py が、このファイル全文から
# rsync の除外指定を正規表現で拾って「読者が自分で書くルーター」の一覧を組み立てて
# いるため、上の rsync に除外を足すとその一覧に紛れ込んで検査が壊れる。
# 同じ理由で、このコメントにも rsync の除外指定の書式を書いてはいけない。
zip -qr "${CANDIDATE_ZIP}" "task-app" \
  -x "*.DS_Store" \
  -x "task-app/scripts/_server-routers/_helpers/lock.ts"

bash "${PROJECT_ROOT}/scripts/curriculum-qa/check-sale-package.sh" "${CANDIDATE_ZIP}"
mv -f "${CANDIDATE_ZIP}" "${OUTPUT_ZIP}"

ZIP_SIZE=$(du -sh "${OUTPUT_ZIP}" | cut -f1)
# 数える対象を zip の除外条件に揃える。揃えんと表示だけが実際の同梱数とずれる
FILE_COUNT=$(find "${BUILD_DIR}" -type f ! -name ".DS_Store" | wc -l | tr -d " ")
echo ""
echo "=== ビルド完了 ==="
echo "出力ファイル: ${OUTPUT_ZIP}"
echo "ZIP サイズ: ${ZIP_SIZE}"
echo "配布ファイル数: ${FILE_COUNT}"
