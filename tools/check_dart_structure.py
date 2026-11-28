#!/usr/bin/env python3
"""Structural sanity check for the Flutter scaffold.

This is NOT a Dart analyzer (the SDK is not installed in this environment).
It catches the cheap mistakes: unbalanced brackets and broken relative imports.
"""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "apps", "mobile")
LIB = os.path.join(ROOT, "lib")


def strip_code(src: str) -> str:
    # Strings first: a URL like 'http://host' would otherwise be treated as a
    # line comment and swallow real code.
    src = re.sub(r"'''.*?'''", "''", src, flags=re.S)
    src = re.sub(r'""".*?"""', '""', src, flags=re.S)
    src = re.sub(r"'(?:\\.|[^'\\\n])*'", "''", src)
    src = re.sub(r'"(?:\\.|[^"\\\n])*"', '""', src)
    src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
    src = re.sub(r"//[^\n]*", "", src)
    return src


def main() -> int:
    problems = []
    files = []
    for root, _, names in os.walk(LIB):
        for name in names:
            if name.endswith(".dart"):
                files.append(os.path.join(root, name))

    for path in sorted(files):
        rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
        src = strip_code(open(path, encoding="utf-8").read())

        for open_ch, close_ch in [("(", ")"), ("{", "}"), ("[", "]")]:
            if src.count(open_ch) != src.count(close_ch):
                problems.append(
                    f"{rel}: unbalanced {open_ch}{close_ch} "
                    f"({src.count(open_ch)} vs {src.count(close_ch)})"
                )

        for match in re.finditer(r"import\s+'([^']+)'", src):
            target = match.group(1)
            if target.startswith(("package:", "dart:")):
                continue
            resolved = os.path.normpath(os.path.join(os.path.dirname(path), target))
            if not os.path.exists(resolved) and "l10n/generated" not in resolved.replace(os.sep, "/"):
                problems.append(f"{rel}: import not found -> {target}")

        print(f"  ok  {rel}")

    print()
    print(f"{len(files)} dart files checked")
    if problems:
        print("PROBLEMS:")
        for problem in problems:
            print(f" - {problem}")
        return 1
    print("no structural problems found")
    return 0


if __name__ == "__main__":
    sys.exit(main())
