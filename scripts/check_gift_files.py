#!/usr/bin/env python3
"""Simple linter wrapper for gift_lint."""

import sys
from pathlib import Path

from gift_lint import check_gift_file, find_gift_files


def main() -> int:
    import argparse

    parser = argparse.ArgumentParser(description="GIFT lint (with optional fix).")
    parser.add_argument(
        "--fix", action="store_true", help="Insert blank lines before questions."
    )
    parser.add_argument(
        "paths",
        nargs="*",
        help="Files or directories to lint; defaults to `content/courses/mathe6/quizzes/manual`.",
    )
    args = parser.parse_args()

    targets: list[Path] = []
    if args.paths:
        for raw in args.paths:
            target = Path(raw)
            if not target.exists():
                print(f"warning: {target} does not exist, skipping", file=sys.stderr)
                continue
            targets.append(target)
    else:
        targets.append(Path("content/courses/mathe6/quizzes/manual"))

    any_errors = False
    for target in targets:
        if target.is_file() and target.suffix.lower() == ".gift":
            gift_files = [target]
        else:
            gift_files = list(find_gift_files(target))
        for gift_file in sorted(gift_files):
            errors = check_gift_file(gift_file, fix=args.fix)
            if errors:
                any_errors = True
                for err in errors:
                    print(err)
    if any_errors:
        print(
            "\nRun `scripts/check_gift_files.py` after editing GIFT to catch spacing issues.",
            file=sys.stderr,
        )
        return 1
    print("GIFT lint: OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
