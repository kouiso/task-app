---
name: pr-solve
description: 自分の PR に付いたレビューコメントに対応する。コメントを集めて表にし、直す物を決めて直し、コメントへ反応と返信を付ける。「レビュー対応して」「指摘を直して」「コメントに返信して」と言われた時に使う。
---

# pr-solve

今のブランチの PR に付いたレビューコメントを集め、決めた物を 1 コミットで直す。

1. **PR を特定する**: `gh pr view --json number,url -R kouiso/task-app`。PR が無ければ止まる。
2. **コメントを集める**: インライン（`gh api repos/kouiso/task-app/pulls/<番号>/comments`、各 `id` を控える）と PR 全体のコメント（`gh pr view <番号> --comments`）。bot の状態通知と CI の結果は除く。ファイルごとにまとめる。
3. **表にして見せる**: 全コメントを `# / 優先度（must・want）/ file:line / 要約 / 対応（Fix・Skip・確認）` の表で出す。どれを直すかを依頼者に決めてもらう。
4. **直す**: 決まった物だけ。ファイルを読んでから編集し、変えた経路のテストも足す・直す。最後に `npm run lint:ci`・`npm run type-check`・`npm test`（教材に触れた時は `scripts/curriculum-qa/check_quality.sh` も） を回す。
5. **反応と返信**: 直した物にも見送った物にも 👍 を付ける（`pulls/comments/<id>/reactions -f content='+1'`）。見送った物は理由を返信する（`pulls/comments/<id>/replies -f body=...`）。PR 全体のコメントは `issues/comments/<id>/reactions`。他人のコメントへの返信は、依頼者の名義で書き込む前に文面を見せる。
6. **コミット**: 変更をまとめて 1 コミット。メッセージは `fix: レビュー指摘への対応 — <要約>`。push は依頼者の承認の後。force push はしない。
