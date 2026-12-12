#!/usr/bin/env bash
set -euo pipefail

previous_version=${1:-}
mode=build

if [ -z "$previous_version" ]; then
  echo "前の版が指定されていないため教材 PDF を組む"
else
  decision=$(GITHUB_OUTPUT='' node "$(dirname "$0")/pdf-release-inputs.mjs" \
    --base "v${previous_version}" --head HEAD)
  printf '%s\n' "$decision"

  if [[ "$decision" == pdf_inputs_changed=false$'\n'* ]]; then
    # 版のディレクトリを一覧にすると、ZIP が無い場合と R2 の読み取り失敗を区別できる。
    previous_files=$(rclone lsf --files-only "r2:${BUCKET}/releases/task-app/${previous_version}/")
    if grep -Fxq -- "$TEXTBOOK_ZIP_NAME" <<< "$previous_files"; then
      mode=copy
    else
      echo "::warning::前の版に教材 ZIP が無いため教材 PDF を組む"
    fi
  fi
fi

echo "mode=$mode" >> "$GITHUB_OUTPUT"
