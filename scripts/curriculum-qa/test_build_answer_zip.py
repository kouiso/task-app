#!/usr/bin/env python3
"""build-answer-zip.sh と check-answer-package.sh の退行テスト。

答え合わせ用の完成コード ZIP は、買った人にだけ渡す。入れてはいけない物
（環境変数の実ファイル・鍵・DB の実体・AI 用の設定・内部のメモ）が1件でも
混ざったら ZIP を確定させない事と、約束した中身（src/・prisma/・テスト）が
入る事を、合成データだけで確かめる。
"""

from __future__ import annotations

import re
import shutil
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
TOP = "task-app-answer"
ZIP_NAME = "task-app-answer.zip"

# 配るファイル（合成）。ここに無い物は入らない事も確かめる。
SHIPPED = {
    "package.json": "{}\n",
    "package-lock.json": "{}\n",
    "tsconfig.json": "{}\n",
    "vitest.config.ts": (
        "const port = env['X'] ?? '25533';\n"
        "const url = `postgresql://user:password@localhost:${port}/taskapp_test?schema=public`;\n"
    ),
    "prisma.config.ts": "export default {};\n",
    "postcss.config.js": "module.exports = {};\n",
    "tailwind.config.js": "module.exports = {};\n",
    ".npmrc": "engine-strict=true\n",
    "patches/next+15.5.29.patch": "synthetic\n",
    "prisma/migrations/migration_lock.toml": "provider = \"postgresql\"\n",
    "next.config.ts": "export default {};\n",
    "src/server/api/root.ts": "export const root = 1;\n",
    "src/server/api/root.test.ts": "export {};\n",
    "src/test/setup.ts": "const u = 'postgresql://user:password@localhost:25533/taskapp_test?schema=public';\n",
    "prisma/schema.prisma": "// schema\n",
    "prisma/migrations/0_init/migration.sql": "-- sql\n",
}
# 追跡中でも入れない物（合成）。
TRACKED_BUT_NOT_SHIPPED = {
    "docker-compose.yml": "ports: 25532 25533 user:password taskapp_test",
    "AGENTS.md": "SYNTHETIC INTERNAL NOTE",
    ".claude/settings.json": "SYNTHETIC AI CONFIG",
    ".agents/skills/x/SKILL.md": "SYNTHETIC AI CONFIG",
    "handoff/memo.md": "SYNTHETIC INTERNAL NOTE",
    "material/day01.md": "SYNTHETIC INTERNAL NOTE",
    "README.md": "SYNTHETIC SOURCE README",
    ".env": "SYNTHETIC_SECRET=1",
    "prisma/dev.db": "SYNTHETIC DB",
    "prisma/test.db": "SYNTHETIC DB",
    "src/.env.local": "SYNTHETIC_SECRET=1",
    # SQLite の付随ファイルと大文字の拡張子。DB の実体と同じく入れない。
    "prisma/dev.db-wal": "SYNTHETIC DB",
    "prisma/dev.db-shm": "SYNTHETIC DB",
    "prisma/dev.db-journal": "SYNTHETIC DB",
    "prisma/dev.sqlite-wal": "SYNTHETIC DB",
    "prisma/dev.sqlite-shm": "SYNTHETIC DB",
    "prisma/dev.sqlite-journal": "SYNTHETIC DB",
    "prisma/dev.sqlite3": "SYNTHETIC DB",
    "prisma/dev.sqlite3-wal": "SYNTHETIC DB",
    "prisma/dev.sqlite3-journal": "SYNTHETIC DB",
    "prisma/UPPER.DB": "SYNTHETIC DB",
    "prisma/UPPER.SQLITE-WAL": "SYNTHETIC DB",
}


