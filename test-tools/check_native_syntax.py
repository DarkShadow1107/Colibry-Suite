"""Parse maintained Kotlin sources without Gradle, compilation or app builds.
Requires tree-sitter and tree-sitter-kotlin. This is syntax checking, not Android
type checking, API compatibility checking or runtime validation.
"""
from pathlib import Path
import json
import sys
from tree_sitter import Language, Parser
import tree_sitter_kotlin

ROOT = Path(__file__).resolve().parent.parent


def main():
    parser = Parser(Language(tree_sitter_kotlin.language()))
    registry = json.loads((ROOT / "apps.json").read_text(encoding="utf-8"))
    checked, failures = 0, []
    for app in registry["apps"]:
        project = ROOT / app["Dir"]
        android = project / "android" if (project / "android/app").is_dir() else project
        for source in (android / "app/src/main").rglob("*.kt"):
            data = source.read_bytes()
            tree = parser.parse(data)
            checked += 1
            pending = [tree.root_node]
            while pending:
                node = pending.pop()
                if node.type == "ERROR" or node.is_missing:
                    line = node.start_point.row + 1
                    failures.append(f"{source.relative_to(ROOT)}:{line}: {node.type}: {data[node.start_byte:node.end_byte][:120]!r}")
                else:
                    pending.extend(node.children)
    if failures:
        print("\n".join(failures))
        raise SystemExit(1)
    print(f"Kotlin syntax parsed: {checked} source files. No native compilation or app builds.")


if __name__ == "__main__":
    main()
