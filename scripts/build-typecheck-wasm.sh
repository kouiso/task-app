#!/usr/bin/env bash
set -euo pipefail

# 写経の型チェック画面（typecheck/index.html）が読む tsc-wasm-data.js を作る。
# TypeScript 7.1 の WebAssembly 版コンパイラ（tsc.wasm）は 52MB あって jsdelivr の
# 50MB 上限を超えるので CDN からは配れない。gzip で 13MB まで潰して base64 の
# JS に包み、教材 ZIP に同梱すればブラウザだけで型チェックが完結する。

WASM_PACKAGE_VERSION="7.1.0-dev.20261030.1"
TARBALL_URL="https://registry.npmjs.org/@typescript/typescript-wasip1-wasm/-/typescript-wasip1-wasm-${WASM_PACKAGE_VERSION}.tgz"
# npm レジストリのメタデータが示す版ごとの完全性ハッシュ。52MB の実行バイナを
# 販売用 ZIP へ無検証で入れるわけにいかないので固定して照合する。
# 版を上げる時はレジストリの dist.integrity を確かめて一緒に更新する。
WASM_TARBALL_INTEGRITY_SHA512="m3WKNe9Wa0EsTOJXpf1t55hB7TzArcfuiygFi5MgD6EL5xB3eUTN9xNRklv/m0yyXSoVmpqdYNgujjgroCPlNA=="

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# 出力先は第1引数。省略時は typecheck/（ローカルで画面を試す時用）。
OUTPUT_DIR="${1:-$(cd "${SCRIPT_DIR}/.." && pwd)/typecheck}"
OUTPUT_FILE="${OUTPUT_DIR}/tsc-wasm-data.js"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/typecheck-wasm.XXXXXX")"
cleanup() {
  rm -rf "${WORK_DIR}"
}
trap cleanup EXIT

if [ -f "${OUTPUT_FILE}" ] && grep -q "${WASM_PACKAGE_VERSION}" "${OUTPUT_FILE}"; then
  echo "tsc-wasm-data.js は最新です: ${OUTPUT_FILE}"
  exit 0
fi

echo "=== tsc.wasm ${WASM_PACKAGE_VERSION} を取得 ==="
curl -fsSL "${TARBALL_URL}" -o "${WORK_DIR}/wasm.tgz"
# 完全性の照合。固定した base64 のハッシュを hex へ直し、取得した tarball の
# sha512（hex）と文字で比べる。od は POSIX なので mac でも CI の ubuntu でも同じ。
actual_sha512_hex="$(shasum -a 512 "${WORK_DIR}/wasm.tgz" | cut -d' ' -f1)"
expected_sha512_hex="$(printf '%s' "${WASM_TARBALL_INTEGRITY_SHA512}" | base64 -d | od -A n -t x1 | tr -d ' \n')"
if [ "${actual_sha512_hex}" != "${expected_sha512_hex}" ]; then
  echo "エラー: 取得した tarball の sha512 がレジストリの完全性ハッシュと合いません。配線を疑って中止します。" >&2
  exit 1
fi
tar -xzf "${WORK_DIR}/wasm.tgz" -C "${WORK_DIR}" package/lib/tsc.wasm

mkdir -p "${OUTPUT_DIR}"
# base64 は1行に潰す。読むのはブラウザだけで人が開く物ではないので折らない。
# 先頭のコメント行で版を示し、上の冪等判定が効くようにする。
{
  echo "// tsc.wasm ${WASM_PACKAGE_VERSION}（gzip+base64）。scripts/build-typecheck-wasm.sh が生成する。手で編集しない。"
  printf 'window.TSC_WASM_GZIP_BASE64="'
  gzip -9 -c "${WORK_DIR}/package/lib/tsc.wasm" | base64 | tr -d '\n'
  echo '";'
} > "${OUTPUT_FILE}.tmp"
mv "${OUTPUT_FILE}.tmp" "${OUTPUT_FILE}"
echo "生成しました: ${OUTPUT_FILE}（$(wc -c < "${OUTPUT_FILE}" | tr -d ' ') bytes）"
