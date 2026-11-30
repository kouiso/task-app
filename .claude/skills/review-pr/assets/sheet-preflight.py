#!/usr/bin/env python3
"""Pre-send gate for the review sheet.

Usage:
    python3 sheet-preflight.py <sheet.html> [--refs refs.txt] [--fetched state.fetched]

Checks, in order:
  1. Cross-location counts inside the page agree (build-v.1).
  2. Every card obeys the four per-comment posting rules (build-v.3).
  2b. Every finding carries a visible MUST / SHOULD / SUGGEST badge in BOTH its index
      row and its card heading, and the two agree. Aggregate counts in the lede are not
      enough: the reader must be able to point at the blocker.
  3. Every reference URL discovered in the PR body / linked issues (--refs) was actually
     fetched during Phase 1a/1b (--fetched).

Exit code 0 = safe to SendUserFile. Anything else = do not send.
"""

import argparse
import re
import sys


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def check_counts(html):
    """build-v.1 — every declared N件 must match the collection it labels."""
    problems = []
    declared = re.findall(r"(PBI #\d+[^<]*?)(\d+)件", html)
    actual_cards = len(re.findall(r'<article id="f\d+">', html))
    actual_idx = html.count('<li><a href="#f')
    actual_rows = len(re.findall(r'<tr><td class="tg', html))

    if actual_idx and actual_idx != actual_cards:
        problems.append(
            "index entries=%d but article cards=%d" % (actual_idx, actual_cards)
        )
    if actual_rows and actual_rows != actual_cards:
        problems.append(
            "table rows=%d but article cards=%d" % (actual_rows, actual_cards)
        )
    total_declared = {int(n) for _, n in declared}
    if len(total_declared) > 1 and actual_cards not in total_declared:
        problems.append(
            "declared counts %s match no actual collection (cards=%d)"
            % (sorted(total_declared), actual_cards)
        )
    return problems


HEDGE = [
    "かも", "ませんか", "ないでしょうか", "思います", "外してたら",
    "認識違い", "気がします", "すみません", "でしょうか", "たいです",
]


def check_cards(html):
    """build-v.3 — inline-only / suggestion / hedge / brevity, per card."""
    problems = []
    for chunk in re.split(r'(?=<article id="f\d+">)', html):
        if not chunk.startswith("<article"):
            continue
        fid_m = re.search(r'id="(f\d+)"', chunk)
        at_m = re.search(r'class="at">([^<]*)', chunk)
        if not fid_m or not at_m:
            continue
        fid, at = fid_m.group(1), at_m.group(1)

        # build-h created a third category besides inline and review-body: a finding
        # that anchors to no line (release order, ship sequence, spec arbitration) is
        # NOT posted at all — it lives on this sheet and nowhere else. Such a card has
        # no posted body, so the inline / suggestion / hedge / brevity rules do not
        # apply to it. Without this branch the gate demanded a line anchor for exactly
        # the findings build-h forbids anchoring, and no sheet carrying one could send.
        if "投稿せん" in at:
            continue

        body_m = re.search(r"<pre><code>(.*?)</code></pre>", chunk, re.S)
        body = body_m.group(1) if body_m else ""
        prose = re.sub(r"```suggestion.*?```", "", body, flags=re.S)
        pcts = [int(x) for x in re.findall(r"(\d+)%", chunk)]

        found = []
        if not re.search(r":\d", at.split(" · ")[0]) and "レビュー本文" not in at:
            found.append("inline不可の疑い(投稿対象か再判定)")
        if ("修正案つき" in at) != ("suggestion" in body):
            found.append("タグとsuggestionブロックの不一致")
        if pcts and min(pcts) < 90 and not any(w in body for w in HEDGE):
            found.append("90%未満やのに保険なし")
        if len(prose) > 380:
            found.append("本文が長い(%d字)→分割/短縮" % len(prose))
        if found:
            problems.append("%s %s :: %s" % (fid, at.split(" · ")[0], " / ".join(found)))
    return problems


SEV_RE = r'<span class="sev (must|should|suggest)"'


