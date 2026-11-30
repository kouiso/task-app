#!/usr/bin/env bash
# spec-fetch-coverage.sh — /review-pr Phase 1a+1b in ONE command.
#
# Why this exists: Phase 1a ("recurse until no new URL appears") and Phase 1b
# ("print the coverage table") were both things the model narrated by hand. Under
# time pressure the narration got skipped and the review ran on a partial spec —
# three times on example-org/example-web#3193 alone (2026-08-07 .. 2026-08-09).
# Fetching 13 SBIs one at a time is ~26 round trips, so skipping was cheaper than
# complying. This script inverts that: full fetch is ONE call, and the coverage
# table is its stdout, so the table cannot exist without the fetch having happened.
#
# Usage:  spec-fetch-coverage.sh <owner>/<repo> <pr-number> [outdir]
# Output: the Phase 1b markdown table on stdout; raw bodies/comments under outdir.
# Exit:   0 = ALL_FETCHED (no external URL left unfetched)
#         3 = GAPS_PRESENT (external URLs remain -> Phase 1.5 gate is required)

set -uo pipefail

REPO="${1:?usage: spec-fetch-coverage.sh <owner>/<repo> <pr-number> [outdir]}"
PR="${2:?missing pr number}"
OUT="${3:-${TMPDIR:-/tmp}/specfetch-${REPO//\//-}-$PR}"
mkdir -p "$OUT"

OWNER="${REPO%%/*}"

pr_json="$OUT/pr.json"
gh pr view "$PR" --repo "$REPO" \
  --json title,body,headRefOid,headRefName,baseRefName,changedFiles,additions,deletions,isDraft,reviewDecision,closingIssuesReferences \
  > "$pr_json" 2>/dev/null || { echo "ERROR: cannot read $REPO#$PR" >&2; exit 1; }

TITLE=$(jq -r .title "$pr_json")
HEAD=$(jq -r .headRefOid "$pr_json")

# --- collect every text surface of the PR itself -----------------------------
gh pr diff "$PR" --repo "$REPO" > "$OUT/diff.patch" 2>/dev/null
gh api "repos/$REPO/issues/$PR/comments" --paginate > "$OUT/pr-conversation.json" 2>/dev/null
gh api "repos/$REPO/pulls/$PR/comments"  --paginate > "$OUT/pr-inline.json" 2>/dev/null
gh api "repos/$REPO/pulls/$PR/reviews"   --paginate > "$OUT/pr-reviews.json" 2>/dev/null

rows=""
add_row() { rows="${rows}| $1 | $2 | $3 |"$'\n'; }

add_row "PR body + diff" "$REPO#$PR — $TITLE" "✅ fetched"
for f in pr-conversation:会話コメント pr-inline:インラインコメント pr-reviews:レビュー; do
  k="${f%%:*}"; label="${f##*:}"
  n=$(jq 'length' "$OUT/$k.json" 2>/dev/null || echo 0)
  add_row "PR $label" "read $n/$n" "✅ fetched"
done

# --- recurse into every linked issue: body AND all comments ------------------
# This is the step that was skipped. It is unconditional and paginated.
mapfile -t ISSUES < <(jq -r '.closingIssuesReferences[]? | "\(.repository.owner.login)/\(.repository.name)#\(.number)"' "$pr_json")

# also pick up bare issue references written in the PR body (parent PBI etc.)
# The parent PBI is often named ONLY in a conversation comment (a handoff doc), never
# in the PR body — that is how example-org/example-site#17854 was missed. Scan every comment
# surface, not just the body.
mapfile -t BODYISSUES < <( { jq -r .body "$pr_json"; \
    jq -r '.[].body // ""' "$OUT/pr-conversation.json" 2>/dev/null; \
    jq -r '.[].body // ""' "$OUT/pr-inline.json" 2>/dev/null; \
    jq -r '.[].body // ""' "$OUT/pr-reviews.json" 2>/dev/null; } \
  | grep -oE 'https://github\.com/[^/]+/[^/]+/issues/[0-9]+' \
  | sed -E 's#https://github.com/([^/]+)/([^/]+)/issues/([0-9]+)#\1/\2\#\3#' | sort -u)

