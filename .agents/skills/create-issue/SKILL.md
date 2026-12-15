---
name: create-issue
description: GitHub の Issue（バグ報告・機能要望・作業依頼・PBI・SBI）を起票する・下書きする時に使う。起票の前に同じ件を探し、Issue Form を読んでその通りに書き、親に繋ぎ、起票後に読み直す。「issue を作って」「起票して」「チケットにして」「課題を切って」と言われた時にも使う。
---

# create-issue

`kouiso/task-app` の Issue を起票する。起票は依頼された物だけ。

## 手順

1. **対象を固定する**: `gh api` 以外の `gh` には `-R kouiso/task-app` を必ず付ける。`gh api` は `-R` を受け付けないので、エンドポイントの `repos/kouiso/task-app/...` でリポジトリを指す。
2. **小さく分ける**: 1 つの Issue は、独立して届けられる最小の変更にする。独立した依頼が混ざっていれば分けて起票する。計画する人は PBI だけを立て、分け方の案は PBI の `(How To ?) やり方の指定があるか？` の欄に書く。SBI は実装する人が、その PBI に手を付ける時に立てる（2026-12-14）。
3. **同じ件を探す**: 起票の前に `gh issue list -R kouiso/task-app --state all --search "<語>"` と関連する PR を探す。既存があれば新しく作らず、既存を指すか、そこにコメントする。同じ件の閉じた issue は使い回さない。別件に使い回せる閉じた issue だけを `--state closed` で探し、候補は次の条件を全部満たす物にする。1つでも確かめられない時は使い回さない（2026-12-14）。
   - bot が立てた issue ではない。
   - `gh api repos/<owner>/<repo>/issues/<番号> --jq .state_reason` が `not_planned` で、完了した作業の記録ではない。
   - `gh api graphql -f query='{repository(owner:"<owner>",name:"<repo>"){issue(number:<番号>){lastEditedAt}}}'` の `lastEditedAt` が null で、立てた時の本文が一度も書き換えられていない。
   - `gh api --paginate repos/<owner>/<repo>/issues/<番号>/timeline` を全ページ読み、コメント・参照（cross-referenced・referenced・connected）・`reopened`・`renamed`・子（sub_issue_added）が1件も無い。親（parent_issue_added）は手順6で付け替えるので跡に数えない。
   - 番号の引用はリポジトリの最新 main だけを対象にし、コミットメッセージと外部サービスまでは確かめない。
   - `git fetch origin main` の後に `git grep -nIE "(#<番号>([^0-9]|$)|issues/<番号>([^0-9]|$))" origin/main` が 0 件で、最新の main のファイルにも番号が出てこない。
   - `gh api repos/<owner>/<repo>/issues/<番号> --jq '{parent:.parent_issue_url,blocked_by:.issue_dependencies_summary.blocked_by,blocking:.issue_dependencies_summary.blocking,total_blocked_by:.issue_dependencies_summary.total_blocked_by,total_blocking:.issue_dependencies_summary.total_blocking}'` を読み、使い回す先が PBI なら `parent` が null である。SBI なら親があってもよく、手順6で付け替える。
   - 同じ出力で `blocked_by`・`blocking`・`total_blocked_by`・`total_blocking` が全部 0 である。
   - 書き換える直前に `gh api repos/<owner>/<repo>/issues/<番号> --jq '{state:.state,updated_at:.updated_at}'` を読み、探した時から状態が変わっていない。
4. **Form を読む**: `.github/ISSUE_TEMPLATE/` に `bugfix.yml`・`feature.yml`・`sbi.yml` がある。起票先の Form を全部読み、聞く項目を漏らさない。見出しは本文チェックの5つ（背景・今どこまで・次にやること・誰の判断待ち・完了条件）にそろえ、Form が聞く内容をその中へ収める。書くことが無い欄は「なし」と書く。
5. **本文を書く**: 結論を先に、1 行に 1 つ。事実と推測を分ける。バグは再現手順・現状・期待を書く。既存の画面や流れを変える Issue は Before と After を並べる。完了の定義・受け入れ基準は、あとで動かして確かめられる形で書く。動かしていない物を「確認済み」と書かない。
6. **親に繋ぐ**: 階層は PBI → SBI。SBI は新しく作る時は `gh issue create --parent <PBI の番号>` で sub-issue として繋ぐ。使い回す時は新しく作らず、`gh api -X POST repos/<owner>/<repo>/issues/<親の番号>/sub_issues -F sub_issue_id=<id> -F replace_parent=true` で親を付け替える（元の親が付いていても、この1回で新しい親に替わる。id は番号ではなく `gh api repos/<owner>/<repo>/issues/<番号> --jq .id` の値）。親が分からなければ依頼者に聞く。SBI を閉じた人（その SBI を閉じる PR をマージした人も含む。自動マージならマージを頼んだ人、分からなければ PR を出した人）は、PBI の分け方の案を最後まで終え、兄弟の SBI が全部閉じていれば、親の PBI が本質的に完了していることを確かめてから、手で閉じる。自動の仕組みにはしない（2026-12-14）。
7. **起票する**: 使い回す候補がある時は、新しく作らず、題・本文・state を1回の `gh api -X PATCH repos/<owner>/<repo>/issues/<番号> -f title="<題>" -F body=@<ファイル> -f state=open` で書き換えて開け直す。GitHub API には compare-and-swap が無いので、直前確認から PATCH までを続けて行う。Form に合うラベル・type・担当者・マイルストーンと、Project の Status も新しく作る時と同じ値へ直す。書き換え後に読み返し、自分の題と本文が残っていない時は使わず新しく作る。親があれば手順6の形で親子を付ける。候補が無い時だけ、本文を一時ファイルに書き、`gh issue create -R kouiso/task-app --title ... --body-file <ファイル>` で新しく作る。ファイルは作業ツリーの外に置く。
8. **読み直す**: `gh issue view <番号> -R kouiso/task-app` で本文・ラベル・親子を読み直し、依頼と食い違う所を直す。URL を返す。

公開リポジトリなので、秘密の値・個人のメールアドレス・有料で売る教材の中身を本文に書かない。教材（`material/`）を変える Issue は、完了の定義に「教材どおりに写経して動く」を書く。
