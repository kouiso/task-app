#!/usr/bin/env python3

import io
import json
import re
import shutil
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

from check_node_major import main

REPO_ROOT = Path(__file__).resolve().parents[2]
VERSION_LINES = {
    ".node-version": r"^(\d+)$",
    "package.json": r'^\s*"node": "(\d+)\.x"',
    ".mise.toml": r'^node = "(\d+)\.',
    ".devcontainer/Dockerfile": r"^FROM node:(\d+)\.",
    ".docker/Dockerfile": r"^FROM node:(\d+)\.",
    ".docker/backend/Dockerfile": r"^FROM node:(\d+)\.",
    ".github/workflows/perf.yml": r"^\s*node-version: '(\d+)'",
}
SCAFFOLD_PATH = "scripts/scaffold-from-scratch.sh"
SCAFFOLD_VERSION_LINES = {
    "node gate": (r'if \[\[ "\$major" != (\d+) \]\]; then\n\s*print_error "Node\.js', "Node.js 26 系が必要です"),
    "npm gate": (r'if \[\[ "\$major" != (\d+) \]\]; then\n\s*print_error "npm', "npm 11 系が必要です"),
    "@types/node": (r"@types/node@\^(\d+)", "@types/node@^26"),
    "engines.node": (r'engines\.node="(\d+)\.x"', 'engines.node="26.x"'),
    "engines.npm": (r'engines\.npm="(\d+)\.x"', 'engines.npm="11.x"'),
}


class NodeMajorTest(unittest.TestCase):
    def copy_inputs(self, root: Path) -> None:
        for path in (*VERSION_LINES, SCAFFOLD_PATH):
            dest = root / path
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(REPO_ROOT / path, dest)

    def check(self, root: Path) -> tuple[int, str]:
        output = io.StringIO()
        with redirect_stdout(output), redirect_stderr(output):
            code = main(root)
        return code, output.getvalue()

    def test_repository_versions_agree(self) -> None:
        code, output = self.check(REPO_ROOT)
        self.assertEqual(code, 0, output)

    def test_each_input_can_cause_a_mismatch(self) -> None:
        for path, pattern in VERSION_LINES.items():
            with self.subTest(path=path), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                self.copy_inputs(root)
                fixture = root / path
                contents = fixture.read_text(encoding="utf-8")
                match = re.search(pattern, contents, re.MULTILINE)
                self.assertIsNotNone(match)
                start, end = match.span(1)
                other_major = int(match[1]) + 2
                fixture.write_text(
                    f"{contents[:start]}{other_major}{contents[end:]}", encoding="utf-8"
                )

                code, output = self.check(root)
                self.assertNotEqual(code, 0)
                self.assertIn(f"{path}: {other_major}", output)

    def test_scaffold_version_pins_can_cause_a_mismatch(self) -> None:
        for name, (pattern, expected_text) in SCAFFOLD_VERSION_LINES.items():
            with self.subTest(name=name), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                self.copy_inputs(root)
                fixture = root / SCAFFOLD_PATH
                contents = fixture.read_text(encoding="utf-8")
                match = re.search(pattern, contents, re.MULTILINE)
                self.assertIsNotNone(match)
                self.assertIn(expected_text, contents)
                start, end = match.span(1)
                other_major = int(match[1]) + 2
                fixture.write_text(
                    f"{contents[:start]}{other_major}{contents[end:]}", encoding="utf-8"
                )

                code, output = self.check(root)
                self.assertNotEqual(code, 0)
                self.assertIn(f"{SCAFFOLD_PATH}:", output)

    def test_scaffold_node_pins_together_can_cause_a_cross_file_mismatch(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.copy_inputs(root)
            fixture = root / SCAFFOLD_PATH
            contents = fixture.read_text(encoding="utf-8")
            root_major = int((root / ".node-version").read_text(encoding="utf-8").strip())
            other_major = root_major + 2
            for name in ("node gate", "@types/node", "engines.node"):
                pattern, _ = SCAFFOLD_VERSION_LINES[name]
                match = re.search(pattern, contents, re.MULTILINE)
                self.assertIsNotNone(match)
                start, end = match.span(1)
                contents = f"{contents[:start]}{other_major}{contents[end:]}"
            fixture.write_text(contents, encoding="utf-8")

            code, output = self.check(root)
            self.assertNotEqual(code, 0)
            self.assertIn(f"{SCAFFOLD_PATH}: Node.js は {other_major}、.node-version は {root_major} です。", output)

    def test_package_npm_can_cause_a_cross_file_mismatch(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.copy_inputs(root)
            package_path = root / "package.json"
            package = json.loads(package_path.read_text(encoding="utf-8"))
            scaffold_npm = int(package["engines"]["npm"].split(".", maxsplit=1)[0])
            other_npm = scaffold_npm + 2
            package["engines"]["npm"] = f"{other_npm}.x"
            package_path.write_text(json.dumps(package), encoding="utf-8")

            code, output = self.check(root)
            self.assertNotEqual(code, 0)
            self.assertIn(
                f"{SCAFFOLD_PATH}: npm は {scaffold_npm}、package.json の engines.npm は {other_npm} です。",
                output,
            )

    def test_package_npm_error_names_package_json(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.copy_inputs(root)
            (root / "package.json").write_text(
                '{"engines": {"node": "26.x", "npm": ">=11"}}', encoding="utf-8"
            )

            code, output = self.check(root)
            self.assertNotEqual(code, 0)
            self.assertIn("package.json: メジャーバージョンを1つに特定できません", output)
            self.assertNotIn(f"{SCAFFOLD_PATH}: メジャーバージョンを1つに特定できません", output)

    def test_package_npm_missing_names_package_json(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.copy_inputs(root)
            (root / "package.json").write_text(
                '{"engines": {"node": "26.x"}}', encoding="utf-8"
            )

            code, output = self.check(root)
            self.assertNotEqual(code, 0)
            self.assertIn("package.json: バージョン指定を読み取れません", output)
            self.assertNotIn(f"{SCAFFOLD_PATH}: バージョン指定を読み取れません", output)

    def test_missing_or_invalid_version_fails(self) -> None:
        for path in VERSION_LINES:
            for invalid in (None, b"", b"\xff"):
                with self.subTest(path=path, invalid=invalid), tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp)
                    self.copy_inputs(root)
                    fixture = root / path
                    if invalid is None:
                        fixture.unlink()
                    else:
                        fixture.write_bytes(invalid)

                    code, output = self.check(root)
                    self.assertNotEqual(code, 0)
                    self.assertIn(f"{path}:", output)

    def test_engine_range_covering_multiple_majors_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.copy_inputs(root)
            major = (root / ".node-version").read_text(encoding="utf-8").strip()
            (root / "package.json").write_text(
                f'{{"engines": {{"node": ">={major}"}}}}', encoding="utf-8"
            )

            code, output = self.check(root)
            self.assertNotEqual(code, 0)
            self.assertIn("package.json:", output)


if __name__ == "__main__":
    unittest.main()
