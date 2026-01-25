#!/usr/bin/env python3
"""
Simple Markdown validator tailored to this repo.

Checks:
1. Every Markdown heading must be preceded by a blank line (unless it's the first line).
2. Every Markdown image line (`![...](...)`) should also be preceded by an empty line.
3. Consecutive list items (-, *, +) must not be separated from headings by blank lines,
   but headings must stand alone so they are easy to read.
"""

from __future__ import annotations

import sys
from pathlib import Path
import re

from gift_lint import check_gift_file, find_gift_files


def process_file(path: Path, fix: bool) -> tuple[list[str], bool, list[str]]:
    problems: list[str] = []
    lines = path.read_text(encoding="utf-8").splitlines()
    new_lines: list[str] = []
    changed = False

    for index, line in enumerate(lines):
        stripped = line.lstrip()
        prev = new_lines[-1] if new_lines else ""
        prev_stripped = prev.strip()

        needs_blank = False
        message = ""

        if stripped:
            if stripped.startswith("#") and new_lines and prev_stripped:
                needs_blank = True
                message = "heading should be preceded by a blank line"
            elif stripped.startswith("![") and new_lines and prev_stripped:
                needs_blank = True
                message = "image should be separated from previous text with an empty line"
            elif re.match(r"^\d+\)", stripped):
                if new_lines and prev_stripped and not re.match(r"^\d+\)", prev_stripped):
                    needs_blank = True
                    message = "numbered steps should be separated by an empty line"

        if needs_blank:
            problems.append(f"{path}:{index + 1} {message}")
            if fix:
                new_lines.append("")
                changed = True

        new_lines.append(line)

    return problems, changed, new_lines


def find_markdown_files(root: Path) -> list[Path]:
    return [path for path in root.rglob("*.md")]


def main(paths: list[str]) -> int:
    import argparse

    parser = argparse.ArgumentParser(description="Markdown lint (with optional fix).")
    parser.add_argument("paths", nargs="*", help="File or directory to lint.")
    parser.add_argument("--fix", action="store_true", help="Autofix missing blank lines.")
    args = parser.parse_args(paths)

    if not args.paths:
        parser.print_usage(sys.stderr)
        return 1

    all_problems: list[str] = []
    for raw in args.paths:
        target = Path(raw)
        if not target.exists():
            print(f"warning: {target} does not exist, skipping", file=sys.stderr)
            continue

        files = [target] if target.is_file() else find_markdown_files(target)
        for markdown in files:
            problems, changed, new_lines = process_file(markdown, args.fix)
            if args.fix and changed:
                markdown.write_text("\n".join(new_lines).rstrip() + "\n", encoding="utf-8")
                problems, _, _ = process_file(markdown, False)
            if problems:
                all_problems.extend(problems)
        gift_files: list[Path] = []
        if target.is_file() and target.suffix.lower() == ".gift":
            gift_files = [target]
        elif target.is_dir():
            gift_files = list(find_gift_files(target))
        for gift in gift_files:
            errors = check_gift_file(gift)
            if errors:
                all_problems.extend(errors)

    for problem in all_problems:
        print(problem)

    return int(bool(all_problems))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