def check_severity(html):
    """Per-finding severity must be visible and consistent.

    Origin 2026-08-24: a sheet declared "MUST 1 / SHOULD 2 / SUGGEST 1" in the lede but
    no card or index row carried a badge, so the reader could not tell which of the four
    findings was the blocker. Aggregate counts are not a severity marker.
    """
    problems = []
    idx = {}
    for fid, inner in re.findall(r'<a href="#(f\d+)">(.*?)</a>', html, re.S):
        m = re.search(SEV_RE, inner)
        idx[fid] = m.group(1) if m else None

    cards = {}
    for chunk in re.split(r'(?=<article id="f\d+">)', html):
        if not chunk.startswith("<article"):
            continue
        fid = re.search(r'id="(f\d+)"', chunk).group(1)
        h3 = re.search(r"<h3>(.*?)</h3>", chunk, re.S)
        m = re.search(SEV_RE, h3.group(1)) if h3 else None
        cards[fid] = m.group(1) if m else None

    for fid in sorted(cards):
        if cards[fid] is None:
            problems.append("%s: カード見出しに MUST/SHOULD/SUGGEST バッジが無い" % fid)
        if idx.get(fid) is None:
            problems.append("%s: 目次行に MUST/SHOULD/SUGGEST バッジが無い" % fid)
        elif cards[fid] and idx[fid] != cards[fid]:
            problems.append(
                "%s: 目次=%s / カード=%s で重大度が食い違う"
                % (fid, idx[fid].upper(), cards[fid].upper())
            )
    return problems


def check_existing_coverage(html):
    """Every finding card must say whether the existing codebase already covers the issue.

    Origin 2026-08-24: kouiso asked, per finding, whether the same problem already exists in
    the shipped code — a finding the existing code also has is a different decision from one
    the existing code deliberately handles. Reporting the finding without that line makes the
    reader go ask for it every time.
    """
    problems = []
    for chunk in re.split(r'(?=<article id="f\d+">)', html):
        if not chunk.startswith("<article"):
            continue
        fid = re.search(r'id="(f\d+)"', chunk).group(1)
        if not re.search(r"<dt>既存[はので]?</dt>", chunk):
            problems.append("%s: <dt>既存は</dt> が無い（既存コードが同じ問題を持つか未記載）" % fid)
    return problems


def check_backing(html):
    """Every finding must show what was checked before it reached kouiso.

    Origin 2026-08-25: three findings in one review were wrong or half-dropped because the
    value was read and nothing else was — no change history, no count across the repo, no
    look for the alternative path. Each one cost kouiso a round trip to disprove. A finding
    that does not name its backing is not ready to be read.

    The row must name at least two of: 履歴 (who set it and when), 全件 (how many sites in
    the repo, N of N), 代替 (the other way it could be done, and why it was not chosen).
    """
    problems = []
    for chunk in re.split(r'(?=<article id="f\d+">)', html):
        if not chunk.startswith("<article"):
            continue
        fid = re.search(r'id="(f\d+)"', chunk).group(1)
        m = re.search(r"<dt>裏取り</dt>\s*<dd>(.*?)</dd>", chunk, re.S)
        if not m:
            problems.append("%s: <dt>裏取り</dt> が無い（履歴・全件・代替のどれも確かめてへん）" % fid)
            continue
        body = re.sub(r"<[^>]+>", "", m.group(1))
        kinds = sum(
            1
            for pat in (r"履歴|commit|コミット|いつ|誰が", r"全件|\d+\s*箇所|\d+\s*件|N of N|master 全体", r"代替|別の手|invalidate|他の経路|なぜ.*ちゃう")
            if re.search(pat, body)
        )
        if kinds < 2:
            problems.append(
                "%s: 裏取りが %d 種類だけ（履歴 / 全件 / 代替 のうち2つ以上を書く）" % (fid, kinds)
            )
    return problems


def check_decision_owner(html):
    """Every finding must say who decides, and a hand-off must justify itself.

    Origin 2026-08-25 kouiso: 「あなたの1分は私の30minに該当する。私の判断能力思考能力を
    それだけ差があっても使うべきでは無い」。Asking is not free — it spends the scarcest
    resource in the loop. A card may hand the decision over, but only after saying what was
    tried and why more of my own time would not settle it.
    """
    problems = []
    for chunk in re.split(r'(?=<article id="f\d+">)', html):
        if not chunk.startswith("<article"):
            continue
        fid = re.search(r'id="(f\d+)"', chunk).group(1)
        m = re.search(r"<dt>判断</dt>\s*<dd>(.*?)</dd>", chunk, re.S)
        if not m:
            problems.append("%s: <dt>判断</dt> が無い（自分で決めたか、回す理由か、どっちか書く）" % fid)
            continue
        body = re.sub(r"<[^>]+>", "", m.group(1)).strip()
        if re.search(r"^自分で決めた", body):
            continue
        if re.search(r"^磯貝さん判断", body):
            if len(body) < 30 or not re.search(r"調べ|試し|測っ|読んだ|確かめ", body):
                problems.append(
                    "%s: 判断を回すのに、自分が何を調べて決まらんかったかが書いてへん" % fid
                )
            continue
        problems.append(
            "%s: 判断の書き出しが「自分で決めた」か「磯貝さん判断が要る理由」やない" % fid
        )
    return problems