def run(args: list[str], cwd: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(args, cwd=cwd, capture_output=True, text=True, timeout=60)


class BuildAnswerZipTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        for relative in ("scripts/build-answer-zip.sh", "scripts/curriculum-qa/check-answer-package.sh"):
            target = self.root / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(REPO_ROOT / relative, target)
        for relative in ("doc/answer-zip/README.md", "doc/answer-zip/env.example", "doc/answer-zip/docker-compose.yml"):
            target = self.root / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(REPO_ROOT / relative, target)
        for relative, body in {**SHIPPED, **TRACKED_BUT_NOT_SHIPPED}.items():
            target = self.root / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(body, encoding="utf-8")
        run(["git", "init", "-q"], self.root)
        run(["git", "add", "-A"], self.root)
        # 追跡していない鍵は、許可リストの中に置いても入らない。
        (self.root / "src/untracked.pem").write_text("SYNTHETIC KEY")
        self.output = self.root / ZIP_NAME

    def build(self) -> subprocess.CompletedProcess[str]:
        return run(["bash", str(self.root / "scripts/build-answer-zip.sh")], self.root)

    def names(self, path: Path | None = None) -> list[str]:
        with zipfile.ZipFile(path or self.output) as archive:
            return archive.namelist()

    def test_ships_the_promised_parts_and_nothing_else(self) -> None:
        result = self.build()
        self.assertEqual(0, result.returncode, result.stderr)
        names = self.names()
        for relative in SHIPPED:
            self.assertIn(f"{TOP}/{relative}", names)
        self.assertTrue(any(n.startswith(f"{TOP}/src/") and n.endswith(".test.ts") for n in names))
        self.assertTrue(any(n.startswith(f"{TOP}/prisma/") for n in names))
        # README と .env.example は ZIP 専用の文面に差し替わる。
        with zipfile.ZipFile(self.output) as archive:
            readme = archive.read(f"{TOP}/README.md").decode()
        self.assertNotIn("SYNTHETIC SOURCE README", readme)
        self.assertIn("答え合わせ用の完成コード", readme)
        allowed = {f"{TOP}/{r}" for r in SHIPPED} | {f"{TOP}/README.md", f"{TOP}/.env.example", f"{TOP}/docker-compose.yml"}
        self.assertEqual([], sorted(n for n in names if not n.endswith("/") and n not in allowed))

    def test_no_connection_to_the_copy_along_database_remains(self) -> None:
        # 写経の土台の DB と同じ接続先が残ると、読者の学習用 DB を消す恐れがある。
        self.assertEqual(0, self.build().returncode)
        with zipfile.ZipFile(self.output) as archive:
            for name in archive.namelist():
                if name.endswith("/"):
                    continue
                body = archive.read(name).decode("utf-8", "replace")
                for old in ("25532", "25533", "user:password", "taskapp_test"):
                    self.assertNotIn(old, body, f"{name} に {old} が残っています")
            compose = archive.read(f"{TOP}/docker-compose.yml").decode()
            setup = archive.read(f"{TOP}/src/test/setup.ts").decode()
        self.assertIn("25542", compose)
        self.assertIn("taskapp_answer_test", setup)

    def test_checker_rejects_leftover_old_database(self) -> None:
        self.assertEqual(0, self.build().returncode)
        checker = self.root / "scripts/curriculum-qa/check-answer-package.sh"
        candidate = self.root / "candidate.zip"
        shutil.copy2(self.output, candidate)
        with zipfile.ZipFile(candidate, "a") as archive:
            archive.writestr(f"{TOP}/src/old.ts", "postgresql://user:password@localhost:25533/taskapp_test")
        self.assertNotEqual(0, run(["bash", str(checker), str(candidate)], self.root).returncode)

    def test_every_forbidden_item_is_absent(self) -> None:
        self.assertEqual(0, self.build().returncode)
        joined = "\n".join(self.names())
        for token in ("AGENTS.md", ".claude", ".agents", "handoff", "material/", ".db", ".env.local", ".pem", ".git/", "node_modules"):
            self.assertNotIn(token, joined)
        self.assertNotIn(f"{TOP}/.env\n", joined + "\n")

    def test_untracked_files_are_never_collected(self) -> None:
        (self.root / "src/untracked-note.ts").write_text("export {};\n")
        self.assertEqual(0, self.build().returncode)
        self.assertNotIn(f"{TOP}/src/untracked-note.ts", self.names())

    def test_checker_rejects_each_forbidden_entry(self) -> None:
        self.assertEqual(0, self.build().returncode)
        checker = self.root / "scripts/curriculum-qa/check-answer-package.sh"
        for extra in (
            ".env", ".env.local", ".git/config", "node_modules/x/index.js", ".claude/settings.json",
            "AGENTS.md", "CLAUDE.md", "prisma/dev.db", "src/key.pem", "handoff/a.md", ".mcp.json",
            "prisma/dev.db-wal", "prisma/dev.db-shm", "prisma/DEV.DB", "src/KEY.PEM",
            # AI 設定の別名。
            "CLAUDE.local.md", ".cursorrules", ".clinerules", ".windsurfrules", ".aiderignore",
            ".aider.conf.yml", "src/.cursorrules", "src/CLAUDE.LOCAL.MD",
            # 内部メモの名前の変種（.md で終わる物）。
            "audit-log.md", "prompt.md", "handoff-2026-12-01.md", "src/prompt-notes.md",
            "evidence-1.md", "reports-q4.md", "material-day1.md",
        ):
            with self.subTest(extra=extra):
                candidate = self.root / "candidate.zip"
                shutil.copy2(self.output, candidate)
                with zipfile.ZipFile(candidate, "a") as archive:
                    archive.writestr(f"{TOP}/{extra}", "SYNTHETIC")
                result = run(["bash", str(checker), str(candidate)], self.root)
                self.assertNotEqual(0, result.returncode, result.stdout)

    def test_checker_keeps_ordinary_source_names(self) -> None:
        # 内部メモの変種は .md だけを止める。普通のコード名は巻き込まない。
        self.assertEqual(0, self.build().returncode)
        checker = self.root / "scripts/curriculum-qa/check-answer-package.sh"
        candidate = self.root / "candidate.zip"
        shutil.copy2(self.output, candidate)
        with zipfile.ZipFile(candidate, "a") as archive:
            for ok in ("src/prompt.tsx", "src/audit-log.ts", "src/handoff-form.tsx", "src/reports-table.tsx", "src/aiderman.ts"):
                archive.writestr(f"{TOP}/{ok}", "export {};\n")
        result = run(["bash", str(checker), str(candidate)], self.root)
        self.assertEqual(0, result.returncode, result.stderr)

    def test_checker_rejects_each_database_pattern_alone(self) -> None:
        # 4つの正規表現を1つずつ単独で当てる。1行に全部入れた試しでは、1つが壊れても気づけない。
        self.assertEqual(0, self.build().returncode)
        checker = self.root / "scripts/curriculum-qa/check-answer-package.sh"
        for body in ("localhost:25533", "user:password@", "taskapp_test", "25532"):
            with self.subTest(body=body):
                candidate = self.root / "candidate.zip"
                shutil.copy2(self.output, candidate)
                with zipfile.ZipFile(candidate, "a") as archive:
                    archive.writestr(f"{TOP}/src/old.ts", f"const x = '{body}';\n")
                result = run(["bash", str(checker), str(candidate)], self.root)
                self.assertNotEqual(0, result.returncode, result.stdout)
                self.assertIn("写経の土台のデータベースと同じ接続先が残っています", result.stderr)
                self.assertIn("src/old.ts", result.stderr)

    def test_rewritten_test_config_matches_compose_test_db(self) -> None:
        # 書き換え後の接続先が、ZIP の docker-compose.yml の test-db とずれると、読者の npm test が繋がらない。
        self.assertEqual(0, self.build().returncode)
        with zipfile.ZipFile(self.output) as archive:
            compose = archive.read(f"{TOP}/docker-compose.yml").decode()
            vitest = archive.read(f"{TOP}/vitest.config.ts").decode()
            setup = archive.read(f"{TOP}/src/test/setup.ts").decode()
        block = compose.split("  test-db:", 1)[1].split("\nvolumes:", 1)[0]
        user = re.search(r"POSTGRES_USER: (\S+)", block).group(1)
        password = re.search(r"POSTGRES_PASSWORD: (\S+)", block).group(1)
        database = re.search(r"POSTGRES_DB: (\S+)", block).group(1)
        port = re.search(r":-(\d+)\}:5432", block).group(1)
        credential = f"{user}:{password}@localhost"
        self.assertIn(f"{credential}:${{port}}/{database}", vitest)
        self.assertIn(f"?? '{port}'", vitest)
        self.assertIn(f"{credential}:{port}/{database}", setup)

    def test_compose_publishes_only_to_loopback(self) -> None:
        # 公開済みの固定の資格情報で繋がるので、自分のパソコン以外には開けない。
        self.assertEqual(0, self.build().returncode)
        with zipfile.ZipFile(self.output) as archive:
            compose = archive.read(f"{TOP}/docker-compose.yml").decode()
        published = re.findall(r'^\s+- "([^"]*:5432)"\s*$', compose, re.M)
        self.assertEqual(2, len(published), compose)
        for entry in published:
            self.assertTrue(entry.startswith("127.0.0.1:"), entry)

    def test_checker_rejects_secret_looking_text_and_missing_parts(self) -> None:
        self.assertEqual(0, self.build().returncode)
        checker = self.root / "scripts/curriculum-qa/check-answer-package.sh"
        candidate = self.root / "candidate.zip"
        shutil.copy2(self.output, candidate)
        with zipfile.ZipFile(candidate, "a") as archive:
            archive.writestr(f"{TOP}/src/leak.ts", "-----BEGIN " + "RSA PRIVATE KEY-----")
        self.assertNotEqual(0, run(["bash", str(checker), str(candidate)], self.root).returncode)
        for token in ("sk-ant-" + "a" * 40, "github_pat_" + "a" * 40, "npm_" + "a" * 36, "sk-proj-" + "a" * 40):
            with self.subTest(token=token):
                with zipfile.ZipFile(self.output) as src, zipfile.ZipFile(candidate, "w") as dst:
                    for item in src.infolist():
                        dst.writestr(item, src.read(item.filename))
                    dst.writestr(f"{TOP}/src/t.ts", token)
                self.assertNotEqual(0, run(["bash", str(checker), str(candidate)], self.root).returncode)
        for missing in ("src/test/setup.ts", "prisma/schema.prisma", "src/server/api/root.test.ts", "prisma.config.ts", ".npmrc", "patches/next+15.5.29.patch"):
            with self.subTest(missing=missing):
                with zipfile.ZipFile(self.output) as src, zipfile.ZipFile(candidate, "w") as dst:
                    for item in src.infolist():
                        if item.filename != f"{TOP}/{missing}":
                            dst.writestr(item, src.read(item.filename))
                self.assertNotEqual(0, run(["bash", str(checker), str(candidate)], self.root).returncode)

    def test_failed_check_keeps_the_previous_archive(self) -> None:
        self.assertEqual(0, self.build().returncode)
        previous = self.output.read_bytes()
        # 配る範囲の中に、検査が止める項目（追跡中の .git 風ディレクトリ名）を足す。
        leak = self.root / "src/handoff/memo.md"
        leak.parent.mkdir(parents=True)
        leak.write_text("SYNTHETIC INTERNAL NOTE")
        run(["git", "add", "-A"], self.root)
        result = self.build()
        self.assertNotEqual(0, result.returncode)
        self.assertEqual(previous, self.output.read_bytes())
        self.assertEqual([], list(self.root.glob(f".{ZIP_NAME}.*")))


if __name__ == "__main__":
    unittest.main()
