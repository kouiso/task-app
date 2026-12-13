#!/usr/bin/env bash
set -euo pipefail

dest="r2:${BUCKET}/${RELEASE_PREFIX:?}"
bash "$(dirname "$0")/check-release-prefix.sh"

case "$TEXTBOOK_MODE" in
  build) textbook_source="$TEXTBOOK_ZIP_PATH" ;;
  copy)
    textbook_source="r2:${BUCKET}/releases/task-app/${PREVIOUS_VERSION:?}/${TEXTBOOK_ZIP_NAME}"
    # 検査と artifact のために元の ZIP を取得する。版どうしのコピーにはローカルファイルを使わない。
    rclone copyto "$textbook_source" "$TEXTBOOK_ZIP_PATH"
    ;;
  *) echo "::error::教材 ZIP の準備方法が決まっていません"; exit 1 ;;
esac
bash "$(dirname "$0")/check-textbook-zip.sh" "$TEXTBOOK_ZIP_PATH"

rclone copyto --immutable -v --stats-one-line "$ZIP_PATH" "${dest}${ZIP_NAME}"
rclone copyto --immutable -v --stats-one-line "$textbook_source" "${dest}${TEXTBOOK_ZIP_NAME}"

# コピーが成功を返しても、2つの ZIP が見えるまでは後続の通知を通さない。
published=$(rclone lsf --files-only "$dest")
for name in "$ZIP_NAME" "$TEXTBOOK_ZIP_NAME"; do
  if ! grep -Fxq -- "$name" <<< "$published"; then
    echo "::error::配置先に ${dest}${name} が見つかりません"
    exit 1
  fi
done
