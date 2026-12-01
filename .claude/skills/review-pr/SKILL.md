---
name: review-pr
description: PR をレビューする時に使う。引数なしは READ-ONLY（GitHub へ書かず HTML の帳票まで）、`pending <PR>` は下書き（pending review）まで投稿する。
argument-hint: "[pending] <PR番号またはURL>"
---

# /review-pr — PR review

このファイルが `/review-pr` の唯一の正本。`review-pending.md` は 2026-07-30 に吸収して廃止した。

## モード判定（他の何よりも先に決める）

引数に `pending` があるかどうかだけで決まる。判定を後回しにせず、最初の応答を書く前に確定する。

| 呼び方 | モード | GitHub への書き込み |
|---|---|---|
| `/review-pr <PR>` / 引数なし | **READ-ONLY** | **一切せん** |
| `/review-pr pending <PR>` | **PENDING** | 下書き（pending review）まで投稿する |

### READ-ONLY モード（`pending` が無い時）

Phase 0.5 から Phase 3 までを走り、Step build-v の HTML 帳票を出して**そこで止まる**。
成果物は帳票と、kouiso への説明だけ。Phase 4 以降へ進まん。

**このモードで禁止される操作**（1つでも実行したら違反）:
`addPullRequestReviewThread` / `addPullRequestReview` / `submitPullRequestReview` /
`updatePullRequestReviewComment` / `deletePullRequestReviewComment` /
`POST /repos/*/pulls/*/comments` とその `/replies` / `gh pr review` / `gh pr comment` /
`gh pr merge` / Issue や PR への create・edit・comment。
既存 draft の書換・削除（Phase 3c の実行部）も止める。**計画までは作ってええが、実行はせん。**

終わり方は1行で宣言する。
`READ-ONLY モードなので投稿はせん。投稿するなら /review-pr pending <PR> で呼び直してほしい。`

**帳票を出した後の説明要求も帳票で返す。** 「どういうこと」「もっと詳しく」「なんで」が来たら、
チャットに散文で書かんで build-v の HTML に節を足して出し直す。チャットは結論2行と
ファイルパスだけ。BECAUSE 帳票は読み返せて、チャットの長文は流れて消える。
1つの案件の説明が帳票とチャットに分かれた時点で、どっちが正本か読み手に分からんようになる。

Detection: レビュー所見について3行を超える説明をチャットへ書いた AND 同ターンで帳票を
更新してへん = VIOLATION。

BECAUSE 「レビューして」と「下書きを置いて」は別の依頼で、後者は取り消しに手間がかかる外部書き込み。
引数1語の違いを勝手に埋めるのは、頼まれてへん外部操作を実行することになる。

### PENDING モード（`pending` がある時）

Phase 0.5 → 1 → 1.5 → 2 → 3 → 4 → 5 → 6 を全部走る。Phase 4 の投稿は1件ずつ
kouiso の承認を取ってから。Submit は kouiso がやる（Phase 6）。

### 判定を書き残す

最初の応答に `MODE: READ-ONLY` か `MODE: PENDING` を1行入れる。
書いてへんまま作業を始めるのは違反。どちらで動いとるかが読み手に分からんと、
投稿されるのかされんのかが分からん。

**機械判定は両方向に効く。** 引数のどこかに `pending` の語が在れば PENDING。周りの語からの
意味読み（「pending approve であれば」を状態の説明と読む等）は READ-ONLY へ降格する根拠に
ならん。無断の降格は無断の昇格と同じクラスの誤り — どちらも kouiso の語を自分の読みで
置き換えとる。

例外は1つだけ、機械で判る形にしてある: `pending` が **URL・PR タイトル・引用文の中にしか
出てこん**とき（例 `.../pull/123` の題名が "fix pending refactor"）。それは kouiso が書いた
指示語やないので PENDING にはせず、Phase 1 の前に AskUserQuestion で聞く。判断で降格するな、
聞け。黙って決めて宣言だけするのも禁止。

Detection: 応答に `MODE:` の宣言が無いまま Phase 1 以降へ進んだ = VIOLATION。
Detection: `pending` が引数に在るのに READ-ONLY を宣言した = VIOLATION（無断降格）。
Detection: `pending` が引数に無いのに GitHub への書き込みを実行した = VIOLATION。
Detection: READ-ONLY で終わったのに、呼び直し方の1行を出してへん = VIOLATION。

**宣言したモードは最後まで実行する。** PENDING を宣言したら Phase 4 まで走る。「今回は重複やから
投稿せんでええ」「結論だけで足りる」と**自分で判断して降りるのは、無断降格そのもの**。宣言と実行が
違うなら、violation は宣言の側やのうて実行の側にある。投稿すべきものが本当に無いなら、それは
Phase 3e のカウントが 0 件やと**示してから**言う。示さずに省略するのは、楽な方を選んだだけ。

Detection: `MODE: PENDING` を宣言した AND Phase 3d の件数表を出さずに投稿工程を省略した = VIOLATION。
Detection: 宣言したモードと、実際に走った Phase の範囲が食い違う = VIOLATION。

Origin: 2026-08-10 — example-org/example-web#3193 で `MODE: PENDING` と宣言しながら Phase 1 の途中で
結論だけ出し、最後に「PENDING で呼ばれとるけど下書きは作ってへん（重複になるため）」と自分で
省略を決めた。宣言は厳密側、実行は省力側という都合のええ読み替えやった。

### 配布（このリポジトリに置く）

- 正本はこのリポジトリの `.claude/skills/review-pr/`（または `.agents/skills/review-pr/`）。直す時はこのリポジトリの PR で直す。
- Codex へ渡す時は、このモード判定の節を prompt に**そのまま貼る**（レビューは Devin へ渡さん、kouiso 2026-11-10）。
  Codex は `.claude/skills/` を自動で読まんので、貼らんと READ-ONLY が効かん。
  貼る範囲は「## モード判定」から「### 配布」の直前まで。
- **公開リポジトリの Devin Review**:
  - 対象: 公開かどうかは `gh repo view <owner/repo> --json visibility --jq .visibility` が `PUBLIC` かで決める。公開なら全 PR で Devin Review（devin-ai-integration の bot）を使う。
  - 起動: Devin Review は PR 作成時に自動で走るとは限らない。今の head（`headRefOid`）にレビューが無ければ、PR の作成者か監督が、この skill の外で別の操作として `/devin review` とコメントして起動する。コメントが使えない時は Devin API の pr-reviews へ PR の URL を POST する。この skill を実行している間は、READ-ONLY でも PENDING でも、起動のコメントも API の呼び出しもしない。
  - 書く1行: 今の head で Devin Review が未実施か実行中なら「Devin Review: 今の head <sha> では未実施（または実行中）」と書いて続ける。READ-ONLY は帳票と報告の1行目、PENDING は帳票・Phase 6 の引き継ぎ・報告の1行目に書く。完了済みなら書かない。
  - マージの条件: 公開リポジトリの PR は、今の head で Devin Review が完了していて、その指摘が全部直っているか返信して resolve されていることを、マージの条件にする（kouiso 2026-11-30「公開 PR は Devin Review に全て合格するのを必須要件」）。Devin Review が今の head で未実施・実行中の時はマージしない。
  - 指摘の片付け方: 🚩 は修正を push してから返信して resolve する。🟡 は直すか、明確な理由を返信して resolve する（`rule-code-review` の優先度ルールと同じ）。CodeRabbit が出ている PR は、その指摘も同じく解決する。
  - 位置づけ: レビュー担当は2つの bot の指摘を入力として読み、判断は自分で書く。2つは補助であって、マージ条件のレビューには数えない（kouiso 2026-11-30「公開リポジトリはDevinReviewをガンガン使ってください」「PublicPRはDevinレビューに全て合格するのを必須要件とします。（無料なので）Coderabbitが出ている場合はcoderabbitの指摘も解決が必要です」）。

Origin: 2026-07-30 kouiso 「review-pr なら投稿しない。pending という引数がつくと draft 投稿する
ための今回のフローが走るというのは維持して欲しいです（codex でも cc どのアカウントでも
どの端末でも）」。同日に review-pending.md を review-pr.md へ吸収した際、
吸収先の本文が投稿フローやったため、引数なしでも投稿まで走る状態になっとった。

## 帳票は、レビュー本体と同じか それ以上の労力を割く（2026-08-25 指示）

**指摘を見つける仕事と、それを読める形にする仕事は同じ重さや。** 分からん帳票は、
指摘が当たっとっても価値が0になる（磯貝さんが読み解く時間で相殺される）。
だから帳票には、差分を読むのと同じだけ時間をかける。「あとは書くだけ」と思った時が危ない。

送る前に、この6つを全部満たしとるか自分で確認する。1つでも欠けたら送らん。

| # | 条件 | どこに詳細が在るか |
|---|---|---|
| 1 | 指摘1件ごとに**図**が在る（`viz`/`svg`/`mermaid`/`tl`） | §指摘は図で見せる |
| 2 | 指摘1件ごとに**用語**の行が在る（専門語を1行で開く） | §指摘は図で見せる |
| 3 | 指摘1件ごとに**裏取り**が2種類以上（履歴/全件/代替） | §指摘は裏を取ってから出す |
| 4 | 指摘1件ごとに**判断の主体**が書いてある | §指摘は裏を取ってから出す |
| 5 | 番号・ファイル名に**中身の一句**が添えてある | §指摘は図で見せる |
| 6 | **貼る先が1つなら1ファイル**／手数を数えた | §出す前に、受け取ってからの手数を数える |

1〜4 は `sheet-preflight.py` が機械で止める。5と6は自分で見る。
そして送る前に **Phase 3f の敵対レビュー**を通す（下記）。これを飛ばしたら帳票は完成やない。

## 文句が出たら、その場でこのファイルを直す（/bad を待たへん）

WHEN `/review-pr` が走っとる最中に、磯貝さんが不満を示した — 次の語のどれかが来たら
そう判定する（意味を汲むんやのうて字面で判定する。判定に迷う余地を残さん）:

```
分かりづらい / 分かりずらい / 見づらい / 見ずらい / 読みづらい / 読みにくい
意味がわからん / 意味が分からない / 言ってる意味が / なんで / なんでやねん
めんどくさい / だるい / しんどい / イライラ / 疲れ / 無理
やめて / 止めて / そうじゃない / 違う / ちゃんとして / ポンコツ
😭 / 💦 / 💢 / 😡
```

THEN **同じターンの中で**、`/bad` を打たれるのを待たずに次を全部やる:

1. 今出した成果物を直す（説明を足すんやのうて、形を変える）
2. **このファイル（`.claude/skills/review-pr/SKILL.md`）に節を1つ足す。**
   `WHEN <字面で判定できる条件> THEN <やること>` ／ `Detection:` ／ `Origin: <日付> <磯貝さんの逐語>`
   の3点を必ず含める。逐語は言い換えん
3. このリポジトリの PR で直す（branch を切って commit し、PR を出す）
4. 報告は1行だけ: `同じミスを止める規則を SKILL.md に足した（<sha>）`

BECAUSE `/bad` を打つのは磯貝さんの手間や。打たれた時だけ直る仕組みは、打つ気力が無い時の
不満を全部取り落とす。2026-08-25 の実測で、1日に出た同種の不満8件のうち `/bad` が付いたのは
4件で、付かんかった4件は同じ形で再発した。

**この節を足したこと自体を、次の不満で消さへん。** 節は増える一方でええ。
30節を超えたら、同じクラスの節を統合して数を減らす（削るんやのうて畳む）。

Detection: `/review-pr` の最中に上の語が出た AND 同ターンで `SKILL.md` への commit が無い = VIOLATION。
Detection: 節を足したが `Origin:` に磯貝さんの逐語が無い（要約・言い換え）= VIOLATION。
Detection: 「次のセッションで直す」「後で足す」と書いた = VIOLATION（後回しは修復やない）。

Origin: 2026-08-25 磯貝さん「badとかのスキルが実行されなくても私から文句が来たら同じミスを
しないように常に自動で改善するようにして」「いちいち説明するのめんどくさいから自動でこの
スキルは成長して欲しい」。

## Pre-requisite

Before executing this command, read the following files:

- `prompt/instructions/code-review.md` — core review rules, severity catalog (`[MUST]` / `[SHOULD]` / `[SUGGEST]` / `[Q]` / `[IMO]` / `[NITS]`), and verdict criteria
- `prompt/instructions/code-review-templates.md` — tone templates and comment examples
- `prompt/skills/review-perspectives.md` — review dimensions and "better way" perspectives
- `prompt/skills/github-pending-review.md` — GraphQL API for pending review threads
- `~/.claude/hooks/validate-ghostwrite-tone.sh` — PR comment tone enforcement (rules: Step build-iii below)
- `~/.claude-work/projects/-Users-kouiso-ghq-example-org/memory/MEMORY.md` — kouiso's accumulated review policies (Review draft posting policy / Review comment 文体ルール / Finding 採用基準 / 既存 draft 処理 / Spec Fetch Coverage Report / 取得失敗 trial-and-error / 未解決ブロッカー粘着 / Submit 運用)

## Trigger

User provides a PR URL and requests a review with pending review posting.

## Core Principle: One-Shot Accuracy

**Reviewee burden is the top priority metric.** Every comment posted to GitHub must be accurate, complete, and actionable on first delivery. Post-hoc corrections (update/delete after posting) mean the process failed.

- Comments are "shipped products" — no drafts, no fixes after posting.
- **One PR gets one round of findings.** A finding surfaced in round 2 that was already findable in
  round 1 is a miss, not a bonus. Each extra round costs the reviewee a full fix-push-rereview
  cycle, so the count of rounds is the metric, not the count of findings. Enforcement is the
  round-2 audit in Phase 2e — run it before any post on a PR kouiso has already reviewed.
- Suggestion blocks are verified against actual file content BEFORE presenting to kouiso.
- Kouiso sees exactly what will be posted. Approval = post as-is, zero re-interpretation.
- Catalog tag assignment is AI-mechanical — kouiso does not arbitrate `[MUST]` vs `[SHOULD]` vs `[SUGGEST]` classification.
- PR comment body MUST follow `ja-anti-ai-tone` (no `## [TAG]:` heading, no Kansai dialect in body, no AI-formal phrases).

---

## レビュー基準 — 判断の物差し（旧 skill `code-review-standards` を吸収）

**Confidence**: High

Read the actual diff yourself. Verify every finding against real code. Zero genuine findings is a valid and trustworthy result — never inflate.

### GATE 0 — 仕様の再帰取得（diff を読む前、所見を1件でも書く前）

これは `/review-pr` と打たれた時だけのルールやない。「このPRレビューして」と自然文で
頼まれた時も、`pending` でも、どのアカウント・どの端末でも同じく先に通す。

1. レビューの**最初のコマンド**としてこれを走らせ、stdout をそのまま貼る。表を手で書くのは禁止。
   ```bash
   ${CLAUDE_SKILL_DIR}/assets/spec-fetch-coverage.sh <owner>/<repo> <pr-number>
   ```
   exit 0 = `ALL_FETCHED` / exit 3 = `GAPS_PRESENT`。
2. 再帰の対象は PR本文 / Issue本文 / 全コメント / 紐づく SBI / 親 PBI / 親 Issue /
   CodeRabbit スレッドとその返信、そこに出てくる URL と `repo/path/file.ts:42` 形式の
   パス参照。新しい URL・パスがゼロになるまで、最低2階層。
3. 仕様の正本は **PBI**。しかも PBI の本文やなく**コメント欄**で決まっとることが多い。
   実装者が書いた SBI 本文や PR 本文を仕様として採用したらアカン。
4. `GAPS_PRESENT` のまま subagent レビューへ進むな、投稿もするな。先に取り直す。
5. 免除は `closingIssuesReferences` が空 AND chore-only PR の時だけ。

Detection: このスクリプトの出力より前にレビュー所見を1件でも書いた = VIOLATION。
Detection: coverage の表が出てきたのに、その前にスクリプト実行が無い = VIOLATION。

Origin: 2026-08-10 kouiso 「情報を再帰的に取ってきてからレビューするというルールを
なかなか守ってくれません」。工程は review-pr.md にあったが、スラッシュ起動でしか
読み込まれず、自然文依頼では視界に入っていなかった。hook で注入する案は
「全ターンに税を払う」ため却下し、PRレビューで必ず起動するこの skill に載せた。

### Rules

