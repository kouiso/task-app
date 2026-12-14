---
name: create-issue
description: GitHub の Issue（バグ報告・機能要望・作業依頼・PBI・SBI）を起票する・下書きする時に使う。起票の前に同じ件を探し、Issue Form を読んでその通りに書き、親に繋ぎ、起票後に読み直す。「issue を作って」「起票して」「チケットにして」「課題を切って」と言われた時にも使う。
---

# create-issue

`kouiso/task-app` の Issue を起票する。起票は依頼された物だけ。

## 手順

1. **対象を固定する**: `gh api` 以外の `gh` には `-R kouiso/task-app` を必ず付ける。`gh api` は `-R` を受け付けないので、エンドポイントの `repos/kouiso/task-app/...` でリポジトリを指す。
2. **小さく分ける**: 1 つの Issue は、独立して届けられる最小の変更にする。独立した依頼が混ざっていれば分けて起票する。計画する人は PBI だけを立て、分け方の案は PBI の本文に書く。SBI は実装する人が、その PBI に手を付ける時に立てる（2026-12-14）。
3. **同じ件を探す**: 起票の前に `gh issue list -R kouiso/task-app --state all --search "<語>"` と関連する PR を探す。既存があれば新しく作らず、既存を指すか、そこにコメントする。開いている既存が無ければ、使い回せる閉じた issue を `--state closed` で探して候補にする（書き直すのは手順7で、新しく作る代わりに行う）。使い回してよいのは、書き換えても、何がなぜ起きたかの跡が何も失われない閉じた issue だけ。まず、作業が行われないまま閉じた物（`gh api repos/<owner>/<repo>/issues/<番号> --jq .state_reason` が `not_planned`）に絞る。`completed` で閉じた issue は、やった事の記録なので使い回さない。そのうえで、閉じた後にその issue の上で作業・判断・議論（コメント）がされておらず、ほかの issue や PR からも参照されていない物を指す。立てた時の本文は書き換えてよいが、立てた後に一度でも本文が書き換えられていれば跡に数える（確かめ方は `gh api graphql -f query='{repository(owner:"<owner>",name:"<repo>"){issue(number:<番号>){lastEditedAt}}}'` が null であること。確かめられない時は使い回さない）。跡が1つでもあれば記録なので書き換えない。確かめ方は、`gh api --paginate repos/<owner>/<repo>/issues/<番号>/timeline`（全ページを読む。読み切れない時は使い回さない） にコメント・参照（cross-referenced・referenced・connected）が1件も無く、子（sub_issue_added）も無く、リポジトリのファイルにも番号が出てこない（`git grep -n -e "#<番号>" -e "issues/<番号>"` が0件の）こと。親が付いていること（parent_issue_added）は跡に数えない。親は手順6で付け替える。bot が立てた issue は使い回さない。該当が1件も無ければ新しい番号を取る（2026-12-14）。
4. **Form を読む**: `.github/ISSUE_TEMPLATE/` に `bugfix.yml`・`feature.yml`・`sbi.yml` がある。 起票先の Form を全部読み、見出しをそのまま使う。Form が聞く物だけを書き、勝手な見出しを足さない。書くことが無い欄は「なし」と書く。
5. **本文を書く**: 結論を先に、1 行に 1 つ。事実と推測を分ける。バグは再現手順・現状・期待を書く。既存の画面や流れを変える Issue は Before と After を並べる。完了の定義・受け入れ基準は、あとで動かして確かめられる形で書く。動かしていない物を「確認済み」と書かない。
6. **親に繋ぐ**: 階層は PBI → SBI。SBI は 新しく作る時は `gh issue create --parent <PBI の番号>` で sub-issue として繋ぐ。使い回す時は新しく作らず、`gh api -X POST repos/<owner>/<repo>/issues/<親の番号>/sub_issues -F sub_issue_id=<id> -F replace_parent=true` で付け替える（元の親が付いていても、この1回で新しい親に替わる。id は番号ではなく `gh api repos/<owner>/<repo>/issues/<番号> --jq .id` の値）。親が分からなければ依頼者に聞く。SBI を閉じた人（その SBI を閉じる PR をマージした人も含む）は、兄弟の SBI が全部閉じていれば、親の PBI が本質的に完了していることを確かめてから、手で閉じる。自動の仕組みにはしない（2026-12-14）。
7. **起票する**: 3 で使い回す候補があれば、新しく作らずその issue の題と本文を書き直し、親子を付け直して開け直す。候補が無い時だけ、本文を一時ファイルに書き、`gh issue create -R kouiso/task-app --title ... --body-file <ファイル>` で新しく作る。ファイルは作業ツリーの外に置く。
8. **読み直す**: `gh issue view <番号> -R kouiso/task-app` で本文・ラベル・親子を読み直し、依頼と食い違う所を直す。URL を返す。

公開リポジトリなので、秘密の値・個人のメールアドレス・有料で売る教材の中身を本文に書かない。教材（`material/`）を変える Issue は、完了の定義に「教材どおりに写経して動く」を書く。

