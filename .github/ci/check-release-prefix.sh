#!/usr/bin/env bash
set -euo pipefail

# 不変 prefix の約束: 同じ版の置き場に販売 ZIP・教材 ZIP・答え合わせ用 ZIP のどれかがあれば上書きせず止める。
# 組版の前と公開の直前の両方から呼ぶ。前は 70 分の組版を無駄にしないため、直前は競合に備えるため。
dest="r2:${BUCKET}/${RELEASE_PREFIX:?}"
existing=$(rclone lsf --files-only "$dest")
for name in "$ZIP_NAME" "$TEXTBOOK_ZIP_NAME" "${ANSWER_ZIP_NAME:?}"; do
  if grep -Fxq -- "$name" <<< "$existing"; then
    echo "::error::${dest}${name} は既に存在します。不変 prefix の約束により上書きしません（version を上げてください）"
    exit 1
  fi
done
