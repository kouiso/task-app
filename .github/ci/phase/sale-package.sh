#!/usr/bin/env bash
bash scripts/build-zip.sh
# 答え合わせ用の完成コード ZIP も、PR のうちに作って検査まで通す。
bash scripts/build-answer-zip.sh
