# issue 791 実行計画

## 完了条件

- `.github/instructions/` の写しがなく、同じ文面が 2 か所にない。
- `AGENTS.md`、`CLAUDE.md`、`.claude/rules/`、skill の中で `.github/instructions` と Copilot を指す参照が 0 件になる。
- Copilot 側だけにあった決まりの存続先を `design.md` の対応表で確認できる。
- `make zip-export` と `bash scripts/curriculum-qa/check_quality.sh material/30days-curriculum/` の結果が変更前と同じである。

## 手順

1. `main` から `devin/1796708000-791-copilot-cleanup` を切る。
2. 退行防止テスト `.github/ci/no-copilot-artifacts.test.mjs` を先に追加し、未実装で落ちることを確かめる。
3. `.claude/skills/` の実ファイルを `.agents/skills/` へ移し、`.claude/skills/` を symlink へ変える。
4. Copilot 用の生成物と配布元を削除する。
5. 参照、CI、命名規約、vendor 検査、ZIP 除外を `.agents/skills/` に合わせる。
6. grep、CI テスト、命名規約、ZIP、教材検査を実行する。
7. PR を作り、クラウド CI と Devin Review を通してマージする。

## 検証

- 退行防止テスト: `node --test .github/ci/no-copilot-artifacts.test.mjs`
- CI テスト: `node --test .github/ci/*.test.mjs`
- 命名規約: `bash scripts/check-naming-convention.sh`
- 参照 grep: `grep -RInE 'Copilot|copilot|\.github/instructions' AGENTS.md CLAUDE.md .claude/rules .agents/skills`
- 販売 ZIP: `make zip-export` と ZIP 内一覧の比較
- 教材検査: `bash scripts/curriculum-qa/check_quality.sh material/30days-curriculum/` の変更前後比較