<rules>
  <rule id="1" priority="P0">
    <trigger>IF outputting any review finding (MUST, SUGGEST, Q, IMO, NITS, or any severity)</trigger>
    <action>THEN execute a diff-reading tool call first: `get_pull_request_files`, `git diff`, or `Read` on changed files. Never output findings without having read the actual changed lines.</action>
    <reason>BECAUSE code review without reading code is theater. 15 findings can collapse to 0 after honest evaluation — reviewer credibility destruction if unverified.</reason>
  </rule>

  <rule id="2" priority="P0">
    <trigger>IF a subagent returns review findings</trigger>
    <action>THEN read the diff yourself and filter every finding against actual code before presenting to the user. Report: "I read the diff and confirmed these N issues:" — never copy-paste the subagent output unfiltered.</action>
    <reason>BECAUSE subagents optimize for "findings produced" not "findings that matter." Pass-through of subagent results without self-verification is intellectual dishonesty.</reason>
  </rule>

  <rule id="3" priority="P0">
    <trigger>IF other reviewers' findings (Devin, CodeRabbit, human) appear in a review context</trigger>
    <action>THEN treat them as supplementary input only. Read the source code yourself. Label other reviewers' findings explicitly: "CodeRabbit指摘の追認: ..." — separate from your own findings. Never present others' work as your review.</action>
    <reason>BECAUSE the user requested YOUR analysis. Summarizing Devin/CodeRabbit and calling it a review is substitution of another's work for your own.</reason>
  </rule>

  <rule id="4" priority="P0">
    <trigger>IF considering including a finding in a review</trigger>
    <action>THEN apply the Honesty Test: "If this were the only comment on the PR, would the author say 'good catch' or 'so what'?" — delete any finding that earns "so what." Zero findings is acceptable and honest.</action>
    <reason>BECAUSE inflated findings destroy reviewer credibility faster than missing a real bug. Padding to appear thorough is a violation of review integrity.</reason>
  </rule>

  <rule id="5" priority="P1">
    <trigger>IF starting a PR review on any example-org repository</trigger>
    <action>THEN read REVIEW.md and AGENTS.md before reading a single line of code: `cat $(git rev-parse --show-toplevel)/REVIEW.md && cat $(git rev-parse --show-toplevel)/AGENTS.md`. Extract instant-reject conditions (e.g., `as` ban, `any` ban, DRY mandatory) before reviewing.</action>
    <reason>BECAUSE project-specific rules override generic review instincts. Past incident: REVIEW.md violations (`as jest.Mock`, inline `typeof` guard, DRY) were missed entirely because REVIEW.md was not read first.</reason>
  </rule>

  <rule id="6" priority="P1">
    <trigger>IF responding to Devin/CodeRabbit/bot review icons</trigger>
    <action>THEN apply priority protocol: 🚩 (P0 Bug) → fix → commit → push → reply → resolve. 🟡 (P1 Warning) → fix OR reply with 3-argument reasoning → resolve. 📝 (P2 Info) → review → fix if quality improves. Never ignore. Never leave unresolved without explanation.</action>
    <reason>BECAUSE unresolved bot comments signal incomplete review cycles. Gate: IF unresolved comments remain → DO NOT report done.</reason>
  </rule>

  <rule id="7" priority="P1">
    <trigger>IF the PR diff is unavailable via `gh pr diff` due to size or API failure</trigger>
    <action>THEN use `git diff base...head` locally or read changed files directly from the filesystem. "Diff unavailable" is never an excuse to skip code reading.</action>
    <reason>BECAUSE unavailable diff via one method does not mean unavailable. Use alternative methods before claiming you cannot review.</reason>
  </rule>

  <rule id="8" priority="P1">
    <trigger>IF review findings reference files outside the PR diff</trigger>
    <action>THEN verify the file exists on the PR's head branch with `git show head-branch:path` before evaluating. If the file does not exist on either branch, the finding is a phantom — mark it invalid.</action>
    <reason>BECAUSE findings against non-existent files waste author time and destroy reviewer credibility. File name match is not file existence confirmation.</reason>
  </rule>
</rules>

### Required Pre-Read Checklist

Execute ALL before writing a single finding:

| # | Source | Method | What to Confirm |
|---|--------|--------|-----------------|
| 1 | PR body | `gh pr view {number}` | Overview, scope, intentional omissions |
| 2 | Author's self-comments | `gh api pulls/{number}/comments --jq 'select(.user.login=="AUTHOR")'` | Design decisions, "not fixing" rationale |
| 3 | Existing review comments + replies | `gh api pulls/{number}/comments` (all) | Already-resolved points, author rebuttals |
| 4 | Related Issue body + all comments | `gh issue view {number} --comments` | Spec, requirements, acceptance criteria |
| 5 | CI state | `gh pr checks {number}` | Must be green before flagging |
| 6 | Full diff | `gh pr diff {number}` or `git diff base...head` | Every changed file, every hunk |

### Severity Tags

| Tag | Criterion | Author Response |
|-----|-----------|-----------------|
| `[MUST]` | Any branch of the MUST tree below | Must fix before merge |
| `[SUGGEST]` | Real but non-blocking; passes the probe gate below | Strong recommendation |
| `[Q]` | Intent unclear, spec clarification needed | Confirm before deciding |
| `[IMO]` | Personal preference, equivalent alternatives | Author decides |
| `[NITS]` | Typo, formatting, trivial style | Fix if convenient |

### Severity Decision Tree (permanent axis — kouiso directive 2026-07-23)

**Step 0 — verify impact FIRST.** Severity comes from the VERIFIED impact of merging
this PR into production today, never from how alarming a finding's description sounds.
Cross-repo + spec cross-check is mandatory before assigning severity — a one-repo
reading gets impact wrong (real case: a "paywall defeated" MUST-tone finding was
cosmetic because the API already blurred server-side). NEVER inherit a bot's
(Devin/CodeRabbit) severity label or alarm language — bot findings are research input;
re-derive severity from verified impact. Bots miscalibrate in BOTH directions:
cosmetic issues written in MUST-tone AND real mischarge bugs tagged medium.

**MUST = any ONE of:**
- a. Money wrong NOW (mischarge, paid-but-not-delivered)
- b. Security / authorization / paywall breach
- c. Core feature broken in production
- d. Old-client breakage or rollout hazard
- e. PR-INTRODUCED structural damage: the NEW code breaks foundational design —
  layering violation, duplicated source of truth, wrong state ownership, objective
  perf anti-pattern on real data paths (N+1 query-in-loop, O(n²) nested loops on
  hot paths — these lose readability AND performance, so they are not taste).
  Pre-existing debt is NEVER MUST: propose separately as follow-up (§2.1).
- f. 画面・API・CLI・CI の設定など動きが変わる PR で、今の版（head）で撮った実機か実行の証拠が PR 本文かコメントに無い。証拠の形は、前後の動きは動画、静止点は注釈つきの画像、CLI・CI はログ。

**SUGGEST gate (kouiso 2026-07-23) — emit ONLY when ALL THREE hold:**
1. Introduced by THIS PR's diff (PR起因) — never pre-existing code
2. FAILURE-SCENARIO MANDATE: you can write ONE concrete sentence of the form
   "when X happens, Y breaks" (e.g. "サーバー側で価格を変えた瞬間、表示は5ptのまま
   別の額が引かれる"). If no such sentence exists, the finding is taste → SILENCE.
   The scenario sentence MUST appear in the comment body. UX-confusion without
   breakage does not qualify.
3. Small enough not to delay the release

The bar is IDENTICAL whether the PR has MUSTs or is clean — no piggyback leniency
(rejected by kouiso 2026-07-23: presence of other findings must never change what
qualifies as a finding).

**Out-of-scope-fix rejection**: even when the PROBLEM is PR-introduced, REJECT the
finding if the correct fix belongs to another responsibility boundary (another repo,
an API schema change, a design requirement the spec itself does not ask for).
Real case: "5pt" copy hardcoded by the PR, but the true fix (server-driven pricing)
is a cross-repo schema design change and the spec fixes the price at 5pt → rejected.
A finding whose fix cannot land in this PR is not a review comment on this PR.

**Pre-existing debt found during review: drop it entirely** — no comment, no issue,
no report section (kouiso 2026-07-23; within PR review this overrides the generic
scope-out-proposal habit). Review attention stays on this PR's diff.

**Author-independent bar**: same criteria whether the author is AI or human — judge
the content, never the author. AI-author nuance: author fatigue is NOT a cost, so
never soften a real finding for AI authors; but the scarce resource becomes review
round-trips and orchestrator attention — hence the piggyback rule in gate 3.

**Preference-level findings** (if-chain vs filter/map taste, naming taste, style with
no runtime or maintenance impact): do not emit at all — as nit-floods erode review
trust and bury the important findings.

**Suggestion-block mandate (kouiso 2026-07-23)**: every finding whose fix is
expressible as concrete replacement lines at the anchored location MUST carry a
GitHub ```suggestion block (anchor the thread across the full multi-line span with
startLine..line when the expression spans lines). Verify referenced fields/symbols
exist at runtime before suggesting (e.g. grep the mapping actually populates the
field). When the fix is NOT expressible (infra/config change, rollout process,
cross-component refactor), state the fix direction in prose and why no suggestion
block is attached.

### Examples

#### Correct

```
"I read the diff and confirmed 2 issues:

[MUST] src/auth/guard.ts:42 — JWT expiry not checked. Token validation passes for expired tokens.
Evidence: Line 42 calls `jwt.decode()` not `jwt.verify()`. Production impact: expired tokens authenticated.

[SUGGEST] src/user/service.ts:88 — N+1 query in loop. Prisma findUnique called per iteration.
Evidence: Line 88 inside forEach. Impact: O(n) DB calls for n users."
```

#### Prohibited

```
# Pass-through (banned)
"CodeRabbit found these 8 issues: [copy-paste of CodeRabbit output]"

# Inflation (banned)
"While not critical, you might consider renaming this variable for clarity."

# No diff read (banned)
"Based on my understanding of the codebase, this PR likely has type safety issues."

# Inflated severity (banned)
[MUST] for a style suggestion that has no runtime impact
```

### Forbidden

| Do NOT | Do Instead |
|--------|-----------|
| Present subagent findings without reading diff | Read diff → filter each finding → report verified subset |
| Include findings you cannot cite a line number for | Remove the finding |
| Use "so what" findings to appear thorough | Delete. 0 findings is trustworthy |
| Resolve review threads without reading the comment body | Read body → evaluate content → decide per-thread |
| Flag project-wide patterns as PR-specific bugs | Search codebase: if pattern appears 5+ times it is convention |
| Say "diff unavailable" and skip review | Use `git diff`, `git show`, or read files directly |

---

### CodeRabbit

CodeRabbit のスレッドに触る前に、必ず skill `coderabbit-review` を読んで従う。手順はあれが唯一の正本。

---

### [review-integrity — Origin Incident + a/b/c Deletion Test]

### Origin Incident (2026-03-27)

PR review delegated to subagent. 15 findings (MUST 8 + SUGGEST 7). After reading the actual code:
- Round 1: All MUSTs eliminated → 5 SUGGESTs remained.
- Round 2: All SUGGESTs eliminated → 0 findings.

Root causes: (1) subagent report accepted without reading diff, (2) "need to find something" bias, (3) verification disguised as "discussion."

### Three-Condition Deletion Test (from review-integrity)

NEVER include a finding WHEN it meets ANY of these three conditions:

(a) The finding has no measurable impact on correctness, security, or maintainability (author response = "so what?").
(b) The same pattern appears unmodified in 3 or more other files in the repo (consistent pattern, not a defect).
(c) The suggestion is a functionally equivalent alternative: not demonstrably safer, faster, or more readable by a concrete criterion.

IF any condition is true THEN delete the finding before output. Zero genuine findings is a valid and trustworthy review result.

**Detection Criterion**: Review finding included in output AND no diff-reading tool call (`get_pull_request_files`, `git diff`, `Read` on changed files) executed before outputting review results = VIOLATION.

---

## Workflow

Phase order: 0.5 → 1 → 1.5 → 2 → 3 → 4 → 5 → 6.

- **Phase 0.5**: Scope confirmation (related-PR detection + Issue status filter)
- **Phase 1**: Gather PR context + Coverage Report
- **Phase 1.5**: External resource fetch gate (self-fetch first, kouiso copy-paste fallback)
- **Phase 2**: Multi-perspective subagent review + Coverage Matrix gate + Codex adversarial cross-review (2d, Claude subagent fallback)
- **Phase 3**: Classification + filtering + summary (3a / 3b / 3b.5 / 3c-existing-draft / 3d / 3e)
- **Phase 4**: Per-finding build + posting (4a comments / 4b LGTM Approve)
- **Phase 5**: Self-review (post-post verification)
- **Phase 6**: Kouiso submits

### Phase 0.5: Scope Confirmation (Mandatory before everything)

For each candidate PR, decide whether it enters the review scope.

#### 0.5a — Issue status filter (memory: レビュー scope 決定)

Before any review work, fetch each PR's linked Issue and exclude PRs that fail any of these:

| Filter | Exclude condition |
| --- | --- |
| PR `isDraft` | true → exclude (WIP) |
| PR `reviewDecision` | `APPROVED` → exclude (already approved) |
| Linked Issue project status | NOT `Code Review` → exclude (not ready) |

Issue status fetch is a 2-step process: PR → linked Issue node ID → Issue's project items.

```bash
# Step 1: get PR metadata + linked Issue node IDs
gh pr view <PR_NUMBER> --repo <OWNER/REPO> --json isDraft,reviewDecision,closingIssuesReferences
# closingIssuesReferences gives Issue numbers; resolve to node IDs:
gh api graphql -f query='{
  repository(owner:"<OWNER>", name:"<REPO>") {
    issue(number: <ISSUE_NUMBER>) { id }
  }
}' --jq '.data.repository.issue.id'

# Step 2: query that Issue's project items for the Status field
gh api graphql -f query='{
  node(id: "<ISSUE_NODE_ID>") {
    ... on Issue {
      projectItems(first: 10) {
        nodes {
          fieldValueByName(name: "Status") {
            ... on ProjectV2ItemFieldSingleSelectValue { name }
          }
        }
      }
    }
  }
}'
```

**Exception**: a related-PR pair (Phase 0.5b) may include a Draft side. Report to kouiso for judgment instead of auto-adding.

#### 0.5b — Related-PR autodetect (cross-repo)

For each surviving candidate PR's author, search all in-scope repos for paired/companion PRs. **NEVER wait for kouiso to ask "are there related PRs?".**

Cache by author to avoid duplicate calls:

```bash
gh pr list --repo example-org/<each_repo> --author <author> --state open --json number,title,headRefName,reviewDecision,updatedAt,isDraft
```

Repos in scope: pull them from the owner, do not hardcode a list.

```bash
gh repo list <owner> --limit 200 --json name,pushedAt
```

Use every repo pushed in the last 90 days. If the query fails, do NOT quietly fall back to a
narrower set — ask kouiso which repos to search.

Classify a found PR as a likely pair if ANY of:

- Branch name match (e.g., `feature/723_welcome-time-sale` across native + api)
- Same issue number `#NNN` in title/body
- Same parent epic via `closingIssuesReferences` chain

**Surface ALL detected pairs to kouiso at scope confirmation** with a table:

```
| candidate PR | detected related PR | pair signal | reviewDecision | isDraft |
```

The pair becomes a single bundle. Merge order decision goes to kouiso (typically backend → frontend, but feature-flag scenarios may invert). If any pair PR is DRAFT / unmerged / has conflict → flag as merge blocker for the bundle.

**Detection criterion (mechanical)**: for a candidate PR's author, `gh pr list --author <X> --state open` was not run against every repo the owner query returned, before scope confirmation → violation.

**Why**: 2026-05-24 incident — native#1494 / #1546 merged but api#1127 / #930 (same author, same branch) ignored. Half-deployment risk.

### Phase 1: Gather PR Context

**Step 0 — run this before anything else. It is the first command of the whole review:**

```bash
${CLAUDE_SKILL_DIR}/assets/spec-fetch-coverage.sh <owner>/<repo> <pr-number>
```

It performs steps 1, 2, 3 and 6 below in one call (metadata, diff, every comment surface, every
linked issue body + all its comments recursed 2 levels) and writes them under the `raw:` directory
it prints. Read them from there; do not re-fetch by hand. Its stdout is the Phase 1b coverage
report. Steps 1-6 below describe what it collects and where — they are not a second pass.

Detection: `gh pr view` / `gh pr diff` was called before this script = VIOLATION (ordering).

Then execute the remaining steps of "事前情報の完全読み込み（Mandatory Pre-Read）" defined in `prompt/instructions/code-review.md`:

1. PR metadata including `headRefOid` (used by Phase 5 push-detection) — already in `raw:/pr.json`:
   ```bash
   gh pr view <PR_NUMBER> --repo <OWNER/REPO> --json title,body,headRefName,baseRefName,headRefOid,changedFiles,additions,deletions,author,closingIssuesReferences,isDraft,reviewDecision
   ```
