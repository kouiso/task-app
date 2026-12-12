#!/usr/bin/env bash
set -euo pipefail

archive="rclone-v${RCLONE_RELEASE}-linux-amd64"
url="https://downloads.rclone.org/v${RCLONE_RELEASE}"
cd "$RUNNER_TEMP"
curl -fsSLO "${url}/${archive}.zip"
curl -fsSLO "${url}/SHA256SUMS"
grep -F "${archive}.zip" SHA256SUMS | sha256sum -c -
unzip -q "${archive}.zip"
echo "${PWD}/${archive}" >> "$GITHUB_PATH"
"${PWD}/${archive}/rclone" version
