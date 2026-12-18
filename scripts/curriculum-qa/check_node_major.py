#!/usr/bin/env python3

import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
MAJOR = r"(0|[1-9][0-9]*)"
DOCKERFILES = (".devcontainer/Dockerfile", ".docker/Dockerfile", ".docker/backend/Dockerfile")


def single_match(pattern: str, source: str) -> str:
    matches = re.findall(pattern, source, re.MULTILINE)
    if len(matches) != 1:
        raise ValueError("バージョン指定を1つに特定できません")
    return matches[0]


def parse_version(value: str, pattern: str) -> str:
    match = re.fullmatch(pattern, value)
    if match is None:
        raise ValueError("メジャーバージョンを1つに特定できません")
    return match[1]


def node_version(source: str) -> str:
    return parse_version(source.strip(), MAJOR)


def engines_node(source: str) -> str:
    return parse_version(json.loads(source)["engines"]["node"], rf"{MAJOR}\.x")


def engines_npm(source: str) -> str:
    return parse_version(json.loads(source)["engines"]["npm"], rf"{MAJOR}\.x")


def mise_node(source: str) -> str:
    # Ubuntu 22.04 標準の Python 3.10 でも検査できるように tomllib は使わない。
    tools = single_match(r"^[ \t]*\[tools\][ \t]*(?:#[^\n]*)?$((?:\n(?![ \t]*\[)[^\n]*)*)", source)
    value = single_match(r'^[ \t]*node[ \t]*=[ \t]*"([^"]*)"[ \t]*(?:#.*)?$', tools)
    return parse_version(value, rf"{MAJOR}\.[0-9]+\.[0-9]+")


def docker_node(source: str) -> str:
    tags = re.findall(
        r"^[ \t]*FROM[ \t]+(?:--platform=\S+[ \t]+)?node:([^ \t\n]+)",
        source,
        re.MULTILINE | re.IGNORECASE,
    )
    if not tags:
        raise ValueError("FROM node: のタグがありません")
    majors = {parse_version(tag, rf"{MAJOR}(?:\.[0-9]+){{0,2}}(?:-[\w.-]+)?") for tag in tags}
    if len(majors) != 1:
        raise ValueError(f"FROM node: のメジャーバージョンが混在しています ({', '.join(sorted(majors))})")
    return majors.pop()


def perf_node(source: str) -> str:
    value = single_match(r"^[ \t]*node-version:[ \t]*([^ \t\n#]+)[ \t]*(?:#.*)?$", source)
    if value.startswith(("'", '"')) and value.endswith(value[0]):
        value = value[1:-1]
    return parse_version(value, MAJOR)


def scaffold_versions(source: str) -> tuple[str, str]:
    node_pins = {
        "node gate": single_match(
            r'if \[\[ "\$major" != (\d+) \]\]; then\n\s*print_error "Node\.js',
            source,
        ),
        "@types/node": single_match(r"@types/node@\^(\d+)", source),
        "engines.node": single_match(r'engines\.node="(\d+)\.x"', source),
    }
    node_major = node_pins["node gate"]
    mismatched = [name for name, value in node_pins.items() if value != node_major]
    if mismatched:
        raise ValueError(f"scaffold 内の Node.js 指定が一致しません ({', '.join(mismatched)})")
    npm_pins = {
        "npm gate": single_match(
            r'if \[\[ "\$major" != (\d+) \]\]; then\n\s*print_error "npm',
            source,
        ),
        "engines.npm": single_match(r'engines\.npm="(\d+)\.x"', source),
    }
    npm_major = npm_pins["npm gate"]
    mismatched_npm = [name for name, value in npm_pins.items() if value != npm_major]
    if mismatched_npm:
        raise ValueError(f"scaffold 内の npm 指定が一致しません ({', '.join(mismatched_npm)})")
    return node_major, npm_major


def main(repo_root: Path = REPO_ROOT) -> int:
    readers = {
        ".node-version": node_version,
        "package.json": engines_node,
        ".mise.toml": mise_node,
        **dict.fromkeys(DOCKERFILES, docker_node),
        ".github/workflows/perf.yml": perf_node,
    }
    majors: dict[str, str] = {}
    for path, reader in readers.items():
        try:
            majors[path] = reader((repo_root / path).read_text(encoding="utf-8"))
        except OSError:
            print(f"{path}: ファイルを読み込めません", file=sys.stderr)
        except (UnicodeError, KeyError, TypeError, json.JSONDecodeError):
            print(f"{path}: バージョン指定を読み取れません", file=sys.stderr)
        except ValueError as error:
            print(f"{path}: {error}", file=sys.stderr)

    if len(set(majors.values())) > 1:
        print("Node.js のメジャーバージョンが一致しません。", file=sys.stderr)
        for path, major in majors.items():
            print(f"{path}: {major}", file=sys.stderr)
        return 1
    if len(majors) != len(readers):
        return 1

    scaffold_path = "scripts/scaffold-from-scratch.sh"
    try:
        scaffold_source = (repo_root / scaffold_path).read_text(encoding="utf-8")
        scaffold_node, scaffold_npm = scaffold_versions(scaffold_source)
    except OSError:
        print(f"{scaffold_path}: ファイルを読み込めません", file=sys.stderr)
        return 1
    except (UnicodeError, KeyError, TypeError, json.JSONDecodeError):
        print(f"{scaffold_path}: バージョン指定を読み取れません", file=sys.stderr)
        return 1
    except ValueError as error:
        print(f"{scaffold_path}: {error}", file=sys.stderr)
        return 1

    package_path = "package.json"
    try:
        expected_npm = engines_npm((repo_root / package_path).read_text(encoding="utf-8"))
    except OSError:
        print(f"{package_path}: ファイルを読み込めません", file=sys.stderr)
        return 1
    except (UnicodeError, KeyError, TypeError, json.JSONDecodeError):
        print(f"{package_path}: バージョン指定を読み取れません", file=sys.stderr)
        return 1
    except ValueError as error:
        print(f"{package_path}: {error}", file=sys.stderr)
        return 1

    root_node = majors[".node-version"]
    failed = False
    if scaffold_node != root_node:
        print(f"{scaffold_path}: Node.js は {scaffold_node}、.node-version は {root_node} です。", file=sys.stderr)
        failed = True
    if scaffold_npm != expected_npm:
        print(f"{scaffold_path}: npm は {scaffold_npm}、package.json の engines.npm は {expected_npm} です。", file=sys.stderr)
        failed = True
    if failed:
        return 1

    print(f"Node.js のメジャーバージョンは全 {len(majors)} ファイルと scaffold で {root_node} です。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