2. Full diff: `gh pr diff <PR_NUMBER> --repo <OWNER/REPO>`
3. All existing review comments (human + bot + PR author self-comments + kouiso's past drafts):
   ```bash
   gh api repos/<OWNER>/<REPO>/pulls/<PR_NUMBER>/comments
   ```
4. Existing pending review (if kouiso has past drafts on this PR):
   ```bash
   gh api graphql -f query='{ repository(...) { pullRequest(...) { reviews(states:PENDING, last:5) { nodes { id author { login } comments(first:50) { nodes { id path line startLine body } } } } } }'
   ```
5. CodeRabbit and other bot reviews
6. Linked Issue body + comments, parent epic body + comments

#### 1a — Recursive spec fetch (memory: 仕様再帰の対象範囲)

Recurse into spec references until **no new URL or path appears**. Targets:

- URLs in PR body / Issue body / all comment bodies / linked SBI / PBI / parent issue / CodeRabbit threads + replies
- **Path references** in the form `<repo>/<dir>/.../file.ts:42` — fetch the file at the specified line
- Notion long-term plan migration: <Notion の仕様書の URL>

Recurse depth ≥ 2 levels. Stop only when a full pass yields zero new URLs / paths.

取得したものは1行ずつ `~/.claude/state/review-pr/<owner>__<repo>__<num>.fetched` へ append する。
参照側の一覧（PR本文・linked issue から拾った `#N` / Notion / Figma の URL）は同じ場所に
`.refs` として置く。送信前の `sheet-preflight.py --refs ... --fetched ...` がこの差分で落とす。

**Exception**: `closingIssuesReferences` empty AND chore-only PR → recursion exempt.

### 指摘は裏を取ってから出す。判断は自分で決める

Every finding card carries two more rows, and `sheet-preflight.py` refuses to send without them.

- `<dt>裏取り</dt>` — name at least two of: **履歴**（その値を誰がいつ入れたか。`git log -S` で読む）
  / **全件**（同じ書き方がリポジトリに何箇所あるか。N of N で数える）/ **代替**（他の直し方が
  在るか、無いことを確かめたか）。値を読んだだけの指摘は出さん。
- `<dt>判断</dt>` — 書き出しは `自分で決めた: …` か `磯貝さん判断が要る理由: …` のどちらか。
  後者は、自分が何を調べて何が決まらんかったかを書いた時だけ通る。

**時間をかければ決まることは、自分で決めて結論だけ出す。** ワシの1分は依頼者の30分に相当する。
聞く行為そのものが、この輪の中で一番足りてへん資源を使う。だから「AとBどっちにする？」は、
自分の時間を追加で使っても決まらんと分かった後の最後の手段や。

Detection: a finding was delivered AND its 裏取り row names fewer than two kinds = VIOLATION。
Detection: a card handed the decision over AND did not name what was already tried = VIOLATION。

Origin: 2026-08-25 — 1レビューで3件が外れた。ラベルを履歴を読まずに「漏れ」と呼び、
`refetchOnMount` の指摘を全件数えずに捏造し、通信量の筋を取り下げの勢いで一緒に捨てた。
どれも依頼者が1往復使って潰した。「私の1分に対してあなたの30分。私の判断能力思考能力を
それだけ差があっても使うべきでは無い」。

### 時間とキャッシュに触る差分は、待ちより通信が遅い場合を必ず書く

WHEN the diff contains any of `sleep` / `setTimeout` / `invalidateQueries` / `isFetching` /
`loading` / a minimum display duration
THEN the review must state these three, or it is not finished:

1. **待ちが終わった瞬間の画面状態。** ぐるぐるが見えたことは、その後の表示が正しいことを何も
   証明せん。0.4秒の待ちが明けた時点でデータが届いとるかを別に書く。
2. **通信が待ちより遅い場合。** 手元は速いので必ず通る。3G相当に絞って踏む（DevTools の
   throttling で足りる）。踏めん時は「速い経路だけ確認」と書く。速い経路の結果を全体の結論にせん。
3. **`invalidateQueries` だけの箇所は「再取得が終わるまで古い表示」と書く。** invalidate は
   再取得の発火であって完了やない。`setQueryData` で即時に書く手が在るかを併せて見る。

**`invalidateQueries` が在ることを「整合する」の証拠に使わへん。** 整合するかは「いつ」で決まる。

Detection: the diff touched any of the tokens above AND the review did not state the state at the
moment the wait ends = VIOLATION。
Detection: a hypothesis was refuted using the presence of `invalidateQueries` AND the timing was
never measured = VIOLATION。

Origin: 2026-08-25 — 最低表示時間を足した差分を「通信中表示が出る」で合格にした。実際は
`onSuccess` が invalidate だけで、再取得が待ちより遅い回線では、ぐるぐるが消えた直後に未登録
表示へ戻っとった。しかも同じファイルの invalidate 2行を根拠に、自分の仮説を棄却しとった。
別のエンジニアが3G相当で再現させ、`setQueryData` 1行で直した。

### 1件聞かれたら、その集合の全件を出す

WHEN the requester asks about one item — one file, one commit, one finding, one ticket — that
belongs to a set you can enumerate
THEN answer with **every member of that set and its state**, not just the one asked about.

BECAUSE 1件ずつ答えると、残りを引き出す質問が依頼者の側に積まれる。往復1回ごとに、この輪で
一番足りてへん資源が減る。判断の材料を揃えて出すのがワシの仕事で、質問して集めるのは依頼者の
仕事やない。

さらに、**レビュー中に自分が押した差分は台帳にして、聞かれる前に出す。** 対象ブランチごとに
`<commit> <一行説明> / 戻し方: git revert --no-edit <sha>` の形。1件でも黙っとったら、
次にそのファイルを開いた依頼者が「なにこれ」から始めることになる。

Detection: the requester asked about one member of an enumerable set AND the reply did not list the rest = VIOLATION。
Detection: a commit authored during the review sat on the requester's branch AND was not listed before they found it = VIOLATION。

Origin: 2026-08-25 — レビュー中に自分の判断で2本のコミットを依頼者のブランチへ押し、どちらも
申告せんかった。1本目を見つけられて「なにこれ」と聞かれた時も、その1本だけ答えて2本目を
出さんかった。同じ形で、ラベル・指摘・チケットの状態も1件ずつしか出しておらず、
「やっぱり私がちゃんと判断しないとダメだ。判断しやすいように情報を持ってこないのがいけない」
と言われた。

### 指摘は図で見せる。読み手は今日この案件に入った人や

Every finding card carries a figure and a jargon row. `sheet-preflight.py` refuses to send without
both. 文字だけの card は、読み手に文章から絵を組み立てさせとる＝説明が失敗しとる。

- `<pre class="viz">` — 時系列やビフォーアフターを罫線で描く。いちばん軽くて確実
- `<svg>` — 画面の位置関係や重なりを見せる時
- `<pre class="mermaid">` — 分岐や流れが3つ以上ある時。**Artifact で publish すると描画される**
- `<table class="tl">` — 「押した → 0.4秒 → 再取得完了」のような時刻の表

`<dt>用語</dt>` には、その card に出てくる専門語を**1行で開く**。
例: `invalidate = 再取得の号令。データが届くのはその後` / `楽観更新 = 通信の返事を待たずに先に画面を変える`。

**読み手は今日この案件に入ったエンジニア。** ファイル名を出す時は何をする所か1句添える
（`useSwipePostStream.ts`（横スワイプで次の投稿を出す時の一時保管））。番号だけの参照は禁止で、
`#21096`（プレイリストのリクエストを5分キャッシュで削った対応）のように毎回中身を添える。

Detection: a finding card has no `<svg>` / `<pre class="viz">` / `<pre class="mermaid">` / `<table class="tl">` = VIOLATION。
Detection: a card has no `<dt>用語</dt>` row = VIOLATION。
Detection: an issue or PR number appears with no gloss of what it is = VIOLATION。

Origin: 2026-08-25 — 帳票が日本語の文章をHTMLに詰めただけになっとった。
「1個1個の指摘が文字ばっかりで見ずらいしわかりずらい。今じゃただhtml上に文字をいっぱい
書いてるだけだし読みずらいよ」「今日参画してなんもわかってないエンジニアにする説明を徹底して」。

### 帳票は散文で説明せん。節はまず表か図にする

WHEN 帳票の節を書こうとした、または指摘カードの `<dd>` を書こうとした
THEN **先に表か図の形を決めてから書く。** 段落を書いてから「あとで図にする」は無い。

| 書こうとしとるもの | 正しい形 |
|---|---|
| 「なんでこれが0件なのか」「なんで落としたのか」 | 表（見たこと／結果 の2列）。散文の段落にせん |
| 「AとBが争っとる」 | 表（根拠ごとに1行 + ✅/❌ の列）。地の文で経緯を語らん |
| 「何が起きるか」の説明 | `<svg>` の図。時系列なら段の比較（変更前／変更後）を1枚に |
| 台帳・設定・チェックの状態 | 表。1項目1行 |
| 用語・裏取り・履歴 | 1項目1行の箇条。1行は1文で切る |

段落で書いてええのは、折りたたんだ `<details>` の中（zone 5）だけ。

`sheet-preflight.py` の `check_prose_walls` が機械で止める。止まる条件は3つ:
`<div class="note">` のような自由散文ブロックが在る／`<h2>` の節に `<table>`・`<svg>`・`<pre>`
がどれも無い（折りたたみだけの節は除く）／`<p>` か `<dd>` の地の文が 160 字を超えとる。

Detection: 帳票を送った AND `check_prose_walls` が exit 0 で通ってへん = VIOLATION。
Detection: 指摘カードの外にある節が、表も図も持たん段落だけでできとる = VIOLATION。
Detection: 「1件ごとに図が在るから条件は満たしとる」と判断して、その周りを散文で埋めた = VIOLATION。

BECAUSE 1件ごとの図・用語・裏取りを数える既存の検査は、**カードの中しか見てへん**。
カードの周り（なんで0件か・台帳の穴・マージの仕組み・相手との議論）を散文で埋めても、
既存の検査は全部 OK を返す。実測: 苦情が出た版を新しい検査に掛けたら 12 件止まった。
同じ版が、それ以前の検査は全部通っとった。

Origin: 2026-09-11 磯貝さん「文字ばっかりで頭使わないと分かりづらい」。
2本まとめてのレビュー帳票。指摘1件ごとの図・用語・裏取り・判断は全部入れてあり、
`sheet-preflight.py` も exit 0 で通っとった。それでも読めんかったのは、指摘の周りの4節
（もう1本が0件な理由／チケット台帳の穴／赤いけど止めてへん状態／止める仕組み）を
`<div class="note">` の段落で書き、指摘カードの `<dd>` も1つ 200〜300 字の塊にしとったから。
「図は1枚入れた」で条件を満たしたつもりになり、残り全部を文字で埋めた。

### 出す前に、受け取ってからの手数を数える

情報が揃っとることは合格条件やない。受け取った人が**何回手を動かすか**が合格条件や。
成果物を出す直前に3つ数えて、どれも最小になってから出す。

| 数えるもの | 最小の形 |
|---|---|
| 貼る回数 | **貼る先が1つなら1ファイル。** 参照する資料は付録として同じファイルに入れる。別添えにせん |
| 開く回数 | 1画面で読み切れるか。別ファイルへ「詳細はこちら」と飛ばさへん |
| 判断の数 | 調べれば決まることは自分で決める。残す判断は0を目指す |

**貼る先が複数なら、その数だけファイルを分ける**（例: 提出先が別ページのQA資料3本は3ファイルが正しい）。
分ける／まとめるは、内容の切れ目やのうて**貼る先の数**で決まる。

Detection: two or more files were sent AND they were meant to be pasted into one destination = VIOLATION。
Detection: a deliverable referenced a second file the receiver has to open = VIOLATION（付録として同梱する）。

Origin: 2026-08-25 — handoff と Notion 仕様書を2ファイルで送った。
「ほらそういう所からだよ、2枚なんてコピペしずらいに決まってるじゃん」。
同じ形で、1件ずつ答えて残りを質問で引き出させ、判断も回しとった。情報の完全さだけを見て、
受け取り側の手数を一度も数えてへんかった。

#### 1a-2 — Chain integrity, per SBI (not per PR)

For every SBI under the PBIs in scope, print one row before Phase 2:

```
#<sbi> <state>/<stateReason> parent=<pbi> PR=<closes-ref or NONE> Status=<project field or NONE>
```

Then check three things mechanically, one row at a time:

- **1 PR = 1 SBI.** Two SBIs whose work shipped in one PR means one of them is a redundant
  ticket, not a missing link. Say which one, and say it is redundant.
- **Every open SBI carries a PR reference and a project Status.** `NONE` in either column is a
  finding on its own — the board lies while it is empty.
- **Every closed SBI carries a comment saying why.** A close with no reason is unreadable a week
  later, whether the ticket was wrong or the work was done.

Reading the PR diff does not produce these rows. `closingIssuesReferences` is empty for a stacked
PR whose base is not the default branch, so an empty column is not proof of a missing `Closes` —
read the body before calling it missing.

Detection: a review reported findings AND the per-SBI rows above were never printed = VIOLATION.

Origin: 2026-08-25 — 4本のPRの中身とQA資料だけを見て、SBI↔PR の紐づけと Project Status を
1件ずつ見んかった。余分なSBI1本、紐づけ無し3本、Status未登録6本、Backlog のまま放置1本を
全部見落とし、指摘された。差分を読む工程と、台帳が正しいかを見る工程は別物や。

#### 1b — Coverage Report (the FIRST command of any review, before reading any diff)

Do not fetch specs by hand and do not write this table by hand. Run:

```bash
${CLAUDE_SKILL_DIR}/assets/spec-fetch-coverage.sh <owner>/<repo> <pr-number>
```

Its stdout **is** the coverage report — paste it verbatim. It resolves every linked issue
(closingIssuesReferences **plus** issue URLs found in the PR body and in every comment, recursed
2 levels), pulls each one's body and **all** its comments paginated, and lists every external URL
it saw as `❌ 未取得`. Exit 0 = `ALL_FETCHED`, exit 3 = `GAPS_PRESENT` → Phase 1.5 is required.

Writing the table by hand is banned: hand-fetching 13 linked issues is ~26 round trips, so under
time pressure the fetch gets trimmed and the table gets written from memory of what was probably
there. The script makes full fetch one call (~15s), so the cheap path and the correct path are the
same path. **`GAPS_PRESENT` → do NOT post drafts; close the gaps in Phase 1.5 first.**

Detection: any review finding was stated before this script's output appeared = VIOLATION.
Detection: a coverage table appears in the output but no invocation of the script precedes it = VIOLATION.

Origin: 2026-08-09 kouiso 「さいきてきにみてくれなくてコレやり直し実はさん回目なんですけど」。
example-org/example-web#3193 で3セッション連続、Phase 1a の再帰を途中で止めたまま指摘を出し、
指摘されてから「考慮漏れでした」と後追いした。Phase 1a/1b はどちらも「手で書く宣言」やったので、
省いても何も検知されんかった。

コメント行が `✅` になるのは `R == N` の時だけ。数字なので、本文行の素の `✅` みたいに
流されへん。決定は本文やのうてコメント欄に載る。

**分母は手で数えへん。レビューの最初のツール呼び出しがこれ。** 差分を1行読む前に走らせ、
出力をそのままチャットへ出す。これが Coverage Report の `❌` 側の正体で、ここに出た `[ ]` が
埋まるまで approve / 指摘なし / マージ可否を1文字も言わへん。

```bash
${CLAUDE_SKILL_DIR}/assets/coverage-denominator.sh <owner/repo> <pr> [<pr> ...]
```

出るもの: レビュー/会話コメントの件数、PR本文の外部リンク(Figma/Slack/Notion)、
`closingIssuesReferences` **と PR本文の Closes/Refs 両方**から起こした紐づきIssue、その親Issue、
各Issueのコメント件数。`R/N` の N はここが出す。R は自分で埋める。

埋められへんものが1件でも残ったら、**その場で** Phase 1.5b の AskUserQuestion を出す。
黙って進んで後から白状するのは違反。

**決定的な事実を先に見つけても、この手順は消えへん。** 「変更要求のあとコミット0本」「CIが赤」
「まだDraft」は結論が何かを決めるだけで、仕様を読んだかは決めへん。速い答えを求められるほど
分母の要求は上がる。下がらへん。

Detection: approve / merge / 指摘の有無 の結論が kouiso に届いた AND 上のスクリプト出力が
先に出てへん = VIOLATION。
Detection: kouiso が結論の後に「仕様は見た？」「PBIは？」と聞く必要があった = VIOLATION。

Origin: 2026-08-10 kouiso 「いいえみてへんですじゃないだろ。」(#3193) → 同日 kouiso
「私の意図をちゃんと正確に汲み取らず自分ファーストな動きが多い」(#3317/#3320)。
1回目の修正はこの位置への**散文追記**やった。それが同じ日のうちに同じ形で破られた
(結論を2回出し、kouiso に「全部見たか」と聞かれて初めて Issue コメント・Figma・Slack の
未取得を白状した)。散文の義務は「読んだつもり」を止められへん。止まるのは、読むべきものの
総数が先に**数字で**出とる時だけ。だから2回目の修正は文章やのうてスクリプトにした。
手で数えた時に落ちたのは example-site#17954(Refsのみで未紐付け・コメント2件に決定ログ)、
example-site#20983(baseが別PRで未紐付け)、example-site#19344(親のブロッカー・コメント2件)、Figma2枚、Slack1本。

### Phase 1.5: External Resource Fetch Gate (Mandatory before Phase 2)

If Coverage Report has `❌` rows, resolve them before Phase 2. "External resource" covers ALL fetch-required sources: Slack, Google Docs, Confluence, internal wiki, images, videos, audio, embedded design previews, third-party dashboards, any URL or path whose content is not yet in parent context.

#### 1.5a — Self-fetch with trial-and-error (memory: 取得失敗 trial-and-error)

For each `❌`, try every applicable path before asking kouiso. Premise: "Failure = my approach is wrong", not "environment is broken".

Trial order:

1. **Enumerate the connected tools for that resource type FIRST, then try them all.** Run
   `ToolSearch` with the resource name (`figma`, `notion`, `slack`, `drive`) and count the servers
   it returns. Several distinct MCP servers can reach one vendor and they carry SEPARATE
   credentials — Figma alone is reachable via `mcp__figma__*`, `mcp__figdiff__*`
   (`inspect_node` / `list_figma_frames`, its own `FIGMA_TOKEN`), and `mcp__claude_ai_Figma__*`.
   One server's 403 says nothing about the others. The names in this file are an example list,
   never the ledger: the ledger is what `ToolSearch` returns in THIS session.
1b. **Figma は MCP が落ちとっても REST で取れる。** トークンの置き場は3つ: `~/.figdiff/credentials.json`
   （figdiff サーバの資格情報。2026-09-14 に有効やった）/ 1Password の `Figma` アイテム（2 vault）/
   `.mcp.json` の `FIGMA_API_KEY`（2026-09-14 時点で 403）。`X-Figma-Token` ヘッダで
   `GET /v1/files/<key>/nodes?ids=<node>` と `GET /v1/images/<key>?ids=<node>&format=png` を叩く。
   「MCP が繋がらん」「保存済みキーが 403」で止めるのは、この3つを試してへん限り VIOLATION。
2. URL format variations: re-parse URL, extract ID differently, try canonical form
3. `mcp__playwright__browser_navigate` for public pages, `gh api` for GitHub-hosted assets
4. `gh api` / `gh search code` for content embedded in repos
5. Kouiso-shared alternative URLs / migration destinations (e.g., Notion long-term plan link above)

Each PR's URL is attempted independently. If one PR's URL is stuck, move on to other PRs — do NOT block.

Detection: 「取得できへん」と報告した AND その資源種別について `ToolSearch` の全件列挙が無い = VIOLATION。
Detection: 1つのMCPサーバの 403/401 を、そのベンダー全体が取得不能である根拠に使った = VIOLATION。

Origin: 2026-08-27 — example-web#3539 のレビューで `mcp__figma__*` が 403、1Password CLI が
Service Account Deleted やったのを見て「Figma は取得不能」と報告した。同じセッションに
`mcp__figdiff__*` が別トークン付きで繋がっており、`inspect_node` で一発で取れた。
kouiso「FIgmaはあんたさすがにとれないの？」「figma のmcpつながってるんだからそれはいけるでしょ」。
`rules/act-while-investigating.md:12,16`（Count held routes / 未着手の道があれば VIOLATION）は
既に在ったが、この trial order の例示リストを台帳として読んだせいで流れの外に落ちとった。

#### 1.5b — Structured failure report (only after all attempts exhausted)

When self-fetch fully fails for one or more URLs, print this report and ask kouiso for a decision:

```markdown
## 取得失敗報告

| # | PR | URL or path | source | tried tools | failure reason |
|---|---|---|---|---|---|
| 1 | <repo>#<num> | <full-url> | Notion | mcp__notion / playwright / gh api | 403 |
```

Then ask kouiso (single AskUserQuestion call with these options, in plain Japanese):

- A: kouiso が中身をコピペで渡す
- B: 取得不可のまま review 続行 (代替情報なしを明示)
- C: 代替 URL / path を kouiso が提示
- D: この PR を scope から外す

**リンクは選択肢より先に渡す。** AskUserQuestion の本文に、開けんかった URL を1行ずつそのまま
貼る。表を出したから本文では省略してええ、にはならん。kouiso が最初に要るのはリンクで、選択肢は
その後。詳細は skill `rule-state-why-before-asking`。

Detection: 取得失敗について AskUserQuestion を出した AND その本文に full URL が入ってへん = VIOLATION。
Detection: 取得失敗報告の表を出さずに AskUserQuestion へ進んだ = VIOLATION。

Origin: 2026-08-24 example-org/example-web #3465/#3466/#3471。Notion 仕様書と Slack スレッドが
ログイン壁で開けず、A/B/C/D は出したが URL を貼らんかった。kouiso 「/forge そういう時はリンクを頂戴。」

**Prohibited**:
- Self-marking `[fetched-by-user-override:]` (override is kouiso-only)
- Skipping Phase 1.5a and going straight to AskUserQuestion (zero-user-burden violation)
- Treating "external" as Notion / Figma only — the rule covers EVERY non-fetched reference

#### 1.5b-2 — 見た目だけの参照は、見た目を触らん差分を止めへん

WHEN `❌ 未取得` に残ったのが Figma / デザイン画像 だけ AND その差分に描画行（component / style / copy /
layout）の変更が1行も無い（判定条件・型・データの向き先だけ）
THEN AskUserQuestion は出さん。`.refs` の該当行を `# design-only: <URL> — diff touches no rendered line`
に書き換えて（preflight は `#` 行を数えん）、帳票の「どこまで調べたか」に URL・試した道・「見た目を変えん
差分なので照合対象外」を1行で残す。描画行が1行でも在るなら従来どおり 1.5b で聞く。

BECAUSE 「答えが結論を変えん質問」は、この輪で一番足りてへん資源を使うだけや。今回の質問は本文に
自分で「結論は Figma の中身で変わらん」と書いとった。書いた時点で、聞く理由が消えとる。

Detection: AskUserQuestion の本文に「結論は変わらん」「影響せん」と書いた AND それでも聞いた = VIOLATION。
Detection: Figma 未取得で聞いた AND 差分に描画行の変更が無い = VIOLATION。

Origin: 2026-09-14 判定条件3行だけの PR のレビュー。サブIssue の Figma 1枚が取れず、
「Confidence: 差分の結論は Figma の中身で変わらん。Recommendation: B」と書いた上で A/B/C/D を聞いた。
依頼者「なんで？」。

#### 1.5c — Unresolved blockers

While any URL from this Phase remains unresolved (kouiso has not yet given A/B/C/D), carry one line
for it in the 帳票 zone 5: `<repo>#<num>: <full-url> — tried <tools>`. Drop the line the moment
kouiso decides. Do not repeat it as a banner on every progress report.

**Exception**: PR has zero external references → no gate, no line.

### Phase 2: Multi-Perspective Subagent Review

**Pre-condition**: Phase 1.5 verdict = `ALL_FETCHED` (all `❌` resolved).

#### 2.0 — Complexity gate (decide subagent count)

Compute PR scale from Phase 1 metadata:

| PR scale | Definition | Subagent strategy |
| --- | --- | --- |
| Trivial | `changedFiles ≤ 3` AND `additions + deletions ≤ 100` | **Parent reviews directly** — no subagent spawn. Save tokens. |
| Small | `changedFiles ≤ 10` AND `additions + deletions ≤ 500` | 2 subagents: (1) Rules + Bugs + Type-safety, (2) Better-way + Perf + BizLogic |
| Medium | `changedFiles ≤ 30` AND `additions + deletions ≤ 2000` | **6 subagents** — one per review dimension (default below) |
| Large | beyond Medium | 6 subagents × N file groups. Each group ≤ 30 files. |

For Trivial scale, parent performs the full review itself using the same catalog and Coverage Matrix gate — skip §2a / §2b / §2c subagent orchestration and produce Matrix + findings directly.

#### 2a — Subagent invocation template (mandatory shape for Small / Medium / Large)

Launch one subagent per review dimension (or merged dimension pair, for Small scale). Each subagent must receive the actual PR diff content, not just file names.

**Before calling Agent**, parent must:

1. Read `prompt/instructions/code-review.md` and copy the `[MUST]` / `[SHOULD]` / `[SUGGEST]` catalog tables as literal markdown strings (call them `MUST_CATALOG`, `SHOULD_CATALOG`, `SUGGEST_CATALOG`)
2. Capture `gh pr diff <PR_NUMBER>` output as `PR_DIFF` (the literal unified diff)
3. Capture author self-comments from Phase 1 as `AUTHOR_COMMENTS`
4. Build `SPEC_BASELINE` from the **PBI**, not the SBI: copy the parent PBI's `AC` / `TO-BE` /
   `対象外(やらないこと)` sections **verbatim**, then append the SBI's items marked as
   `SBI主張` — labelled, so the subagent can tell them apart.

   **The PBI body alone is not the spec — its comment thread is.** Fetch every comment
   (`gh api repos/<owner>/example-app/issues/<pbi>/comments --paginate`) and append a
   `DECISION_LOG` to `SPEC_BASELINE`: one line per comment that decides a value, an item
   list, an ordering, a gating tier, or an out-of-scope call, as
   `<date> <author>: <decision verbatim>`. Sort ascending. **The latest decision wins over
   both the body and any earlier comment**, because bodies are edited late and comments are
   where the product owner actually changes their mind.

   Then check each finding against the log: when the implementation matches a *superseded*
   decision, the finding is "spec changed on <date>, implementation still on the old one",
   not "the implementer got it wrong". Those are different comments to write, and only the
   first one is true.

   Detection: a `SPEC_BASELINE` was built AND the PBI has ≥1 comment AND no `DECISION_LOG`
     with dates reached a subagent = VIOLATION.
   Detection: a finding contradicts the PBI body AND the comment thread contains a later
     decision on that same value that was never quoted = VIOLATION.

   The PBI is the spec of record. The SBI and the PR body are written by whoever implemented the
   change, so reviewing against them can only confirm the implementer agreed with themselves.
   A requirement the PBI puts out of scope, or an AC the SBI silently dropped, is invisible to a
   subagent that was handed the SBI as its spec.

   Detection: a review subagent was invoked without a `SPEC_BASELINE` block = VIOLATION.
   Detection: `SPEC_BASELINE` was assembled from the SBI or the PR body while a parent PBI
     exists = VIOLATION.
   Detection: the PBI was fetched in Phase 1 but its `対象外` list never reached a subagent
     = VIOLATION (fetching is not using).

   Origin: 2026-07-31 kouiso 「レビューの時はまず先にPBIの仕様を確認しないとダメです」。
   example-org 4PR のレビューで PBI example-app#1187 / #1843 を Phase 1 で取得済みやったのに、
   subagent へ渡した仕様は実装者が書いた SBI 本文から作っており、PBI の AC と対象外
   （「メッセージの種類」を含めない・公式アカウントのみは対象外・項目構成はさがす画面と
   #914 に一致させる）が照合基準に入ってへんかった。取得と使用が別物やった。

Then invoke:

```
Agent({
  description: "<dimension> review for <file-group>",
  subagent_type: "general-purpose",
  prompt: `
    You are reviewing PR <PR_URL> for ONE dimension: <dimension>.
    
    Files to review: <file-list>
    PR diff base: <branch>@<headRefOid>
    
    === PR diff (unified, authoritative source for line numbers) ===
    ${PR_DIFF}
    
    === Author self-comments (read before critiquing) ===
    ${AUTHOR_COMMENTS}
    
    === MANDATORY: Spec baseline (PBI verbatim = spec of record; SBI claims are labelled) ===
    ${SPEC_BASELINE}
    Judge the diff against the PBI's AC and 対象外. When the SBI or the PR body contradicts the
    PBI, the PBI wins and the contradiction is itself a finding.
    
    === MANDATORY: Severity catalog (use these exact category codes) ===
    [MUST] catalog:
    ${MUST_CATALOG}
    [SHOULD] catalog:
    ${SHOULD_CATALOG}
    [SUGGEST] catalog:
    ${SUGGEST_CATALOG}
    
    === Your review dimension ===
    <one of: Rule violations / Bug & regression risk / Breaking change impact /
             "Better way to write" / Performance / Business logic correctness>
    
    === Output format (strict) ===
    1. Findings list — each finding has:
         - finding-id: <dim>-<seq> (e.g., perf-1)
         - file path + line range (from the diff above, never invented)
         - catalog category code (e.g., DESIGN-DEEP-NEST)
         - symbol(s) involved
         - 1-2 line why
         - proposed fix (suggestion block-ready when possible)
         - evidence quote from the diff
    2. Coverage Matrix row for each file × this dimension:
         OK / <finding-id> / N/A
    
    === Constraints ===
    - Use ONLY line numbers that appear in the diff above; do NOT infer or guess
    - Do NOT propose changes outside the PR diff (scope violation)
    - If a finding has no catalog match → drop it
    - For [MUST] catalog, check the Exception clauses before flagging
    - Author's self-comments may explain intent; read them before critiquing
  `
})
```

Dimensions (one subagent each):

1. **Rule violations**: type safety, banned patterns, project conventions
2. **Bug and regression risk**: edge cases, null handling, state management
3. **Breaking change impact**: search ALL callers of modified interfaces/components
4. **"Better way to write"** (mandatory per memory: 「もっと良い方法はないか？」):
   - Duplicate literals (3+) → extract to constants
   - Duplicate logic blocks → extract to custom hooks / utilities
   - Existing utilities/libraries replacing hand-rolled implementations
   - Verbose conditionals / template literals simplification
   - Design patterns improving readability / testability / maintainability
   - Props / interface design
5. **Performance**: unnecessary re-renders, memoization, StyleSheet, inline objects
6. **Business logic correctness**: implementation matches Issue requirements

#### 2b — Subagent failure handling

| Failure mode | Action |
| --- | --- |
| Subagent times out / crashes | Retry once with identical prompt |
| Retry fails | Parent reviews that dimension directly, marks Coverage Matrix cells from own review |
| Subagent output malformed (no Coverage Matrix) | Parent re-prompts with explicit schema reminder; if still bad, retry from scratch once |

#### 2c — Coverage Matrix gate (mandatory before Phase 3)

Parent merges all 6 subagent matrices into one unified matrix:

| File | Rules | Bugs | Breaking | Better Way | Perf | BizLogic |
|---|---|---|---|---|---|---|
| `<path1>` | OK | OK | OK | <finding-id> | OK | OK |
| `<path2>` | <finding-id> | OK | OK | OK | OK | OK |

Gate requirements:

1. Every changed file in the PR diff appears as a row
2. Every cell is filled (no blanks) — `OK` / `<finding-id>` / `N/A`
3. If any blank → re-invoke the responsible subagent for that file × dimension
4. Only when zero blanks → proceed to Phase 3

**Role separation**: Coverage Matrix proves "every file × dimension was checked". Phase 3a does "each finding's catalog classification". They are NOT redundant.

#### 2d — Codex adversarial cross-review (Claude subagent fallback) (mandatory — ALL scales, including Trivial)

公開リポジトリでも、この 2d は省略しない。Devin Review と CodeRabbit の指摘は、Phase 2 の候補と同じ扱いで読み、この 2d の相互確認にかける。Devin Review は入力であって、2d を走らせる engine でも、2d の代わりでもない。この2者のスレッドだけは、Phase 1 の取得結果を使い回さず、2d の手順 3 の前に `gh api graphql` の query（mutation は使わない）で `reviewThreads` を取り直して読む。数える対象は、head を問わず isResolved=false の全スレッドで、isOutdated のものは別に数を書く。Devin Review が実行中か未実施なら、手元にある分で 2d を回し、帳票に「未完了」と書く。Phase 3 に入った後に届いた指摘は、3a からトリアージし直す。Devin Review と CodeRabbit の指摘は Phase 3e の W に数えない（W は 2d の異議だけ）。Phase 3 に入った後に届いた指摘は、3a からトリアージし直し、採用する指摘は 3b.5 の重複判定で既存スレッドへの返信にする（取り直した分も既存コメントとして照合する）。2d の出力行は `Cross-review @<sha>` か `Cross-review unavailable:` のままで、`Cross-review skipped` の行は作らない。

After the unified Coverage Matrix exists (2c for Small/Medium/Large; the parent's directly-produced matrix for Trivial), cross-examine the candidate findings with Codex (a second, independent engine) BEFORE Phase 3 triage; if Codex is unavailable, a fresh read-only Claude subagent that has not seen this review runs the same rounds. Purpose: (1) refute Claude-side false positives, (2) surface misses that Claude's systematic blind spots hide. Never Devin or Grok as the cross-review engine (reading Devin Review findings as input, described in the paragraph above, is a separate matter) (kouiso 2026-11-10: 「devinは点検であんまりやくにたたないから君たちのチームで動いたほうがいいよ」「1でありつつclaudeかcodex」). This is the review-workflow application of `~/.claude/rules/external-delegation.md`; Codex counts toward the one-session-per-project cap.

Procedure:

1. **Availability probe**: `codex --version` bounded to ~10s, and confirm no other Codex session is running for this project. Binary absent / non-zero / cap reached → Fallback.
2. **Isolated checkout, not the live worktree**: `git fetch origin refs/pull/<N>/head:refs/pr/<N>` then `git worktree add --detach .claude/worktrees/pr-<N> refs/pr/<N>`. The run gets its own disposable tree, so uncommitted work in the real worktree is untouchable. Remove the worktree when the lane closes.
   **Never place a worktree under the session scratchpad or anywhere else in `/tmp`.** That directory is wiped independently of git, so a session that dies before its cleanup step leaves a dangling worktree ref pointing at a path that no longer exists. Those orphans accumulate silently in the repo's worktree list. A durable path under `.claude/worktrees/` keeps the ref valid, so an abandoned worktree stays a normal removable worktree instead of becoming corruption to triage by hand.
3. **Payload via a prompt file, not inline args**: write the review prompt to a file (candidate findings with finding-id / file / line / category / 1-line why, plus the linked Issue gist and author self-comments). The diff is not pasted — the prompt tells the reviewer to run `git diff origin/<base>...HEAD` in its own checkout.
4. **Round R1**: run it non-interactively from inside the disposable worktree:
   ```
   GH_CONFIG_DIR=<empty dir> GH_TOKEN= GITHUB_TOKEN= \
     codex exec --sandbox read-only -c approval_policy=never - < <file>
   ```
   Launch it through the Bash tool with `run_in_background: true` — `hooks/validate-codex-invocation.sh`
   blocks every foreground `codex exec` (R2/R3 too). Wait on the completion notification, then read its output.
   Step 2's throwaway tree and the empty `GH_CONFIG_DIR` leave `gh` unauthenticated so the run
   cannot post or push. Instruct the reviewer to read the payload file, then:
   - (a) try to REFUTE each finding (`AGREE` / `REFUTED(<reason>)`) — one verdict line per finding-id,
   - (b) list NEW findings Claude missed (same schema as 2a output),
   - (c) end with `=== FINAL VERDICT ===` + per-finding verdict lines + `NEW: <n>` + `CONSENSUS: YES|NO`.

   The prompt MUST carry the same two scope constraints the 2a subagent template carries, verbatim in intent:
   - Do NOT report anything whose line is outside the PR diff — pre-existing code is out of scope
     (mirrors Phase 3b `PR diff 外の既存コード → drop`).
   - Do NOT report cosmetic/preference items where nothing observably breaks; every NEW finding must
     name the behavior that is wrong, not the style that differs.

   BECAUSE the 2a template states these and the 2d template did not, 2d was the only lane that could
   feed out-of-scope candidates into Phase 3 — which happened on example-org/example-app-api#1523 (2026-07-27):
   a 2d NEW finding (then run on Devin) pointed at an unchanged line and consumed reviewer attention before being dropped.
5. **Output validation**: a round counts only if the FINAL VERDICT block parses with exactly one verdict per submitted finding-id AND `NEW: <n>` equals the number of parseable same-schema NEW findings in the output. Malformed → re-prompt once with a schema reminder; still malformed → treat as transport failure (Fallback rules below), carrying forward any verdicts already obtained.
6. **Debate loop (R2, R3)**: for each `REFUTED`, parent re-reads the actual diff lines and either concedes (drop/downgrade, record why) or rebuts with diff evidence. Re-submit ONLY contested items — but each round's prompt is self-contained: it re-references the payload files AND includes the prior round's verdict block + the parent's rebuttals (each `codex exec` run is stateless; never assume it remembers R1). R1 = initial pass; each re-submission increments R; validation re-prompts do not increment. Stop at `CONSENSUS: YES` or after R3 — surviving objections are recorded as unresolved.
7. **Cross-review NEW findings get no privilege**: they enter Phase 3 as ordinary candidates through the same catalog match + 3-axis AND filter. After Phase 3 triage completes, sync the Coverage Matrix: every cross-new finding that SURVIVED triage gets its finding-id written into its file × dimension cell (overwriting whatever the cell said — `OK` or `N/A`); cross-new findings dropped in triage leave the matrix unchanged.
8. **Record in Phase 3d summary** (mandatory line, citing the reviewed head SHA): `Cross-review @<headRefOid-short> (<codex|claude-subagent>): R<n> / agree X / refuted-dropped Y / cross-new Z / unresolved W` — or `Cross-review unavailable: <evidence>` when both Codex and the Claude subagent fail.
9. **Unresolved objections block the hand-off, not just Approve**: a parent-written rebuttal is a
   move in the debate, never its resolution — a finding stays contested until a later round returns
   `AGREE`, or R3 ends. Until the loop terminates, Phase 3e MUST NOT take the Approve branch (4b)
   AND MUST NOT present the finding set to kouiso as ready to post. Finishing R1 and asking
   「投稿してよければ」 while any verdict is `REFUTED` hands over a half-finished debate and makes
   kouiso discover the contested state by asking — run R2 first. If W ≥ 1 after R3, list each as
   `レビュアー異議あり: <finding-id> <1行>` in the Phase 3d summary and say so unprompted in the first
   line of the hand-off; kouiso arbitrates before anything is posted.

Fallback: Codex unavailable (binary absent / auth failure / 429 / cap reached / 600s-bound expiry ×2 on the same round — after the first expiry, retry that round once before declaring unavailable) → run the same rounds on a fresh read-only Claude subagent (model set explicitly) and name it in the summary line. Both unavailable → proceed with the parent's review only, but state the fallback explicitly in the Phase 3d summary, retaining any verdicts/NEW findings already validated from completed rounds. Findings still contested at the moment of fallback count toward `unresolved W` — step 9's Approve block applies to them exactly as if R3 had ended contested. NEVER silently skip 2d.

**Detection heuristic (necessary, not sufficient)**: Phase 3d summary contains neither a `Cross-review @<sha>` line nor a `Cross-review unavailable:` line = violation. (The line does not prove the review was genuine — the parsed verdict blocks are the real evidence; keep them in session context.)

#### 2e — Round-2 miss audit (mandatory when kouiso already reviewed this PR)

Trigger: `gh pr view --json reviews` shows a submitted review authored by kouiso at an earlier head.
This is round N≥2. Every finding you are about to raise gets one of two labels:

| label | test | consequence |
|---|---|---|
| `new-code` | the lines it points at were added or changed since the head kouiso reviewed | normal finding |
| `round-1-miss` | those lines were already present at the earlier head | a miss, not a discovery |

Get the earlier head from the review's `commit_id`, then `git diff <old-head>..<new-head> -- <path>`.

If any finding is `round-1-miss`, do not post the finding set yet. The presence of one miss means the
first sweep was incomplete, so re-run Phase 2 across **every** changed file × dimension at the current
head before posting, and post the whole set together. Adding the newly-found item to the drafts and
posting immediately just repeats the drip that made round 2 necessary.

State the split in the Phase 3d hand-off: `round: N / new-code M件 / round-1-miss K件`. When K ≥ 1,
say in the first line that the previous round missed them. Do not present a drip as thoroughness.

### Phase 3: Classification, Filtering, Summary

Phase 3 produces a triaged finding list, not posted comments. Posting happens in Phase 4.

Sub-phase order: **3a → 3b → 3b.5 → 3c (existing-draft handling) → 3d (summary) → 3e (gate ②)**.

#### Phase 3a — Catalog match + 3-axis AND filter

Phase 3a applies to every candidate finding regardless of origin — subagent output, parent-direct review (Trivial scale), or cross-review NEW findings from 2d.

For each candidate finding, run two checks:

**Check 1 — Catalog match** (parent overrides subagent severity if disagreement):

| Try in order | Catalog source |
| --- | --- |
| `[MUST]` | code-review.md → BUG / SECURITY / TYPE-UNSAFE / TYPE-NONULL-ASSERT / TYPE-LOOSE / STYLE-ENUM / STYLE-NO-DESTRUCT / PERF-NAMED / DESIGN-DEEP-NEST / DESIGN-WRONG-CONTROL / DESIGN-WRONG-COLLECTION / DESIGN-DUPLICATION / MAINTAIN-MAGIC-NUM-5 / STYLE-RETURNVAL-MISUSE / CONFLICT-ARTIFACT / EVIDENCE-MISSING（Severity Decision Tree の MUST の f。code-review.md に無くても落とさない） |
| `[SHOULD]` | DESIGN-EXTRACT-FUNCTION / DESIGN-COMMON-EXTRACT-2 / PERF-OPTIONAL / NAMING-IMPROVEMENT |
| `[SUGGEST]` | STYLE-HOIST-ARROW / MAINTAIN-MAGIC-NUM-2 / STATE-MGMT / CLEANUP-LEAK / CATCH-SWALLOW |
| `[Q]` | intent-unclear |
| `[IMO]` | alternative-style AND reviewee is education-target (account age < 6 months OR merged-PR count < 10 — `gh api .../users/<login>` + `gh search prs`) |
| `[NITS]` | trivial |
| no match | **drop** |

**Check 2 — 3-axis AND** (memory: Finding 採用基準):

A finding is **kept** only if all three hold:

- (A) Contributes to PR improvement (not a no-op observation)
- (B) Factually correct — re-read the actual diff line `git show origin/<branch>:<path>` and verify symbols / line numbers match
- (C) Not duplicate (deferred to Phase 3b.5)
- (D) **Reachable** — the surface the finding says breaks is actually live for the users it names

Drop if (A) fails, (B) fails (line drift), or (C) hits. Do NOT trust subagent line numbers without re-verification — subagent outputs frequently have line drift.

**(D) Reachability — a "this breaks X" claim needs X to be reachable.**

A finding whose impact clause names a user, a screen, a platform, or a client
(`web の男性ユーザーが`, `管理画面で`, `旧アプリでは`) is asserting that surface is live.
Before the finding keeps its severity, confirm that assertion. "The file exists" is not
"the screen is reachable" — a page can exist and still be dead behind any of these:

| What can close a surface | Where to look |
|---|---|
| feature flag / kill switch | `constants*`, `config*`, `settings*` for `ENABLE_` / `IS_*_STARTED` / `DISABLE_` |
| service wind-down / closing state | a `Closing`-like component, a date constant compared against `new Date()` |
| routing removed | the page's entry in nav / router, not just the file under `pages/` |
| gated by plan, gender, or role | the guard at the top of the component |
| the operation does not exist | the mutation/query the flow needs is absent from the client's generated ops |

Read the flag's **value**, not only its name. A flag named `ENABLE_WEB_FEATURES` proves nothing
until you have read `= true` or `= false` and any expression wrapping it.

Then set severity by what you found:
- live → keep the severity.
- closed permanently → drop the finding, or restate it as the real defect (e.g. "dead code").
- closed but temporarily open, or scheduled to change → keep it, but as a **timing question**,
  not a defect: name the flag, ask when it flips, and say the point disappears if it flips first.

Detection: a finding's impact clause names a platform / screen / user class AND no flag, route,
  or guard was read for it = VIOLATION.
Detection: a flag was named in the reasoning but its value was never read = VIOLATION.
Detection: a configuration value (a label, a base branch, a feature flag, a deploy target) was
  called a mistake, an omission, or a gap AND its change history was not read = VIOLATION.
  Reading the value tells you what it is; reading `gh api .../issues/<n>/events`, `git log`, or the
  audit trail tells you whether someone put it there on purpose. A value that has been flipped
  repeatedly by the owner is being managed, not forgotten — so the finding is not "you forgot",
  it is at most "why this way?", and often it is nothing at all. Ask before proposing a fix.
Detection: a finding kept `[MUST]` on a surface that is closed by default = VIOLATION.

Origin: 2026-07-30 kouiso 「webはいままいぺーじや課金管理以外のきのうはつかえなかったようなきが
します」→「私から指摘が出る時点で配慮が足りないです」。example-org/example-app-api#1483 で
「web の男性ユーザーが解除できないぼかしを踏む」を `[MUST]` として立てたが、example-app-web は
`IS_CLOSING_STARTED` でサービス終了に向けて閉じる作りで、検索画面は閉鎖案内に差し替わる。
`src/pages/search/index.tsx` と `UserCard.tsx` の存在だけを根拠にして、そのフラグを読まんかった。
実際は広告審査のため `ENABLE_WEB_FEATURES = true` で一時的に開いとっただけで、恒久的な欠陥やなく
リリースのタイミングの話やった。指摘の重さを1段間違え、kouiso に訂正させた。

#### Phase 3b — Context modifier

| Condition | Adjustment |
| --- | --- |
| `*.test.ts` / `__tests__/` / `cypress/` / `e2e/` | -1 step (MUST→SHOULD, SHOULD→SUGGEST, etc.) |
| generated / lockfile / `*.snap` / `*.lock` | -1 step |
| PR diff 外の既存コード | **drop** (scope violation per `prohibitions-core-github.md` §2.1) |
| domain core / shared util / shared schema | no adjustment |

#### Phase 3b.5 — Duplicate-indication filter (all reviewers + bots + self-comments)

Compare each finding against all existing review comments fetched in Phase 1.

**Match criterion (AI-runnable, all three must hold)**:

1. File path identical
2. Line range overlap (any intersection)
3. Symbol match: at least one identifier (variable / function / type name) appears in both the finding and the existing comment

**Action map**:

| Existing comment source | Action |
| --- | --- |
| CodeRabbit / other bot, thread NOT resolved | Reserve as `reply` to existing thread. Reply body mentions PR author + adds kouiso's perspective + reminds author to reply to the original bot comment |
| CodeRabbit / other bot, thread resolved | Treat as new finding (resolved = the conversation is closed; raise fresh thread if still relevant) |
| Human reviewer (not kouiso) | Drop the finding. Record `重複により drop: <reviewer> #thread <topic>` in summary |
| PR author's self-comment (reasoning explanation) | If parent needs to challenge → re-tag as `[Q]`. Otherwise drop |
| Kouiso's own past comment | Hand off to Phase 3c (existing-draft handling) — do NOT drop here |
| Weak symbol match | Keep finding, annotate `重複候補あり: <reviewer> #thread` in summary; kouiso decides in Phase 4 |

**Multi-file finding**: if one finding logically applies to multiple files, prefer keeping it as a single conceptual finding but post N threads (one per file, one line range each, cross-referencing the others by URL). Do NOT post a thread on file A that mentions file B's lines — GitHub line resolution requires the comment be on the actual line.

#### Phase 3c — Existing-draft black-box handling (memory: 既存 draft への first-pass 原則)

Match kouiso's existing pending draft comments against current findings:

| State | Action |
| --- | --- |
| Existing draft matches current finding text and line range | **Leave as-is** (残置) |
| Existing draft matches current finding but text needs update | `updatePullRequestReviewComment` to rewrite body |
| Existing draft no longer applies (finding dropped, or line drifted off) | `deletePullRequestReviewComment` to remove |
| Existing draft on a line that no longer exists in the diff | Delete |

This phase plans autonomously. Execution happens lazily:

- 残置 (`updatePullRequestReviewComment` skipped) → no action needed
- 書換 → execute `updatePullRequestReviewComment` during Phase 4a-post (after kouiso has seen the summary)
- 削除 → execute `deletePullRequestReviewComment` during Phase 4a-post (after kouiso has seen the summary)

**Show-before-execute safety**: the Phase 3d summary lists planned 書換 / 削除 by thread id + 1-line topic. Kouiso can interrupt before Phase 4a-post starts (where actual write happens). Without interruption, AI executes as planned.

Phase 3d summary line:

```
既存 draft 処理予定: N 件残置 / X 件書換 / Y 件削除
  - 書換: <thread-id> "<topic 1 行>"
  - 削除: <thread-id> "<topic 1 行>"
```

**Prohibited**:
- Posting a meta-comment ("line range drifted") on top of an existing draft
- Creating a new thread on the same line while the existing draft is still there

#### Phase 3d — Severity summary

Present remaining findings in chat, grouped by severity. Each entry:

```
[MUST] (DESIGN-DEEP-NEST) <repo>#<num>:<file>:L<n>-L<m>
  <1-line gist>
```

Summary table:

```
| severity | count | examples |
|---|---|---|
| [MUST] | N | ... |
| [SHOULD] | N | ... |
| [SUGGEST] | N | ... |
| [Q] | N | ... |
| [IMO] | N | ... |
| [NITS] | N | ... |

既存 draft 処理: N 件残置 / X 件書換 / Y 件削除
重複により drop / reply-reserved: N 件
重複候補あり (kouiso 判定要): N 件
Cross-review @<headRefOid-short> (<codex|claude-subagent>): R<n> / agree X / refuted-dropped Y / cross-new Z / unresolved W
  - レビュアー異議あり: <finding-id> <1行>   (W ≥ 1 の場合のみ、W 行)
```

(Codex と Claude subagent の両方が使えん時は `Cross-review` 行の代わりに `Cross-review unavailable: <evidence>` を出す — 2d 参照。)

#### Phase 3e — Gate ② (posting / Approve decision)

Mechanical branch on counts (no AI judgment):

| Condition | Branch |
| --- | --- |
| `[MUST] >= 1` | Phase 4a (post all comments) |
| `[MUST] = 0` AND `[SHOULD] >= 1` | Phase 4a (post SHOULD and below, **never Approve**) |
| `[MUST] = 0` AND `[SHOULD] = 0` AND cross-review unresolved W = 0 | 3-option AskUserQuestion to kouiso: (1) Approve / (2) Post SUGGEST 以下 only / (3) Skip everything |
| `[MUST] = 0` AND `[SHOULD] = 0` AND cross-review unresolved W ≥ 1 | NO Approve option — present the unresolved reviewer objections to kouiso for arbitration first (2d step 8) |

公開リポジトリでは、Approve の選択肢の説明に、head を問わない Devin Review と CodeRabbit の未解決スレッド数を書く。W = 0 は「2d の異議が無い」という意味だけで、「bot の指摘が解決済み」という意味ではない。未解決が1件以上なら「未解決 N 件。解決するまでマージしない」と添える。今の head で Devin Review が未実施・実行中の時は、未解決が 0 件でも「Devin Review 未完了。完了して指摘が片付くまでマージしない」と添える。

**UI unseen = not Claude's call.** WHEN the diff touches anything rendered (component, style,
copy, layout) AND the changed screen has not been looked at on a device / dev env at this head
(実機込み確信度 < コードだけ確信度), THEN the 3e AskUserQuestion body states that fact in one
sentence and adds option (0) 「先に実機で見る」 naming the exact route and its cost
(e.g. `dev-f release` label on the author's PR → deploy → 3 viewpoints). (0) is Recommended
whenever the route exists. Approve-without-seeing is kouiso's explicit pick, never a default the
sheet's `.closer` line absorbs. Do not apply the gate at 4b — by then the choice is already made.

Detection: 3e AskUserQuestion offered Approve AND the diff touches rendered UI AND the body
did not say the screen was unseen = VIOLATION.
Detection: the sheet `.closer` says 「Approve を止める理由にはならん」 for an unseen UI change = VIOLATION
(that sentence is the decision being taken away from kouiso).
Origin: 2026-09-04 example-web#3624 — 27-line profile-metric change, screen never seen, sheet said
「Approve を止める理由にはならん」, question offered only Approve/skip. kouiso「必要ないのか
サボったのかどっち？」「だから俺が契約終了になるんだよ。なんでてめえはおなじみすばっかりするねん」.

### Phase 4: Per-Finding Build + Posting

Branch based on Phase 3e gate ②.

#### Phase 4a — Comment posting (when MUST ≥ 1 OR SHOULD ≥ 1, OR kouiso chose "post comments")

Execution order within Phase 4a:

1. **First**: existing-draft housekeeping (from Phase 3c plan) — `updatePullRequestReviewComment` for 書換, `deletePullRequestReviewComment` for 削除. Do this BEFORE posting new comments so the GraphQL thread state is clean.
2. **Then**: pre-post SHA drift check (Step 0 below)
3. **Then**: per-comment build → present → wait → post, in catalog order: MUST → SHOULD → SUGGEST → Q → IMO → NITS, plus reply-reserved entries to bot threads.

For each finding, build the comment first (4a-build), then post (4a-post).

##### 4a-build: Construct the posted-ready comment

For each finding:

###### Step build-0: Shape and hedge (run before writing any prose)

Every comment body is at most three blocks and fits the length limits unaided
(地の文 200 chars, longest sentence 80, 3 paragraphs). Sentences target under 40
chars per `ja-anti-ai-tone` の GitHub PR review comment 行。書けたら**kouiso に見せる前に**
自分で数える（見張りは 2026-11-17 に外した）。投稿の直前やない。下書きの段階で数えておく。

Detection: a draft body was shown to kouiso without its length counted on that exact text
  = VIOLATION. 下書きは kouiso が読む成果物なので、投稿物と同じ基準で作る。
  見せてから削るのは、既に kouiso の手番を1回消費しとる。

Block 1: 何が起きるか（1行）。Block 2: なぜ（差分の該当箇所）。Block 3: どうする。
経緯、検討過程、他案の比較、確認依頼の定型句は入れない。

**確信度 90% 未満の指摘には、自分が外しとるかもしれん前提を1文で織り込む。** 逃げ道を後ろに
足すのやなく、**指摘の立て方そのものを「断定」から「こう読めたんやけど合ってますか」へ寄せる。**

置き方は3つ。同じ文を毎回使わず、その指摘の未確認点に合わせて選ぶ。

| 未確認なもの | 書き方 |
|---|---|
| 実機・実データで見てへん | `手元で動かせてないので外してたらすみません。〜になりませんか？` |
| 運用・意図を知らん | `〜という運用なら取り下げます。` |
| 経路を追い切れてへん | `読み違えてるかもしれないんですが、〜の経路だと〜になりそうに見えました。` |

やってはいけん形:
- 断定してから末尾に「間違ってたらすみません」を付ける — 本文が断定のままなので保険が効かん。
- 全部の指摘に付ける — 90% 以上にも付けると、どれが自信のある指摘か分からんくなる。
- 「念のため」「一応」で薄める — 何が不確かなのかが伝わらん。**何を確認してへんかを名指しする。**

90% 以上の指摘には添えん。そこは言い切る。

Detection: 確信度 90% 未満の finding の本文に、自分の不確かさを示す文が1つも無い = VIOLATION。
Detection: 本文が断定形のまま末尾にだけ謝辞を付けた = VIOLATION（保険が本文にかかってへん）。
Detection: 90% 以上の finding に保険文が付いとる = VIOLATION（信号が薄まる）。

###### Step build-h: Inline-anchorable or not posted

A comment is posted only when it anchors to a concrete line range in this PR's diff.
Anything that cannot be anchored — release ordering, which PR should ship first, spec
arbitration, a point that spans several files with no single owning line — **does not get
posted at all.** It goes in the HTML sheet and the chat summary, where kouiso decides.

Reason: an unanchored comment lands as a PR-level wall of text the author cannot act on in
place. It reads as a blocker without a location, and the thread cannot be resolved by an edit.

Before writing prose, answer for each finding: which file, which start line, which end line.
No answer → drop it from the post set. Do not convert it into a review-body paragraph as a
workaround. Do not attach it to the nearest loosely-related line.

Exception: a single PR-level comment is allowed when kouiso explicitly asks for one this round.

Detection: a posted comment has no `path` + `startLine`/`line` = VIOLATION.
Detection: a finding about release order, ship sequence, or spec choice appears in posted text
  (inline or review body) without kouiso asking for it this round = VIOLATION.
Detection: a body contains `相談させてください` / `別PRで先に入れるか` / `〜は出せない前提` = VIOLATION
  (these are unanchored coordination, not review of this diff).

###### Step build-i: Suggestion block — default yes, and say why when not

A suggestion block goes in **whenever a concrete fix fits a contiguous line range.** This is the
default, not an option. The author can apply it with one click; prose describing the same fix
costs them a translation step and invites a wrong guess.

When you omit the block, the body must carry the reason in one clause, e.g.
`直す場所が離れとるので差分だけ書きます` / `別ファイル側の対応なのでここには置けません`.
An omission with no stated reason is not allowed.

| Situation | Suggestion block |
| --- | --- |
| Concrete fix, contiguous lines | Required |
| Fix spans non-contiguous lines | Omit + state that in the body |
| Fix lives in another file or repo | Omit + name where it goes |
| Direction only, no settled code | Omit + say the shape is still open |

Detection: a finding with a contiguous concrete fix posted without a suggestion block = VIOLATION.
Detection: a comment with no suggestion block and no stated reason for its absence = VIOLATION.
Detection: the post set for one PR has zero suggestion blocks AND ≥1 finding whose fix is
  contiguous = VIOLATION.

Origin: 2026-07-30 kouiso 「フランクにするのと簡潔単純明快にするのと、suggestion 入れられる
ところにはsuggestion いれるのと、インラインコメントにできないやつは基本的にはupしないのと、
90%以下のときは保険にするって言うルール守ってなくない？」— 何度目かの同じ指摘。
example-org 6PR の下書き9件で、9件全部が `[MUST] (BUG)` を本文頭に出し、suggestion は 1/9、
リリース順の相談が2件（うち1件は PR 本文行き）混ざり、本文は断定のまま末尾に「〜と思います」を
足す形になっとった。原因はこのファイル自身にあった。build-iii の Required format が
`[<TAG>] (<CATEGORY>)` を**必須**にしており、rule 5 は `(CATEGORY)` だけ禁じて `[MUST]` を
明示的に許可していた。build-i は suggestion の有無を「判断」で済ませ、省いた理由を書かせず
Detection も無かった。inline にできん指摘を落とす手順は存在せんかった。brevity gate は
「投稿前」にだけ掛かり、kouiso が読む下書きは素通りしとった。
つまり守られてへんかったのは指示やなく、指示と逆を書いた手順書。

###### Step build-ii: Mandatory line-range re-read (for suggestion blocks)

```
For every suggestion block:
1. Read the file at the exact startLine-line range using `git show origin/<branch>:<path>`
2. List EVERY line in the range and what it contains
3. Verify: Does EVERY line in the range need to be replaced?
4. If ANY line should be preserved → adjust the range or split into multiple comments
5. Variable rename: expand the range to cover every reference in the same contiguous code
6. Non-contiguous deletions: describe them in prose — never stretch one suggestion across the gap
```

**Prohibited**: setting `startLine` / `line` from Phase 2 summaries without re-reading.

###### Step build-iii: Construct the body (memory: Review comment 文体ルール)

**Required format**:

```
<1 行で、何が起きるかを述べる>

<1-2 行で why + 修正方向>

```suggestion
<修正後の code>
```
```

**Strict rules** (validate-ghostwrite-tone.sh enforces a subset; non-conforming posts will be denied):

1. **No tag, no heading, no bracket prefix in the posted body.** Not `## [MUST]: タイトル`,
   and not an inline `[MUST]` either. The body opens with the plain sentence that says what
   breaks. `[MUST]` / `[SHOULD]` stay in the internal findings list and the HTML sheet only.
   Reason: the author reads a bracketed severity token as a machine grading them. The severity
   is already carried by what the sentence says — 「〜が開けなくなります」 outranks 「〜も検討できます」
   without a label. Rendering the label makes a colleague's note read like linter output.
   Detection: a posted body contains `[MUST]` / `[SHOULD]` / `[SUGGEST]` / `[Q]` / `[IMO]` /
   `[NITS]` anywhere = VIOLATION.
2. **PR コメント本体は標準語、ただし堅くせん** — Kansai dialect is banned, but standard Japanese
   here means *話し言葉に近い標準語*, not documentation prose. Write it the way you would say it
   to the person sitting next to you.
   - `〜になりませんか？` `〜な気がします` `〜したいなと思いました` `ここだけ気になりました`
   - avoid: `〜する必要があります` `〜すべきです` `〜が求められます` `本対応において`
   - one 🙏 or 🙇 is fine when asking for work; zero is also fine. Two or more is not.
   Detection: a body uses `〜すべき` / `〜する必要があります` / `本対応` = VIOLATION (too stiff).
3. **AI-formal 定型句 banned**: `ご対応のほど` / `ご確認のほど` / `していただけますと幸いです` / `〜してください` 連発
4. **Required 6 patterns** (memory):
   - Soft assertion: `〜したいかなと` / `〜の方が良さそう`
   - Light receipt: `助かりました` / `戻してもらえて〜`
   - Short sentence rhythm (avg 30-60 chars)
   - Restrained emoji: 🙏 max 1-2 per comment
   - Judgment-leaving phrase: `今回はやるか任せます`
   - Drop closing salutation
5. **No catalog code in the body either.** `(BUG)` `(SECURITY)` `(DESIGN-DEEP-NEST)` and every
   other category code stays out, same reasoning as rule 1. Tag and code are both triage tokens
   for the reviewer's own bookkeeping; the reviewee cannot look either one up.
   Keep both in the internal findings list; never in the posted text.
   Detection: a posted body contains `(` + UPPERCASE-with-hyphens + `)` = VIOLATION.
6. **Acknowledge author self-comments** if relevant

###### Step build-iv: Pre-post validation

| Check | Verification Method |
| --- | --- |
| Line range accuracy | Re-read `startLine` to `line`, confirm every line is intended for replacement |
| Replacement correctness | The suggestion text, when applied, produces valid code (syntax, imports, types) |
| No collateral damage | No unrelated code exists in the replacement range |
| No conflicts with other comments | Applying this suggestion does not break another suggestion |
| Consistent terminology | Variable names, type names match across all comments |
| No catalog code in body | No `(BUG)` / `(CATEGORY-CODE)` appears anywhere in the posted text |
| No tag in body | No `[MUST]` / `[SHOULD]` / `[SUGGEST]` / `[Q]` / `[IMO]` / `[NITS]` in the posted text |
| Inline-anchorable | The comment has `path` + `startLine`/`line`; unanchorable findings were dropped |
| Suggestion present or excused | Contiguous concrete fix → suggestion block; otherwise the body states why not |
| Hedge present when needed | Every finding under 90% code-confidence carries one own-fallibility sentence |
| Length limits met | Counted on this exact body (200 / 80 / 3), before showing it to kouiso |
| No Kansai dialect | All sentences in standard Japanese |
| No AI-formal phrases | None of `ご対応のほど` / `ご確認のほど` / `していただけますと幸いです` |
| ja-voice step 2 six patterns | At least 2 of the 6 patterns appear |

If ANY check fails → fix the comment before posting.

###### Step build-iv-a2: Name the total, never just the sites you happened to find

A finding that names one or more concrete locations (`getUser()`, `formatResponseUser`,
`foo.ts:42`) is an **enumeration claim**. The reviewee will fix exactly the locations named and
consider the thread closed — that is correct behaviour on their part. So the comment must carry
the denominator, not only the numerator.

Before the body is final, for every symbol / field / invariant the finding names:

1. Run a repo-wide search for it. Not the diff — the whole repo, plus any sibling repo that
   builds the same value (`grep -rn`, or the reviewed repo's own search).
2. Count the sites. Write the count into the body in one of these two forms, verbatim intent:
   - `この値を組み立てとる箇所は全部で N 箇所（<列挙>）。うち M 箇所が未対応です。`
   - `該当は1箇所だけで、他に同じ組み立てをしとる箇所は無いのを確認しました。`
3. If a site lives in another repo or outside the PR diff, still list it and mark it as such.
   A site you decline to include is still a site the reviewee needs to know exists.

**Do not name a subset without the total.** `getUser() と formatResponseUser が詰めてへん` reads
as "these are the two" — the reviewee has no way to know a third exists. Naming 2 of 3 does not
partially fix the bug; it produces a fix that looks complete and is not, and the next reviewer
re-opens the same defect one round later.

When the search is genuinely impossible in the moment (repo not cloned, tooling unavailable),
write `全件確認できてへんので、他に同じ組み立てをしとる箇所が無いか確認してもらえますか` and say
what blocked the search. Handing the enumeration over explicitly is acceptable; implying a
complete list is not.

Detection: a posted comment names ≥1 concrete location for a symbol AND states no total count
  AND does not state that the location is the only one = VIOLATION.
Detection: a follow-up round re-opens the same defect at a location the earlier comment did not
  name = VIOLATION of this step in the earlier round, recorded against that round.
Detection: the finding's own evidence lists more sites than the posted body does = VIOLATION.

Origin: 2026-07-30 kouiso 「レビュイーはその2箇所をきっちり直した。でも同じ値を組み立てる経路は
3箇所あって、チャット一覧の分が名指しから漏れとった。だから直らん。→ コレ最悪なので次絶対
起きないように防いで欲しいです」。example-org/example-app-api#1483 で `isPrivate` を詰めてへん箇所を
2つだけ名指しし、3箇所目（chat の生SQL経路）を列挙せんかった。レビュイーは名指しされた2箇所を
直し、3箇所目が残ってレビューが1往復増えた。§2a dimension 3 の "search ALL callers" は
指摘を**見つける**側にだけ在って、**投稿する本文**に総数を書かせる手順が無かった。

###### Step build-iv-b: Comment length ceiling (measurable)

One comment = 1 heading line + at most 2 body paragraphs + an optional suggestion block.
Each paragraph is at most 2 sentences. Nothing else goes in: no history of what was tried,
no restatement, no closing pleasantry, no second phrasing of the same point.

Write the fix direction as `〜したいです` / `〜に揃えたいです` and stop there. If a point needs
a third paragraph, it is two findings — split it, or drop the weaker half.

Detection: a posted comment has more than 2 body paragraphs, or any paragraph over 2 sentences = VIOLATION.
Detection: a comment restates a point already made in the same comment = VIOLATION.

###### Step build-iv-c: Name the PR, not just the number

Every user-facing report, HTML sheet, and chat summary about a review MUST identify each PR as
**repo + #number + PR title** on first mention, e.g.
`example-app-api#1483 — feat: 女性プロフィール写真の2枚目以降をポイント消費で閲覧可能にする`.
A bare `api#1483` or `#1483` is not enough: kouiso runs several PR reviews at once, and a number
alone forces a lookup to remember which feature it is.

Fetch the titles with `gh pr view <n> --repo <owner>/<repo> --json number,title` in Phase 1 and
carry them into every artifact. Same rule for the linked PBI/SBI.

Detection: a report/HTML/summary mentions a PR by number without its title on first mention = VIOLATION.

###### Step build-v: One consolidated HTML review sheet (mandatory before 4a-post)

ONE HTML page per review, then `SendUserFile` (`display: "render"`).
Never split one review across two pages. A tool success response is NOT receipt — only
kouiso's own words about the content are.

**Canonical layout: `${CLAUDE_SKILL_DIR}/assets/review-sheet-v4.html`.**
Reuse its `<style>` block and class names as-is. v4 is the version kouiso approved verbatim
(2026-07-30, 「おーわかりやすい。次からコレ徹底して」) — it added the PBI attribution layer to v3.
v3 in turn replaced an earlier 9-section skeleton that kouiso rejected as unreadable across two
sessions (2026-07-28). Do not reintroduce that skeleton's parts: no upfront glossary wall,
no weight-grouped headings, no confidence block at the bottom of the page.

**Order on the page. Five zones, nothing before zone 1.**

1. **First viewport — the decision.** `.lede` = one-line 結論 (Approve するのか下書きに
   留めるのか) + why, in ≤3 lines. `.src` = `owner/repo#N` + feature name + branch + 規模 +
   照合した head SHA. A bare `#1483` is never enough.
   When findings concentrate in one PBI, say so in the `.lede` with the count
   (e.g.「9件のうち8件が PBI #1817 に集中しとる」) — that concentration is the single most
   decision-changing fact on the page and must not be left for kouiso to infer from the list.
   Immediately below: the `.conf` pair (§confidence) and the `.closer` line.
   kouiso must be able to decide without scrolling.
2. **PBI attribution.** Two parts, both mandatory whenever the review spans more than one PR:
   - a `table.ap` titled 「N個のPBIと、ぶら下がるPR」 with columns
     `PBI（バッジ + 一行タイトル）` / `ぶら下がるPR（SBI番号付き）` / `止める指摘の件数`.
   - the Approve-可否 `table.ap` carries a leading `PBI` column and its rows are **ordered so
     that PRs of the same PBI sit adjacent**.
   Every PBI gets one `.pbi` colour class (`p<番号>`) used consistently on every appearance.
   BECAUSE kouiso reviews several PBIs at once; a sheet that lists PRs without their parent PBI
   forces a lookup per row to remember which feature is at stake.
3. **`.idx` — every finding as one clickable line, grouped by PBI.** Precede each group with a
   `.pbihead` (`.pbi` badge + PBI one-line title + 件数). A PBI with zero findings still gets a
   `.pbihead` saying so — its absence reads as "not reviewed" rather than "clean".
   Each line: `丸番号` + one-line title + 種別 (`別コメント` / `レビュー本文` / `質問` /
   `SUGGEST` / `差し替え`). Nothing else. This is the scan surface; it replaces both the count
   row and the weight-grouped headings.
4. **One `<article>` per finding, in `.idx` order.** First element inside the article is its
   `.pbi` badge on its own line — the finding must be attributable to a PBI without scrolling
   back to the index. Then `h3` = 丸番号 + one-line title.
   `.at` = `<file>:<line>` + where it will be posted. Then a `dl` of exactly three rows —
   `どうなる` / `なぜ` / `どうする` — then the `.pc` confidence row, then a `<details>`
   holding `投稿する文面` verbatim in `<pre>`. When no suggestion block is attached, say why
   inside that details.
   Nothing outside those elements. A labelled standalone `<p>` bolted on below the `dl`
   repeats it and is banned.
5. **`どこまで調べたか`** — collapsed `<details>`: what was fetched and read (PBI/SBI bodies,
   comment counts, diffs, logs) and the adversarial-review rounds.

**Confidence: two numbers, both of them numeric, both above the findings.**
The `.conf` pair carries `コードを読んで言える確信度 NN%` and
`実機の見え方を含めた確信度 NN%`, each with a one-line 根拠, then `.closer` =
`実機込みを 100% にするには: <the exact check>` plus the blocker if one exists.
Per finding, `.pc` repeats the same split as chips: `コードだけ NN%` / `実機込み NN%` +
what specifically stays unmeasured. Never blend the layers into one number, and never leave
either layer without a number — `未測` alone is not a confidence value.
A finding whose two numbers are equal is fine (nothing about it depends on runtime).

**The chain is the point; the zones only hold it.** Every finding and the page as a whole
carry `結論（どうなる）` → `なぜ（結果へつながる機構）` → `どうする` → `確信度` →
`100%にするには`, in that order. A finding that states a mechanism without naming what
breaks, or names a fix without the mechanism, is incomplete — do not put it on the page.

**Plain Japanese at point of use, never as a glossary.** Per `rules/communication.md` Rule 0
each term is translated inline in parentheses where it first appears in a finding. An upfront
list of terms is banned: it forces kouiso to read definitions for findings not yet seen.

Before shipping, apply the deletion test (rules/communication.md Rule 9) to every line: a
line whose removal does not change what kouiso does next is deleted, not shortened. A line
that restates what the `投稿する文面` already says fails that test.

Body copy on the page is Kansai/casual (it is chat-facing). The comment bodies inside
`<pre>` stay 標準語 per Step build-iii.

**Merge-readiness per PR is mandatory, and it is a separate question from Approve.**
The Approve-可否 table carries a `この指摘を全部直せばマージできるか` column with one of:
- `はい` — every blocker is a code change inside this PR.
- `いいえ` — name what does not close by editing this PR: a sibling repo with no counterpart PR,
  a release-order gate, a spec decision owed by PM, or a dependency on another PR merging first.
- `はい（ただし<PR>のマージが先）` — closes by code, but only after a named PR lands.

`いいえ` is for reasons that survive Phase 4c's three probes. A red `reviewDecision`, a failing
check, or a stale Approve is **never** a `いいえ` on its own — run the probes, and if nothing gates
the merge, the cell is `はい` and those values go in the separate 「赤いけど止めてへん状態」 table.
Writing `いいえ` from a flag sends the author chasing a gate that does not exist.

When any row is `いいえ`, the `.lede` says so with the PR name. Never let a reader infer
"fix these and ship" from a MUST list — that inference is the default and it is often wrong.
Also state the recommended merge order once, as its own line, whenever the review spans 2+ PRs.
BECAUSE the reviewee plans their work from this answer. Leaving it out makes them fix everything,
re-request review, and only then discover the PR still cannot merge — a full wasted round.

Detection: the Approve table has no merge-readiness column = VIOLATION.
Detection: a row is `いいえ` AND the `.lede` does not name it = VIOLATION.
Detection: the review spans 2+ PRs AND no recommended merge order line exists = VIOLATION.
Detection: the page is missing any of the 5 zones above, or reorders them = VIOLATION.
Detection: the review spans 2+ PRs AND the page has no PBI→PR table = VIOLATION.
Detection: the Approve-可否 table has no PBI column, or same-PBI rows are not adjacent = VIOLATION.
Detection: `.idx` is one flat list instead of PBI-grouped `.pbihead` sections = VIOLATION.
Detection: an `<article>` carries no `.pbi` badge = VIOLATION.
Detection: a PBI in scope has zero findings AND no `.pbihead` saying so = VIOLATION
  (silence reads as "not reviewed", not "clean").
Detection: findings concentrate in one PBI (≥60% of the total) AND the `.lede` does not state
  that concentration with its count = VIOLATION.
Detection: either confidence layer is missing a numeric percentage = VIOLATION.
Detection: 確信度 is given as a single blended number = VIOLATION.
Detection: the confidence pair sits below the findings instead of the first viewport = VIOLATION.
Detection: the page carries an upfront glossary section = VIOLATION.
Detection: a finding carries no `.pc` per-finding confidence row = VIOLATION.
Detection: more than one HTML artifact was produced for the same review = VIOLATION.

**指摘の番号は参照名。一度付けたら最後まで動かさへん。**
改版で指摘を落としても、残った指摘の丸番号はそのまま据え置く。欠番が出てええ。
①〜⑳を詰め直すと、前の版で読んだ「⑲」が別の指摘を指すようになり、
**同意してへんものが消えたように見える**。番号は順序やのうて名前や。

落とした番号は、末尾の折りたたみに「⑲は解決済み」と1行だけ残す。
新しく足す指摘は、使っとる最大の番号の次から振る（欠番は埋めへん）。

Detection: 前の版に在った丸番号が、後の版で別の指摘に付いとる = VIOLATION。
Detection: 改版で件数が減った AND 残った指摘の番号が詰め直されとる = VIOLATION。

Origin: 2026-08-25 4PRのレビューで21件→15件→14件→13件と3回改版し、毎回①から
詰め直した。指示者「まる19,20,21がまだ同意してないのに資料から消えちゃった」。
実際は消えてへんくて別番号へ移っとっただけ。番号を参照名として扱ってへんかった。

Detection: a PR is named by number without repo + title/feature on first mention = VIOLATION.

### Phase 3f — 帳票の敵対レビュー（分かりやすさ・省略禁止）

`sheet-preflight.py` は形が揃っとるかしか見ん。**中身が伝わるかは別の目に見せる。**
build-v の帳票が出来たら、送る前に独立したレビュアーへ渡す。Reviewer-A は新しく呼んだ
読み取り専用の Claude subagent、Reviewer-B は Codex（skill `codex-delegation`）。Devin と Grok は使わん（kouiso 2026-11-10）。これは build-v の帳票のレビュアーの話で、公開リポジトリの Devin Review の指摘を入力として読む運用（2d 冒頭）とは別。
片方が落ちとる時は生きとる方で2本走らせ、「同一ベンダー2本＝独立性は担保できず」と明記する。

レビュアーに渡すプロンプト（英語・帳票のHTMLを全文貼る）:

```
You are reading a code review sheet. You joined this project TODAY and know nothing about it:
not the product, not the codebase, not the tickets.

For EACH finding, answer these five questions using ONLY the sheet:
  Q1. What breaks for a user? (one sentence, concrete)
  Q2. Where is it, and what is that file/function for?
  Q3. Why is this wrong rather than intentional? What evidence is shown?
  Q4. What is the reader supposed to DO next?
  Q5. Which words did you have to guess the meaning of?

Then answer:
  Q6. Which finding would you have skipped because you could not follow it?
  Q7. Is any figure decorative rather than load-bearing? Name it.

Output format:
CLARITY-REVIEW ROUND N:
- f<id> Q1:<answer or CANNOT-TELL> Q2:<...> Q3:<...> Q4:<...> Q5:<words>
UNREADABLE: <finding ids where any answer is CANNOT-TELL>
GUESSED-WORDS: <every word from Q5, deduped>
VERDICT: <readable / N findings unreadable>
```

判定と直し方:

- `UNREADABLE` が1件でも在れば、その card を**書き直して再走**。説明を足すんやのうて、
  図を描き直す。文章を増やして通したら意味が無い
- `GUESSED-WORDS` に出た語は、その card の `<dt>用語</dt>` に1行で開く。
  レビュアーが推測した語＝磯貝さんも推測する語や
- `Q6` で飛ばされた card は、指摘としては死んどる。図と1文を作り直す
- `Q7` で飾りと言われた図は、載っとる情報が0＝消して描き直す

`UNREADABLE` が0、`Q6` が「無し」になるまでラウンドを回す。最大3ラウンドで、
それでも残るなら**その card を落とす**（伝わらん指摘を送るのは磯貝さんの時間を使うだけ）。

送付時の報告に1行入れる:
`帳票の敵対レビュー: <ラウンド数>周 / 書き直した card <N>件 / 用語を足した語 <N>語`

Detection: 帳票を SendUserFile した AND `CLARITY-REVIEW` の出力が残ってへん = VIOLATION。
Detection: `UNREADABLE` が在る状態で送った = VIOLATION。
Detection: レビュアーの出力が空やのに「readable」として送った = 検証詐欺（撮り直す）。

Origin: 2026-08-25 — 帳票が「html上に文字をいっぱい書いてるだけ」になっとり、磯貝さんが
1件ずつ「言ってる意味がまだわかんない」と聞き返す形になった。指摘の正しさだけ見て、
伝わるかを別の目で確かめてへんかった。「レビューと同じかそれ以上に労力を割いて本気で
資料を分かりやすく作って欲しい」。

**Step build-v.1 — Pre-send gate (mandatory, before every SendUserFile of this page,
including re-sends after an edit).** Run:

```bash
python3 ${CLAUDE_SKILL_DIR}/assets/sheet-preflight.py <sheet.html> \
  --refs <refs.txt> --fetched ~/.claude/state/review-pr/<owner>__<repo>__<num>.fetched
```

終了コード 0 でなければ送らん。直して、同じスクリプトを掛け直す。目視で通さん。
The gate covers: cross-location count agreement inside the page, the four per-comment
posting rules (build-v.3), and every spec URL the PR points at having actually been fetched.

Detection: SendUserFile した AND 直近の編集以降に sheet-preflight.py が exit 0 で通ってへん = VIOLATION
Detection: a finding exists in the underlying analysis but is absent from every on-page
location AND the page was sent = VIOLATION.

**Step build-v.2 — Source-vs-page count check (mandatory, separate from build-v.1).**
build-v.1 only proves the page agrees with itself; it cannot catch a finding that was never
transcribed onto the page in the first place, because a number nothing points at cannot be
internally inconsistent. This happened once in the 2026-07-30 session in addition to the three
build-v.1-class drifts: two SHOULD findings (`native-1958-breaking-02`, `new-scope-01`) existed
in the working findings file but were never copied into any HTML table, row, or card — the page
was self-consistent and still wrong, because it was consistently missing two items.

Before every send, count severity-tagged bullets (`[MUST]`/`[SHOULD]`/`[判断待ち]` or equivalent)
per PR in the working findings source, and count the matching `<article>`/row entries per PR on
the page. The two counts must match per PR, not just in aggregate — an aggregate match can hide
one PR being short by N and another being long by N.

```python
import re
src = open('<the findings source file, e.g. FINDINGS.md>').read()
html = open('<the html file just written>').read()
# per-PR bullet count in source (adjust the PR-id regex to the source's own naming)
for pr in ['<pr1>', '<pr2>', '...']:
    section = re.search(r'## .*%s.*?(?=\n## |\Z)' % re.escape(pr), src, re.S)
    src_n = len(re.findall(r'^\- [\w.-]+ \[(MUST|SHOULD)\]', section.group(0), re.M)) if section else None
    html_n = len(re.findall(r'<span class="k">%s</span>' % re.escape(pr), html))
    print(pr, 'source=%s html=%s' % (src_n, html_n), 'OK' if src_n == html_n else 'MISMATCH')
```

A mismatch means findings were dropped during transcription, not that the source over-counted —
verify by reading the missing bullet before assuming the source is wrong.

**Which source to count against, verified 2026-07-30 by actually running this against a real
multi-round findings file.** Counting against the raw first-pass findings file directly (e.g. the
initial `FINDINGS.md` before arbitration) gives a wrong number when the review went through
several rounds (raw pass → Devin round → severity downgrades → late additions scattered under
headings like `追加`, `H.`, `I.`, `J.`) — the raw per-PR section misses later additions or still
counts findings a later round downgraded out of MUST/SHOULD. **Do not count against that file.**
Count against the structured post-arbitration list you already have in hand at build-v time (the
same per-finding records the cards themselves are generated from — e.g. a `cards` list keyed by
`(pbi, pr, severity)`), not the prose source file. That list already reflects every round of
correction, so a straight per-`(pbi, pr)` tally against it is correct with no source-format
workaround needed. Verified 2026-07-30: run against the raw file → 3 different wrong counts across
3 attempts; run against the post-arbitration `cards` list → 6/6 PRs matched on the first attempt.

Detection: the page was sent AND this per-PR source-count comparison was not run since the
findings source was last read = VIOLATION.
Detection: source count and page count disagree for any PR AND the page was sent anyway = VIOLATION.

**Step build-v.3 — Per-comment posting-rule check.** Four rules, checked mechanically by
`sheet-preflight.py`: (1) inline-only — a finding with no diff-line anchor is not posted,
(2) a single-location fix of ≤10 lines carries a `suggestion` block and the `修正案つき` tag
agrees with it, (3) a card under 90% confidence carries fallible framing inside the body,
(4) prose stays under ~350 chars, casual standard Japanese, 🙏 at most once.

Origin: 2026-07-30 kouiso — 「フランクにするのと簡潔単純明快にするのと、suggestion入れられるところには
suggestionいれるのと、インラインコメントにできないやつは基本的にはupしないのと、90%以下のときは保険にする
って言うルール守ってなくない？」. All four were already stated (some in earlier skill prose) and still
missed, so they move from prose the model is trusted to recall into a pre-send script that fails loudly.

Origin: 2026-07-30 kouiso — after the fourth recurrence of this exact pattern in one session,
「今回みたいな超ストレスになるようなことは二度と止めて欲しいです」「これはあなたのミスです」.
Each prior fix was reactive (kouiso found the gap, then it was patched) instead of a check run
before showing the page. This step makes the check itself mandatory and unconditional, not
contingent on kouiso noticing.

Origin: 2026-07-28 kouiso 指示 — 「このフォーマット見づらいから止めてほしい。一から作り直して
ほしいのと、確信度とコード上だけの確信度がない」。直前の9節スケルトンは同日に別セッションでも
見づらいと言われており、2セッション連続の差し戻しで廃止した。旧版の失敗は3点: 用語9件の壁を
指摘より前に置いた / 確信度をページ末尾に置いて数値が片方しか無かった / MUST0件やのに
「重い2件」という重さ見出しを付けて分類が結論と食い違った。

##### 4a-post: Post one at a time with kouiso approval

**Step 0 — Pre-post SHA drift check (mandatory)**:

```bash
gh pr view <PR_NUMBER> --repo <OWNER/REPO> --json headRefOid
```

Compare against the `headRefOid` captured in Phase 1. If different: the PR head moved while we were
building comments, so re-fetch the diff, re-run Phase 3 + 4a-build against it, and report in one
line — `head が <old>→<new> に動いたので作り直した`. Ask kouiso only when the new diff no longer
contains the file the finding points at.

If SHA matches → proceed.

**Step 0.5 — Approval preconditions (run BEFORE the first Present; all three, in order)**:

Asking for approval without these is the failure this step exists to stop: the verbatim
comment bodies were shown, and that was treated as having explained them.

| # | Precondition | Done when |
| --- | --- | --- |
| a | **Self-closable uncertainty is closed first.** Walk the finding list and ask per finding: "can I settle this with a tool I already have (docs, code read, API, grep)?" If yes → settle it now and restate the finding as a fact. Never carry it into the approval turn as a question, and never offer "shall I go measure it?" as an option — that hands kouiso a task that is Claude's. | Every remaining open item genuinely needs a device / a human decision / information only kouiso holds |
| b | **Plain-Japanese explanation exists, in the ONE sheet Step build-v mandates.** Per `~/.claude/rules/communication.md` Rule 0, every technical term gets an inline Japanese translation where it first appears in a finding — never collected into an upfront glossary. Confidence follows **Step build-v §confidence**: two numeric layers (`コードを読んで言える確信度 NN%` / `実機の見え方を含めた確信度 NN%` + `実機込みを 100% にするには:`), in the first viewport, and repeated per finding as `.pc` chips. That form is what satisfies Rule 1A-2 here — never blend the layers, and never leave one of them without a number. This row authorizes no second artifact and no chat-prose substitute. Each finding states **what breaks**, not just what the code does. | kouiso could decide without opening the diff |
| c | **The artifact is actually reachable.** Deliver it with `SendUserFile` (a bare path is not clickable). If several artifacts sit in the same output directory, name the exact filename so kouiso is not left choosing. | kouiso has the file, identified unambiguously |

Then, for each built comment:

1. **Present** the full comment content in chat — the verbatim bodies, IN ADDITION TO Step 0.5b's explanation, never instead of it
2. **Wait** for kouiso to say OK, request modifications, or skip
3. **Post**:
   - New thread: GraphQL `addPullRequestReviewThread`
   - Reply to existing bot thread (from Phase 3b.5): REST `POST /repos/<O>/<R>/pulls/<N>/comments/<COMMENT_ID>/replies` with `@<author>` mention
4. **Compressed re-display**: `投稿済み: [<TAG>] <1 行 title> — <thread URL>`. Full body re-display happens only at session end (`投稿済み一覧:`).
5. **Confirm** the post succeeded and provide the PR URL

When kouiso says "post all remaining":

1. Present ALL remaining comments at once
2. Wait for kouiso approval
3. Post sequentially using the EXACT content from build phase
4. Report completion with total count + `投稿済み一覧:` numbered list of all posted bodies

**Post-post verification**: After all comments are posted, fetch the pending review comments via GraphQL and verify the count matches the approved list. No content review needed.

#### Phase 4b — Approve sub-flow (when MUST = 0 AND SHOULD = 0 AND kouiso chose "Approve")

1. **LGTM image fetch** (3-tier fallback):
   - Tier 1: `WebFetch(url="https://lgtmeow.com/", prompt="Extract one LGTM cat image URL in the form https://lgtm-images.lgtmeow.com/<date>/<uuid>.webp. Return only the URL, nothing else.")`
   - Tier 2: if Tier 1 returns no URL or returns prose instead, use `Bash`: `curl -sL https://lgtmeow.com/ | grep -oE 'https://lgtm-images\.lgtmeow\.com/[^"'\'']+\.(webp|png|jpg|gif)' | head -1`
   - Tier 3: if both fail, AskUserQuestion → ask kouiso for an image URL or to proceed without image.
   
   Retry once on transient failure per tier.
2. **Approve body construction — image only, zero prose**:
   ```markdown
   ![LGTM](<image-url>)
   ```
   The body is exactly one image markdown line. No `LGTM 🙏`, no summary of what was
   verified, no follow-up request, no emoji line, no blank-line-separated sentence.
   Anything the reviewee must act on belongs in an inline comment or a separate issue,
   never in an Approve body.
3. **Image fetch failure fallback**: If both attempts fail, AskUserQuestion in plain Japanese: `lgtmeow.com から画像取れんかった。画像無しで本文だけで Approve していい？` — kouiso decision required.
4. **Kouiso final approval gate**: Present the constructed body in chat and ask explicit OK before any GitHub call.
5. **Post as pending review body**: GraphQL `addPullRequestReview` with `event: PENDING` and `body: <approve_body>`. Do NOT pass `event: APPROVE` — submit is kouiso's job (Phase 6).
6. **Confirm**: report the PR URL and re-display the body verbatim.

**Prohibited in 4b**:
- `gh pr review --approve` direct execution (violates `prohibitions-core-github.md` §1.1)
- ANY non-image text in the Approve body — kudos, verification summary, follow-up
  request, `LGTM 🙏`. The body is the image markdown line and nothing else.
  Check it yourself before posting (the hook was removed 2026-11-17).
- Skipping kouiso final approval gate

### Phase 4c: Merge-readiness by evidence, never by flags

Whenever asked whether a PR can merge, or what still blocks it, the answer comes from the actual
state at the current head. `isResolved` is a button someone did or did not press, and an author's
「修正しました」 is a claim. Neither is evidence. Reporting a thread as blocking because its flag is
open is the same failure as reporting a PR as done because CI is green.

For every unresolved thread, produce one row:

| thread | 作者の返信 | head の現物 | 判定 |
|---|---|---|---|
| `<path>:<line>` 1行要約 | あり / なし | 確認したコマンドと結果 | 解消済み(resolve可) / 未対応 / 仕様確認のみ |

- 返信で「直した」と言っている項目は、`git show <head>:<path>` か実行結果でその変更を目で見る。
  見ていない項目を「対応済み」と書かない。
- 返信が無く現物も変わっていない項目だけが「未対応」。
- コード変更を伴わない仕様確認の返信は、その旨を書いて未対応に数えない。
- bot の指摘も同じ扱い。bot が古い head を見て出した指摘は、現在の head で再確認して落とす。
- マージ可否は `mergeable` の一語で答えない。GitHub の値とローカルの `git merge-tree` を両方見て、
  食い違ったらその食い違いを報告する。GitHub 側の計算は stale になる。

**赤い表示は状態であって、止める仕組みやない。** `reviewDecision: CHANGES_REQUESTED`、
赤いチェック、`mergeStateStatus: UNSTABLE`、head より古い Approve — どれも値であって、
マージを止める条件かどうかは別に確かめて初めて分かる。値を見て「通らん」と書くのは、
`isResolved` を見て「未対応」と書くのと同じ誤りや。確かめる前に「詰まり」「ブロッカー」
「マージへの一手」と呼ぶな。

止める仕組みを探す3手（3つとも走らせてから可否を言う）:

```bash
gh api repos/<O>/<R>/rulesets                                    # 空なら1本も無い
gh api "repos/<O>/<R>/branches/<base をURLエンコード>/protection"    # 404 なら保護なし
gh pr list --repo <O>/<R> --state merged --limit 5 --json number,reviewDecision,baseRefName
```

3手目が要る理由: 設定が権限で 404 になる場合でも、同じ base へ `CHANGES_REQUESTED` の
ままマージされた実例が1件あれば、それが止めてへん証拠になる。`mergeable_state` は
`blocked` だけが「押せん」で、`unstable` は赤いチェックがあるだけの警告や。

帳票では**この2つを別の表に置く**。混ぜると読み手は赤い行を全部ブロッカーと読む。

| 置き場所 | 何を入れるか |
|---|---|
| 「止める仕組みを探した結果」 | 上の3手の出力。無ければ「無い」と先に書く |
| 「赤いけど止めてへん状態」 | CHANGES_REQUESTED / 赤いチェック / UNSTABLE / 古い Approve。赤く塗らん |

Detection: マージ可否を答えた AND 上の3手の出力が報告に無い = VIOLATION。
Detection: `reviewDecision` か失敗チェックを「詰まり」「ブロッカー」「必要」と書いた
  AND それが必須設定であることを示してへん = VIOLATION。
Detection: 帳票で赤いけど止めてへん状態を、止める仕組みと同じ表に並べた = VIOLATION。

Origin: 2026-08-25 example-org/example-web#3471。`CHANGES_REQUESTED` と赤い Vercel を
「詰まり2つ」として帳票の1つの表に赤字で並べ、`.lede` に「マージは今まだ通らん」、
Approve 可否の列に「いいえ」と書いた。実際は rulesets が空・保護が 404・直近の #3498 が
CHANGES_REQUESTED のままマージ済みで、何も止めてへんかった。Phase 4c はこの時すでに
存在して「フラグやのうて現物」と書いてあり、スレッドの解消判定には当てたのに
`reviewDecision` とチェックには当てんかった。条文が無かったんやのうて、適用範囲が
スレッドだけに読めた。kouiso「そういう意味だとさっきの資料の書き方はすごく紛らわしい」。

### Phase 5: Post-post drift check

After all comments / Approve body are posted:

1. **Head SHA drift check**: re-fetch `headRefOid` and compare to Phase 1 value. If different, the
   PR head moved AFTER posting: re-fetch the diff, rebuild the affected comments, delete the posted
   ones that no longer land on an existing line and re-post them, and report in one line
   `head が <old>→<new> に動いたので <N> 件を貼り直した`. Ask kouiso only when the new diff no
   longer contains the file at all.
2. **Existing-draft reconciliation**: confirm Phase 3c handling (残置 / 書換 / 削除) was executed correctly via GraphQL re-fetch

Fix any issues immediately (update or delete+recreate).

### Phase 6: Kouiso Submits

**Submit is kouiso's job, NOT AI's**. AI never auto-submits.

When kouiso says "submit" (memory: Submit 運用):

1. **Immediate simple action — no confirmation roundtrip**
2. Execute GraphQL `submitPullRequestReview` with the appropriate event (`REQUEST_CHANGES` if MUST/SHOULD present, `APPROVE` if Phase 4b path was chosen)
3. Report success + PR URL

When kouiso submits from GitHub UI directly (the common path): no AI action needed.

If kouiso has NOT said "submit", remind once at end of Phase 5:

> GitHub の Files changed タブで確認して、問題なければ Submit してな！

---

投稿本文の規約は Step build-iii が唯一の正本。タグもカテゴリコードも本文に出さん。

---

## API Reference

All API calls use GraphQL via `gh api graphql`. See `prompt/skills/github-pending-review.md` for examples of:

- Checking for existing pending reviews
- Adding comments with `addPullRequestReviewThread`
- Adding the Approve body with `addPullRequestReview` (`event: PENDING`)
- Replying to existing threads with REST `/pulls/<N>/comments/<COMMENT_ID>/replies`
- Updating comments with `updatePullRequestReviewComment`
- Deleting comments with `deletePullRequestReviewComment`
- Submitting the review with `submitPullRequestReview` (kouiso-instructed only)

---

## CodeRabbit & Bot Thread Handling

Phase 3b.5 generalizes the duplicate filter to **all bots and human reviewers**. The CodeRabbit-specific rules below remain as a concrete template:

### 1. Reply to existing bot threads

When CodeRabbit (or any review bot) has posted unresolved inline comments overlapping with your finding, reply to that thread instead of creating a new one.

- Fetch all comments in Phase 1
- Identify bot comments by author login (`coderabbitai[bot]`, `github-actions[bot]`, etc.)
- Skip resolved threads (treat as new finding instead)
- Reply via REST: `gh api -X POST /repos/<OWNER>/<REPO>/pulls/<PR_NUMBER>/comments/<COMMENT_ID>/replies -f body="..."`

### 2. Mention the PR author in the reply

`@username` so they receive a notification.

### 3. Remind the author to reply to the bot

If the bot thread has no reply from the PR author yet:

> CodeRabbit のコメントも人間のレビュワーと同じように、スレッドで返信いただけると助かります。対応するなら「修正しました」、対応しないなら理由を一言添えてもらえれば OK です。

### 4. Summarize the bot's point

Include a brief summary so the author does not need to re-read the original comment.

---

## Important Rules (memory anchors)

These are pointers back to memory / rules — full details live in the linked sources, not here.

- **PR comment body rules** → Step build-iii (this file). Hook `~/.claude/hooks/validate-ghostwrite-tone.sh` enforces.
- **Finding adoption (3-axis AND)** → memory: "Finding 採用基準". Catalog hit alone is insufficient.
- **Existing-draft black-box handling** → memory: "既存 draft への first-pass 原則". AI autonomous, no kouiso confirmation.
- **Coverage Report format** → memory: "Spec Fetch Coverage Report". Verbatim markdown table required.
- **Trial-and-error before kouiso copy-paste** → memory: "取得失敗時の trial-and-error". Failure = my approach is wrong.
- **Sticky unresolved-blocker banner** → memory: "未解決ブロッカーの粘着提示". Prepend banner to every report until kouiso decides.
- **Submit operation** → memory: "Submit 運用". Immediate simple action, no roundtrip.
- **Scope filter** → memory: "レビュー scope 決定". Draft / Approved / non-Code-Review status → exclude.
- **Recursive spec fetch incl. path references** → memory: "仕様再帰の対象範囲". Recurse ≥ 2 levels until zero new URLs/paths.
- **GitHub writes** → `prohibitions-core-github.md` §1.1: kouiso verbatim approval per write.
- **Catalog severity** → 「レビュー基準 — 判断の物差し」節（このファイル内）の Severity Tags / Severity Decision Tree。
- **AskUserQuestion plain Japanese** → `prohibitions-core-behavior.md` §1.11. Hook `validate-askuserquestion-plain-japanese.sh` enforces.
- **One-shot accuracy** → Core Principle above. Post-hoc corrections are process failures.

---

## Appendix A — 観点ごとの具体チェックリスト（旧 /review-pr のチェックリストを吸収）

Phase 2 の6観点は、このリストを当てて具体化する。観点名だけでは何を見るか決まらんので、
subagent へ渡す prompt にはこの節を貼る。

### コード品質・アンチパターン

### アンチパターン検出

以下のアンチパターンを発見したら**必ず指摘**：

1. **TypeScript/JavaScript**
   - `any`型の使用（型安全性の放棄）
   - `as`による型アサーション（型ユーティリティで解決すべき）
   - ネストが深すぎる条件分岐（早期リターンで解決）
   - マジックナンバー・マジックストリング（定数化すべき）
   - 同じ処理の重複（共通化・抽象化すべき）

2. **React/React Native**
   - 不要な再レンダリングを引き起こす実装
   - useEffect内での依存配列の不備
   - 状態管理の不適切な設計（props drilling等）
   - インラインスタイルの乱用

3. **バックエンド（NestJS/Prisma）**
   - N+1クエリ（`include`や`select`で解決）
   - トランザクション漏れ（複数DB操作の整合性）
   - エラーハンドリングの不備（握り潰し等）
   - 環境変数の直接参照（DIやConfigServiceを使うべき）

4. **セキュリティ**
   - 機密情報のハードコーディング
   - 入力値のバリデーション不足
   - SQLインジェクション・XSSの脆弱性
   - 認証・認可チェックの漏れ

### 後方互換・リリース順チェック（旧クライアント影響）

サーバー側の契約変更を含む差分では**必ず**確認：

1. **旧クライアント破壊の検知** - GraphQLフィールド/enum の削除・リネーム、既存フィールドの挙動変更、RESTレスポンスキーの削除、必須化・バリデーション強化が、まだ更新していない既リリースアプリを壊さないか
2. **該当シグナルがあれば** skill `old-client-impact-merge-guard` を読み込んで判定する（MUST級。このファイルの「レビュー基準 — 判断の物差し」節、MUST の d 項に対応）
3. **リリース順の指摘** - API先行デプロイで旧アプリの体験が壊れる場合は、`@deprecated`+安全な値の維持、クライアントバージョン出し分け、強制update後の有効化などの代替をコメントで提案する

### より良い実装の提案

1. **可読性向上**: 命名改善、処理分割、早期リターン
2. **パフォーマンス向上**: 不要計算削除、メモ化、クエリ最適化
3. **保守性向上**: テスト容易性、拡張性、既存パターン準拠

### コメント・差分の品質

### コメント粒度チェック

PRの差分に含まれるコメントを全てチェックし、以下に該当するものは**削除を提案**：

1. **自明なコメント（What）** - 関数名・変数名で自明な処理の説明
2. **削除対象の判断基準** - 「このコメントを消したら、コードの意図が分からなくなるか？」 → NOなら削除
3. **残すべきコメント** - 非自明な意図・理由（Why）の説明、外部要因による制約の説明、警告・注意事項

### 不必要な差分チェック

1. **スコープ外の変更** - Issue/PRの目的と関係ない変更
2. **余計なフォーマット変更** - 目的と無関係なインデント変更
3. **不要なコードの追加** - 使われていないimport、変数、console.log

Origin: 2026-07-30 kouiso 「review--pendingじゃなくて review-pr ってskillじゃなかった？
重複しているスキル名なら統一したいな」→「1で吸収の方向に」。
同じ「PRをレビューする」行為に規約が2ファイルあり、改善が片方にしか入らん状態やった。

## Inline posting is mandatory (kouiso personal, every repo)
Every reviewer round has a poster step: findings are posted to the PR's Files changed as inline comments (`POST /pulls/{n}/reviews`, `comments[]` with path/line, `event=COMMENT`, one call per round; findings on lines outside the diff go in the review body, not comments[] (one out-of-range entry makes the whole call fail with 422)), as a human reviewer would. A reviewer that only returns findings (JSON) to an orchestrator is not a review unless the caller posts them inline. Fixes are answered in the inline threads, never silently. This applies to every PR review, hand-written Workflows included, not only when this skill or a repo code-review skill runs. A script or prompt must contain `POST /pulls/{n}/reviews` with `comments`, or the literal line `inline-post: caller`. Check it yourself before launch (the hook was removed 2026-11-17). Origin: 2026-10-28 kouiso, a Workflow posted only a final LGTM.
