from __future__ import annotations

import re
from pathlib import Path
from typing import Iterable


def check_gift_file(path: Path, fix: bool = False) -> list[str]:
    errors: list[str] = []
    blank_lines = 0
    question_count = 0
    lines = path.read_text(encoding="utf-8").splitlines()
    new_lines: list[str] = []
    for index, line in enumerate(lines):
        stripped = line.strip()
        if stripped == "":
            blank_lines += 1
            new_lines.append(line)
            continue
        if stripped.startswith("::"):
            if question_count and blank_lines == 0:
                errors.append(
                    f"{path}:{index + 1} Missing blank line before question \"{stripped}\""
                )
                if fix:
                    new_lines.append("")
                    blank_lines = 1
            question_count += 1
            blank_lines = 0
            new_lines.append(line)
            continue
        blank_lines = 0
        new_lines.append(line)

        if "#" in line:
            prefix, suffix = line.split("#", 1)
            escaped = re.sub(r"(?<!\\)=", r"\\=", suffix)
            if escaped != suffix:
                errors.append(
                    f"{path}:{index + 1} Escape '=' in feedback after '#' to prevent duplicate answers"
                )
                if fix:
                    line = prefix + "#" + escaped
                    new_lines[-1] = line
    if fix and new_lines:
        path.write_text("\n".join(new_lines).rstrip() + "\n", encoding="utf-8")
    return errors


def find_gift_files(root: Path) -> Iterable[Path]:
    yield from sorted(root.rglob("*.gift"))
