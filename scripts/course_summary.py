#!/usr/bin/env python3
import argparse
import json
from pathlib import Path
from typing import Iterable


def read_text(path: Path) -> str:
    if not path.exists():
        return ''
    return path.read_text(encoding='utf-8').strip()


def resolve_path(course_root: Path, repo_root: Path, reference: str) -> Path:
    reference = reference.strip().lstrip('/')
    if reference.startswith('content/'):
        return repo_root / reference
    return course_root / reference


def merge_markdown(files: Iterable[Path]) -> str:
    lines = []
    for file in files:
        text = read_text(file)
        if not text:
            continue
        lines.append(text)
    return '\n\n'.join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description='Create a combined Markdown summary from a course manifest.')
    parser.add_argument('--manifest', default='content/courses/ki6-8/manifest.json', help='Path to the manifest file.')
    parser.add_argument('--output', default=None, help='Path to the output Markdown (stdout if omitted).')
    args = parser.parse_args()

    manifest_path = Path(args.manifest)
    if not manifest_path.exists():
        raise SystemExit(f'Manifest not found: {manifest_path}')

    course_root = manifest_path.parent
    repo_root = Path.cwd()
    course_data = json.loads(manifest_path.read_text(encoding='utf-8'))
    course = course_data.get('course', {})

    lines = []
    lines.append(f"# {course.get('fullname', 'Course Summary')}")
    lines.append('')
    summaryfile = course.get('summaryfile', '')
    if summaryfile:
        summary_text = read_text(resolve_path(course_root, repo_root, summaryfile))
        if summary_text:
            lines.append(summary_text)
            lines.append('')

    sections = course_data.get('sections', [])
    for section in sections:
        number = section.get('number')
        name = section.get('name', 'Section')
        lines.append(f"## Lektion {number}: {name}")
        summaryfile = section.get('summaryfile', '')
        if summaryfile:
            section_text = read_text(resolve_path(course_root, repo_root, summaryfile))
            if section_text:
                lines.append(section_text)
        book_slug = section.get('book', '')
        if book_slug:
            books = {book['slug']: book for book in course_data.get('books', [])}
            book = books.get(book_slug)
            if book:
                lines.append('')
                lines.append(f"### Buch: {book.get('name')}")
                intro = book.get('introfile', '')
                if intro:
                    intro_text = read_text(resolve_path(course_root, repo_root, intro))
                    if intro_text:
                        lines.append(intro_text)
                for chapter in book.get('chapters', []):
                    title = chapter.get('title')
                    file = chapter.get('file')
                    if file:
                        chapter_text = read_text(resolve_path(course_root, repo_root, file))
                        if chapter_text:
                            if title:
                                lines.append(f"#### {title}")
                            lines.append(chapter_text)
        lines.append('')

    quizzes = course_data.get('quizzes', [])
    if quizzes:
        lines.append("## Quiz-Highlights")
    for quiz in quizzes:
        slug = quiz.get('slug')
        name = quiz.get('name')
        lines.append(f"### {name or slug}")
        intro = read_text(resolve_path(course_root, repo_root, quiz.get('introfile', '')))
        if intro:
            lines.append(intro)
        questions_file = quiz.get('questionsfile')
        if questions_file:
            questions_json = resolve_path(course_root, repo_root, questions_file)
            if questions_json.exists():
                data = json.loads(questions_json.read_text(encoding='utf-8'))
                for q in data.get('questions', []):
                    lines.append(f"- **{q.get('type')}**: {q.get('text')}")
    output = '\n'.join(lines).rstrip() + '\n'

    if args.output:
        Path(args.output).write_text(output, encoding='utf-8')
    else:
        print(output)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
