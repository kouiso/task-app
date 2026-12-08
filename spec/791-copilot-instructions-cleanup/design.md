# issue 791 設計: Copilot 用の写しを `.agents` と `.claude` へ寄せる

## 目的

GitHub Copilot 専用の指示配布をやめる。skill の正本を `.agents/skills/` に置き、Claude Code からは `.claude/skills/` の symlink で同じ内容を読む形にする。同じ文面を 2 か所に置かない。

## 現状の問題

- `.github/copilot-instructions.md` は `AGENTS.md` の写しだった。
- `.github/skills/` は Copilot 専用の skill だった。
- `prompt/instructions/` の一部は `.claude/skills/rule-*` へ移行済みだったが、原本と写しが残っていた。
- `.claude/skills/` に正本があり、他の agent から参照しにくかった。

## 設計

1. `.claude/skills/` の実ファイルを `.agents/skills/` へ移す。
2. `.claude/skills/<名前>` は `../../.agents/skills/<名前>` への symlink にする。
3. `.github/copilot-instructions.md`、`.github/skills/`、`prompt/instructions/`、Copilot 前提の `prompt/prompt.md` を削除する。
4. `scripts/sync-ai-rules.sh` から Copilot 用の生成を外す。
5. 販売 ZIP は `.agents/` を除外し、教材へ agent 設定を混ぜない。
6. 退行防止として `.github/ci/no-copilot-artifacts.test.mjs` を追加する。

## Copilot 側だけにあった決まりの対応表

`.github/instructions/` の entries は `prompt/instructions/` への symlink だった。`persona.instructions.md` だけは symlink の参照先が無かった。

| 削除するファイル | 残る正本 | 判定 |
|---|---|---|
| `prompt/instructions/code-review.instructions.md` | `.agents/skills/rule-code-review/SKILL.md` | 移行済みの内容を正本化した |
| `prompt/instructions/performance.instructions.md` | `.agents/skills/rule-performance/SKILL.md` | 移行済みの内容を正本化した |
| `prompt/instructions/prisma.instructions.md` | `.agents/skills/rule-prisma/SKILL.md` | 移行済みの内容を正本化した |
| `prompt/instructions/prohibitions.instructions.md` | `.agents/skills/rule-prohibitions/SKILL.md` | 移行済みの内容を正本化した |
| `prompt/instructions/quality.instructions.md` | `.agents/skills/rule-quality/SKILL.md` | 移行済みの内容を正本化した |
| `prompt/instructions/testing.instructions.md` | `.agents/skills/rule-quality/SKILL.md` | 移行済みの内容を正本化した |
| `prompt/instructions/typescript.instructions.md` | `.agents/skills/rule-typescript/SKILL.md` | 移行済みの内容を正本化した |
| `prompt/instructions/curriculum-quality-gate.instructions.md` | `.agents/skills/material-writing/SKILL.md`、`AGENTS.md` の教材規約、`scripts/curriculum-qa/check_quality.sh` と同ディレクトリの検査 | 文章ゲートは material-writing、表・図・コード完全性の合否は実行可能な検査へ統合済み |
| `prompt/instructions/no-obvious-comments.md` | `.agents/skills/coding-standards/SKILL.md` と `.agents/skills/rule-quality/SKILL.md` | Why コメントだけ許可する規約に加え、許可する例外と自己チェックを rule-quality へ移した |
| `prompt/instructions/python.instructions.md` | `.agents/skills/python-patterns/SKILL.md` と `.agents/skills/python-testing/SKILL.md` | 型ヒント、例外、logger、context manager、pytest、カバレッジの規約が残っている。Pydantic 推奨と edu-creator の logger 設定は旧 edu-creator 向けなので task-app 側へは写さない |
| `prompt/instructions/ecc-common-coding-style.md` | `.agents/skills/coding-standards/SKILL.md` | immutability、error handling、input validation が残っている |
| `prompt/instructions/ecc-common-patterns.md` | `.agents/skills/backend-patterns/SKILL.md` と `.agents/skills/coding-standards/SKILL.md` | repository pattern と API response format が残っている |
| `prompt/instructions/ecc-common-performance.md` | `.agents/skills/rule-performance/SKILL.md` | context window と model selection の規約が残っている |
| `prompt/instructions/ecc-common-security.md` | `.agents/skills/security-review/SKILL.md` | secrets、SQL injection、XSS、CSRF、rate limiting が残っている |
| `prompt/instructions/ecc-common-testing.md` | `.agents/skills/tdd-workflow/SKILL.md` と `.agents/skills/rule-quality/SKILL.md` | TDD と 80% カバレッジが残っている |
| `prompt/instructions/ecc-ts-coding-style.md` | `.agents/skills/rule-typescript/SKILL.md` と `.agents/skills/coding-standards/SKILL.md` | TypeScript の型付けと `any` 禁止が残っている |
| `prompt/instructions/ecc-ts-patterns.md` | `.agents/skills/backend-patterns/SKILL.md` と `.agents/skills/frontend-patterns/SKILL.md` | API response、repository、custom hook の pattern が残っている |
| `prompt/instructions/ecc-ts-security.md` | `.agents/skills/security-review/SKILL.md` | TypeScript での secret 管理が残っている |
| `prompt/instructions/ecc-ts-testing.md` | `.agents/skills/tdd-workflow/SKILL.md` と `.agents/skills/e2e-testing/SKILL.md` | Playwright E2E が残っている |
| `.github/instructions/persona.instructions.md` | `.claude/rules/persona.md` | symlink の参照先が無い壊れた写しで、口調の正本は Claude 専用 rules に残っている |
| `prompt/instructions/edu-creator.instructions.md` | edu-creator 本体の `AGENTS.md` | task-app 側の文書は CrewAI 前提の旧ルールで、edu-creator 本体が新実装と legacy を区別する正本を持つ。衝突する写しは残さない |

## 判断理由

`edu-creator.instructions.md` だけは写しを残さない。内容は `main.py` と CrewAI を中心にした旧版の説明で、edu-creator 本体の `AGENTS.md` が示す「新しい実装は `educreator/`、旧版は `legacy/`」という現在の構造とずれる。古い写しを `.agents` へ移すと、現行の正本と競合する別の正本を新しく作ることになるから。

## 非目標

- Claude 専用の hook と `.claude/rules/` は残す。
- `prompt/agents/` と `prompt/templates/` は教材生成で使うので残す。
- Gemini 用 bridge の扱いは変えない。
