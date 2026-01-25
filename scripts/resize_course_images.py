#!/usr/bin/env python3
"""
Resize course images to a max width/height while keeping aspect ratio.

Usage:
  python3 scripts/resize_course_images.py --course=ki6-8 --max-width=800

Only JPEG/PNG files under content/courses/<course>/**/images/ are touched.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Resize course images.")
    parser.add_argument("--course", required=True, help="Slug of the course folder (e.g., ki6-8).")
    parser.add_argument("--max-width", type=int, default=800, help="Maximum width in pixels.")
    parser.add_argument("--max-height", type=int, default=0, help="Optional height bound (0 for unconstrained).")
    return parser.parse_args()


def resize_image(path: Path, max_width: int, max_height: int) -> bool:
    from PIL import Image

    image = Image.open(path)
    original = image.size
    width, height = original
    ratio = min(1.0, max_width / width if max_width > 0 else 1.0)
    if max_height > 0:
        ratio = min(ratio, max_height / height if height else 1.0)
    if ratio >= 1.0:
        return False
    new_size = (max(1, int(width * ratio)), max(1, int(height * ratio)))
    image = image.resize(new_size, Image.LANCZOS)
    image.save(path, optimize=True)
    print(f"Resized {path} from {original} to {new_size}")
    return True


def main() -> int:
    try:
        args = parse_args()
    except SystemExit:
        return 1

    course_root = Path("content/courses") / args.course
    if not course_root.exists():
        print(f"Course folder {course_root} does not exist.", file=sys.stderr)
        return 1

    image_dirs = list(course_root.rglob("images"))
    if not image_dirs:
        print(f"No images directory found under {course_root}.", file=sys.stderr)
        return 0

    resized = 0
    try:
        from PIL import Image  # noqa: F401
    except ImportError:
        print("Pillow is required. Run `pip install pillow`.", file=sys.stderr)
        return 1

    for image_dir in image_dirs:
        for path in image_dir.iterdir():
            if not path.is_file() or path.suffix.lower() not in {".jpg", ".jpeg", ".png"}:
                continue
            if resize_image(path, args.max_width, args.max_height):
                resized += 1

    print(f"Done. Resized {resized} image(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
