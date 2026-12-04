---
name: create-issue
description: GitHub の Issue（バグ報告・機能要望・作業依頼・PBI・SBI）を起票する・下書きする時に使う。起票の前に同じ件を探し、Issue Form を読んでその通りに書き、親に繋ぎ、起票後に読み直す。「issue を作って」「起票して」「チケットにして」「課題を切って」と言われた時にも使う。
---

# create-issue

`kouiso/task-app` の Issue を起票する。起票は依頼された物だけ。

## 手順

1. **対象を固定する**: `gh` には `-R kouiso/task-app` を必ず付ける。
2. **小さく分ける**: 1 つの Issue は、独立して届けられる最小の変更にする。独立した依頼が混ざっていれば分けて起票する。
3. **同じ件を探す**: 起票の前に `gh issue list -R kouiso/task-app --state all --search "<語>"` と関連する PR を探す。既存があれば新しく作らず、既存を指すか、そこにコメントする。
4. **Form を読む**: `.github/ISSUE_TEMPLATE/` に `bugfix.yml`・`feature.yml`・`sbi.yml` がある。 起票先の Form を全部読み、見出しをそのまま使う。Form が聞く物だけを書き、勝手な見出しを足さない。書くことが無い欄は「なし」と書く。
5. **本文を書く**: 結論を先に、1 行に 1 つ。事実と推測を分ける。バグは再現手順・現状・期待を書く。既存の画面や流れを変える Issue は Before と After を並べる。完了の定義・受け入れ基準は、あとで動かして確かめられる形で書く。動かしていない物を「確認済み」と書かない。
6. **親に繋ぐ**: 階層は PBI → SBI。SBI は `gh issue create --parent <PBI の番号>` で sub-issue として繋ぐ。親が分からなければ依頼者に聞く。
7. **起票する**: 本文は一時ファイルに書き、`gh issue create -R kouiso/task-app --title ... --body-file <ファイル>` で渡す。ファイルは作業ツリーの外に置く。
8. **読み直す**: `gh issue view <番号> -R kouiso/task-app` で本文・ラベル・親子を読み直し、依頼と食い違う所を直す。URL を返す。

公開リポジトリなので、秘密の値・個人のメールアドレス・有料で売る教材の中身を本文に書かない。教材（`material/`）を変える Issue は、完了の定義に「教材どおりに写経して動く」を書く。