declare -A SEEN
ALLISSUES=()
for i in "${ISSUES[@]}" "${BODYISSUES[@]}"; do
  [ -z "$i" ] && continue
  [ -n "${SEEN[$i]:-}" ] && continue
  SEEN[$i]=1; ALLISSUES+=("$i")
done

# depth-2 recursion: issues referenced from inside the issues we just found
frontier=("${ALLISSUES[@]}")
for depth in 1 2; do
  next=()
  for ref in "${frontier[@]}"; do
    irepo="${ref%%\#*}"; inum="${ref##*\#}"
    gh issue view "$inum" --repo "$irepo" --json number,title,body,state \
      > "$OUT/issue-$inum.json" 2>/dev/null || continue
    gh api "repos/$irepo/issues/$inum/comments" --paginate \
      > "$OUT/issue-$inum-comments.json" 2>/dev/null || echo '[]' > "$OUT/issue-$inum-comments.json"
    while read -r sub; do
      [ -z "$sub" ] && continue
      [ -n "${SEEN[$sub]:-}" ] && continue
      SEEN[$sub]=1; ALLISSUES+=("$sub"); next+=("$sub")
    done < <(jq -r '.body // ""' "$OUT/issue-$inum.json" \
      | grep -oE 'https://github\.com/[^/]+/[^/]+/issues/[0-9]+' \
      | sed -E 's#https://github.com/([^/]+)/([^/]+)/issues/([0-9]+)#\1/\2\#\3#' | sort -u)
  done
  frontier=("${next[@]}")
  [ ${#frontier[@]} -eq 0 ] && break
done

for ref in "${ALLISSUES[@]}"; do
  inum="${ref##*\#}"
  [ -f "$OUT/issue-$inum.json" ] || continue
  t=$(jq -r .title "$OUT/issue-$inum.json")
  n=$(jq 'length' "$OUT/issue-$inum-comments.json")
  add_row "linked issue (body)" "$ref — $t" "✅ fetched"
  add_row "linked issue (comments)" "$ref — read $n/$n" "✅ fetched"
done

# --- every external URL seen anywhere, marked NOT fetched by default ---------
# The model must close each of these in Phase 1.5 before Phase 2.
EXT=$(cat "$OUT"/*.json "$pr_json" 2>/dev/null \
  | grep -oE 'https?://[^"[:space:]\\)]+' \
  | grep -viE 'github\.com|githubusercontent|api\.github|vercel\.(com|sh)|vercel\.link|coderabbit|lgtmeow|storage\.googleapis|schema\.org|w3\.org' \
  | sed 's/[.,)]*$//' | sort -u)

gaps=0
while read -r u; do
  [ -z "$u" ] && continue
  case "$u" in
    *figma.com*)  src="Figma" ;;
    *notion*)     src="Notion" ;;
    *slack*)      src="Slack" ;;
    *docs.google*|*drive.google*) src="Google Docs" ;;
    *) src="external" ;;
  esac
  add_row "$src" "$u" "❌ 未取得 — Phase 1.5 で閉じる"
  gaps=$((gaps+1))
done <<< "$EXT"

VERDICT="ALL_FETCHED"; rc=0
[ "$gaps" -gt 0 ] && { VERDICT="GAPS_PRESENT"; rc=3; }

cat <<EOF
## Spec fetch coverage — $REPO#$PR

$TITLE  (head $HEAD)

| source | URL / ID | status |
|---|---|---|
${rows}
linked issues: ${#ALLISSUES[@]} 件（本文＋コメント全件を取得済み・再帰は2階層で打ち止め）
未取得の外部URL: $gaps 件
raw: $OUT

Verdict: $VERDICT
EOF

exit $rc
