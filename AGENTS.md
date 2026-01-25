# Agent Guidelines: Content Importer

This repo uses a local Moodle plugin + CLI to import courses from Markdown + JSON.
Use this guide when adding content or changing the importer.

## Entry Points
- CLI: `plugins/local/contentimport/cli/import.php`
- Wrapper: `scripts/import_content.sh`
- Make target: `make content-import`

## How to run
- Import all courses (overwrite existing): `make content-import`
- Single course: `MANIFEST=/content/courses/<slug>/manifest.json ./scripts/import_content.sh`
- Update matching activities only: `UPDATE=1 ./scripts/import_content.sh`
- Dry run: `DRY_RUN=1 ./scripts/import_content.sh`

## Course scaffolding
Each course lives under:
```
content/
  courses/
    <slug>/
      manifest.json
      course.md
      sections/
        01-*.md
      books/
        <book-slug>/
          intro.md
          01-*.md
      quizzes/
        <quiz-slug>/
          intro.md
          questions.json
```

## manifest.json schema (summary)
- `course`: fullname, shortname, categoryid, summaryfile, format, numsections
- `sections[]`: number, name, summaryfile, book, activities[]
- `books[]`: slug, name, introfile, chapters[]
- `quizzes[]`: slug, name, introfile, questionsfile, grade
- `selfenrol`: enabled, roleid, enrolperiod

See `docs/content-import.md` for full examples.

## Markdown support
Stored as `FORMAT_MARKDOWN` (no conversion).
Supported:
- Course summary (`course.md`)
- Section summaries (`sections/*.md`)
- Book intro + chapters (`books/*/*.md`)
- Page + label activity text
- Quiz intro

Local file links in Markdown (relative paths or `/content/...`) are uploaded to the
activity file area and rewritten to `@@PLUGINFILE@@/...`.

## Quiz JSON support
Questions are converted to GIFT and imported into the quiz question bank.
Supported types:
- `multichoice`
- `truefalse`
- `shortanswer`

See `docs/content-import.md` for JSON examples.

## Update vs Overwrite
- `OVERWRITE=1`: replaces all modules in the course.
- `UPDATE=1`: only replaces matching activities by name/slug.

## Changes to Moodle core
Do NOT edit Moodle core code. All importer behavior must live in:
- `plugins/local/contentimport/`
- `scripts/`

## Validate changes
- PHP syntax: `php -l plugins/local/contentimport/cli/import.php`
- Import: `make content-import` or `UPDATE=1 ./scripts/import_content.sh`
