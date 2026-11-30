#!/usr/bin/env bash
# Phase 1b の分母を機械で出す。Coverage Report の ✅/❌ を手で埋める前に必ずこれを走らせる。
#
# なぜ script か: Phase 1b は 2026-08-10 に散文で追記され、同じ日のうちに同じ形で破られた
# (#3193 → #3317/#3320)。散文の義務は「読んだつもり」を止められへん。止まるのは、
# 読むべきものの総数が先に数字で出とる時だけ。numerator (どれだけ読んだか) は Claude が埋める。
# denominator (何件あるか) はここが出す。
#
# usage: coverage-denominator.sh <owner/repo> <pr-number> [<pr-number> ...]

set -uo pipefail
[ $# -ge 2 ] || { echo "usage: $0 <owner/repo> <pr> [<pr> ...]" >&2; exit 2; }
REPO="$1"; shift

TALLY=$(mktemp); trap 'rm -f "$TALLY"' EXIT
bump(){ echo x >> "$TALLY"; }
URLRE='https?://[^ )>"'"'"'`]+'
gaps=0

emit_urls() {  # $1=label $2=text
  printf '%s' "$2" | grep -oE "$URLRE" \
    | grep -viE 'github\.com/[^/]+/[^/]+/(pull|issues|commit|blob|tree)/|user-images|user-attachments|shields\.io|coderabbit|vercel\.com|githubusercontent' \
    | sort -u | while read -r u; do echo "  [ ] $1: $u"; bump; done
}

for PR in "$@"; do
  echo "=============================================================="
  echo "## 取得すべきものの総数 — $REPO#$PR"
  echo "=============================================================="

  meta=$(gh pr view "$PR" --repo "$REPO" --json title,body,closingIssuesReferences 2>/dev/null) || {
    echo "  !! gh pr view 失敗。取得できてへん = GAPS"; bump; continue; }

  echo "PR: $(printf '%s' "$meta" | jq -r .title)"

  # PR 本文のレビューコメント数（人間 + bot）
  rc=$(gh api "repos/$REPO/pulls/$PR/comments" --paginate --jq 'length' 2>/dev/null || echo '?')
  cc=$(gh api "repos/$REPO/issues/$PR/comments"  --paginate --jq 'length' 2>/dev/null || echo '?')
  echo "  レビューコメント: ${rc}件 / 会話コメント: ${cc}件  ← 全部読むこと"
  bump; bump

  body=$(printf '%s' "$meta" | jq -r '.body // ""')
  emit_urls "PR本文の外部リンク" "$body"

  # 紐づく Issue の集合 = closingIssuesReferences ∪ PR本文の Closes/Refs/#NNNN/issue URL。
  # closingIssuesReferences だけでは足りん: base が別PRやと GitHub が Closes を紐付けへんし、
  # 「Refs: <親Issue>」は最初から紐付け対象やない。2026-08-10 に落としたのはこの2つ
  # (example-site#17954 = Refs だけ / example-site#20983 = base が別PRで未紐付け)。
  { printf '%s' "$meta" | jq -r '.closingIssuesReferences[]? | "\(.repository.owner.login)/\(.repository.name) \(.number)"'
    printf '%s' "$body" \
      | grep -oE '(https?://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/issues/[0-9]+|[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+#[0-9]+)' \
      | sed -E 's|https?://github\.com/([^/]+/[^/]+)/issues/([0-9]+)|\1 \2|; s|^([^ #]+)#([0-9]+)$|\1 \2|'
  } | sort -u | while read -r irepo inum; do
      [ -n "${irepo:-}" ] && [ -n "${inum:-}" ] || continue
      ib=$(gh issue view "$inum" --repo "$irepo" --json title,body 2>/dev/null) || continue
      n=$(gh api "repos/$irepo/issues/$inum/comments" --paginate --jq 'length' 2>/dev/null || echo '?')
      echo "  紐づくIssue: $irepo#$inum — $(printf '%s' "$ib" | jq -r .title)"
      echo "    本文 [ ] / コメント ${n}件 [ 0/${n} ]  ← 本文だけでは仕様やない。決定はコメントに載る"; bump
      emit_urls "  Issue#${inum}の外部リンク" "$(printf '%s' "$ib" | jq -r '.body // ""')"
      # Issue 本文が参照する親 Issue（Refs: / #NNNN）も分母に入れる
      printf '%s' "$ib" | jq -r '.body // ""' | grep -oE '(Refs?|Parent|親)[^0-9]{0,8}#[0-9]+|https?://github\.com/[^/]+/[^/]+/issues/[0-9]+' \
        | grep -oE '[0-9]+$' | sort -u | while read -r p; do
            [ "$p" = "$inum" ] && continue
            pn=$(gh api "repos/$irepo/issues/$p/comments" --paginate --jq 'length' 2>/dev/null || echo '?')
            echo "    親Issue: $irepo#$p — 本文 [ ] / コメント ${pn}件 [ 0/${pn} ]"; bump
          done
    done
  echo
done

cat <<'EOF'
--------------------------------------------------------------
ここに出た [ ] を全部 [x] にするまで、approve / 指摘なし / マージ可否を
1文字も言わへん。埋められへんものが1件でも残ったら、その時点で
AskUserQuestion を出す (A:中身をコピペで渡す / B:未取得のまま続行 /
C:代替URL / D:このPRをscope外)。黙って進んで後から白状するのは違反。
--------------------------------------------------------------
EOF
N=$(wc -l < "$TALLY" | tr -d " ")
echo "未読の項目: ${N}件。ゼロになるまで結論は言わへん。"
[ "$N" -eq 0 ] || exit 1
exit 0