def check_visual(html):
    """Every finding must carry a figure, and open its jargon for a day-one engineer.

    Origin 2026-08-25: the sheet was walls of Japanese prose in HTML. The reader could not see
    what breaks without reconstructing it sentence by sentence. A finding that cannot be drawn
    has not been understood well enough to report.

    Accepted figures: inline <svg>, a <pre class="viz"> ASCII diagram, a <pre class="mermaid">
    block (publish the sheet as an Artifact so it renders), or a <table class="tl"> timeline.
    """
    problems = []
    for chunk in re.split(r'(?=<article id="f\d+">)', html):
        if not chunk.startswith("<article"):
            continue
        fid = re.search(r'id="(f\d+)"', chunk).group(1)
        if not re.search(r'<svg|<pre class="viz"|<pre class="mermaid"|<table class="tl"', chunk):
            problems.append(
                "%s: 図が無い（<svg> / <pre class=\"viz\"> / <pre class=\"mermaid\"> / <table class=\"tl\"> のどれか1つ）" % fid
            )
        if not re.search(r'<dt>用語</dt>', chunk):
            problems.append("%s: <dt>用語</dt> が無い（初日のエンジニアに専門語を1行で開く）" % fid)
    return problems



def check_prose_walls(html):
    """The sheet must not explain in paragraphs. Sections are tables or figures.

    Origin 2026-09-11 kouiso: 「文字ばっかりで頭使わないと分かりづらい」。The sheet passed every
    other check — one figure per finding, a 用語 row, two kinds of 裏取り — and was still a wall of
    text, because those checks only look INSIDE finding cards. Everything around the cards (why the
    other PR was clean, the ledger gaps, the merge gates, the debate with the other reviewer) was
    written as free prose in <div class="note"> blocks, and each finding's <dd> ran to paragraphs.
    Reading it required holding five sentences in your head to get one fact. Counting figures per
    card cannot see that; counting prose outside the cards can.
    """
    problems = []
    if '<div class="note"' in html:
        problems.append(
            'free-prose block <div class="note"> がある（節は表か図にする。散文で説明せん）'
        )

    # Sections: each <h2> ... up to the next <h2> must carry a table, an svg, or a pre.
    body = html
    for m in re.finditer(r"<h2>(.*?)</h2>(.*?)(?=<h2>|\Z)", body, re.S):
        title, chunk = m.group(1), m.group(2)
        if re.search(r"<table|<svg|<pre", chunk):
            continue
        # A section that is entirely a collapsed <details> is zone 5 (どこまで調べたか):
        # it is opened only on demand, so it may be prose.
        rest = re.sub(r"<details.*?</details>", "", chunk, flags=re.S)
        if not re.sub(r"<[^>]+>|\s+", "", rest):
            continue
        if "<ol class=\"idx\"" in chunk or "<article" in chunk:
            continue
        problems.append("節「%s」に表も図も無い（散文だけの節は置かへん）" % re.sub(r"<[^>]+>", "", title))

    # Long paragraphs outside <details>, outside tables, outside the lede.
    stripped = re.sub(r"<details.*?</details>", "", body, flags=re.S)
    stripped = re.sub(r"<table.*?</table>", "", stripped, flags=re.S)
    stripped = re.sub(r'<div class="lede">.*?</div>', "", stripped, flags=re.S)
    stripped = re.sub(r"<svg.*?</svg>", "", stripped, flags=re.S)
    for tag, inner in re.findall(r"<(p|dd)\b[^>]*>(.*?)</\1>", stripped, re.S):
        text = re.sub(r"<[^>]+>", "", inner)
        text = re.sub(r"\s+", "", text)
        if len(text) > 160:
            problems.append(
                "<%s> が %d 字（160字まで。表・図・箇条に割る）: %s…" % (tag, len(text), text[:34])
            )
    return problems


def check_fetched(refs_path, fetched_path):
    """Every spec reference the PR points at must appear in the .fetched log."""
    wanted = {
        line.strip()
        for line in read(refs_path).splitlines()
        if line.strip() and not line.lstrip().startswith("#")
    }
    try:
        got = {line.strip() for line in read(fetched_path).splitlines() if line.strip()}
    except FileNotFoundError:
        got = set()
    missing = sorted(wanted - got)
    return ["未取得の参照: %s" % url for url in missing]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("--refs", help="file listing every reference URL found in the PR body / linked issues")
    ap.add_argument("--fetched", help="~/.claude/state/review-pr/<owner>__<repo>__<num>.fetched")
    args = ap.parse_args()

    html = read(args.sheet)
    problems = (
        check_counts(html)
        + check_cards(html)
        + check_severity(html)
        + check_existing_coverage(html)
        + check_backing(html)
        + check_decision_owner(html)
        + check_visual(html)
        + check_prose_walls(html)
    )
    if args.refs:
        problems += check_fetched(args.refs, args.fetched or "/dev/null")

    if problems:
        print("NOT READY TO SEND (%d):" % len(problems))
        for p in problems:
            print("  -", p)
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
