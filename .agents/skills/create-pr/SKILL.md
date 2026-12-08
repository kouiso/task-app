---
name: create-pr
description: 今のブランチから PR を作る・PR 本文を書く・PR を Ready にする時に使う。PR テンプレの全見出しを順に埋め、実際に動かした証跡を貼り、手元で検査を通してから出す。「PR を作って」「PR 出して」「本文を書いて」と言われた時に読む。マージはしない。
---

# create-pr

今のブランチから `main` 向けの PR を作る。マージはしない。

## 手順

1. **対象を固定する**: `gh` には `-R kouiso/task-app` を必ず付ける。ブランチ名が `main` なら止める。
2. **最新化する**: `git fetch origin --prune`。`git rev-list --count HEAD..origin/main` が 0 でなければ `origin/main` を `git merge` で取り込む。rebase と force push はしない。証跡は取り込んだ後のコードで撮る。上流が遅れていれば上流も取り込む。
3. **材料を集める**（並列でよい）: `git log origin/main..HEAD --oneline`、`git diff origin/main..HEAD --stat`、`.github/pull_request_template.md`。
4. **Issue と繋ぐ**: 番号はブランチ名の `#<番号>` と依頼元から取る。SBI の最後の PR だけ `Closes #<SBI>`。途中の PR と PBI は `Refs #<番号>`。何も閉じない PR は `No-Close: 理由` と書き、`Refs #<番号>` を添える。番号が決まらなければ空の `Closes #` のまま出さず、依頼者に聞く。
5. **本文を書く**: テンプレの見出しを全部、順番どおりに使う。勝手な見出しを足さない。書くことが無い見出しは消さず「なし」と書く。各見出しの下のコメントが求める物だけを書く。結論を先に、1 行に 1 つ。見える本文は 700 字以内に収め、詳細は `<details>` に入れる。
6. **証跡を貼る**: 実際に動かした手順・結果・出力（コマンドの出力・スクショ・動画）を貼る。見た目や出力が変わる変更は Before と After を並べる。動かしていない物を「確認済み」と書かない。動かせなかった物は理由と回収先を書く。動かせなかった物は、理由と回収する Issue を本文に書く。
7. **手元で検査する**: `npm run lint:ci`・`npm run type-check`・`npm test`（教材に触れた時は `scripts/curriculum-qa/check_quality.sh` も） を PR の head で回し、数字を本文に書く。失敗したまま出さない。変えた経路のテストを足した・直したかを確かめる。
8. **出す**: 要るなら push する（force push はしない）。題は Conventional Commits の頭と日本語の要約（`fix(console): 〜を直す`）。本文は作業ツリーの外の一時ファイルに書き、`--body-file` で渡す。`gh pr create --draft -R kouiso/task-app --base main --title "..." --body-file <ファイル>`。
9. **Ready にする前**: テンプレのチェック欄は、やった物にだけ印を付ける。全部済んでから `gh pr ready <番号> -R kouiso/task-app`。
10. **返す物**: PR の URL と、繋いだ Issue（一言の説明つき）。
