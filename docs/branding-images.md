# Branding Images Plan (Moodle)

This repo runs Moodle (Bitnami) and we do not edit Moodle core files. Branding is done via:
- Moodle UI settings (recommended for logos/favicon).
- Course/content assets under `content/` (Markdown attachments and badge icons).
- Optional: a custom theme plugin (only if UI settings are not enough).

## What To Replace (High Value Targets)

### 1) Site logo (header) + compact logo
Where it appears:
- Top navigation/header, login pages, some emails.

Replace with:
- `logo` (full): horizontal lockup with name.
- `compact logo`: square/mark-only version.

### 2) Favicon / browser tab icon
Where it appears:
- Browser tab, bookmarks.

Replace with:
- 32x32 and/or 48x48 favicon.

### 3) Login page background / hero image (optional)
Where it appears:
- Login page (depends on theme).

Replace with:
- Subtle background illustration/pattern (low distraction).

### 4) Course image (M6) + category image (optional)
Where it appears:
- Course cards / course overview blocks.

Replace with:
- One "course cover" image per course.

### 5) Badge icons (per lesson + course badge)
Where it appears:
- Badge list, user profile badges, notifications.

Replace with:
- Consistent badge icon set.

In this repo you already have:
- `content/courses/mathe6/badges.json` (expects images like `badges/m6_l01.png`, `badges/m6_math_wizard.png`)
- Folder placeholder: `content/courses/mathe6/badges/`

## Image Prompts (Templates For LLMs)

Fill in these brand variables once, then reuse:
- Brand name: `<BRAND_NAME>`
- Primary color: `<HEX_PRIMARY>`
- Secondary color: `<HEX_SECONDARY>`
- Accent color: `<HEX_ACCENT>`
- Style keywords: e.g. "friendly", "clean", "school", "minimal", "modern-flat", "hand-drawn"

### A) Site logo (horizontal)
Output:
- PNG with transparent background, 1600x400 (safe) or SVG if supported by your generator.

Prompt:
\"\"\"
Design a clean horizontal logo for a Moodle learning site.
Text: \"<BRAND_NAME>\" (exact spelling).
Style: <STYLE_KEYWORDS>. Suitable for a school learning platform.
Colors: primary <HEX_PRIMARY>, secondary <HEX_SECONDARY>, accent <HEX_ACCENT>.
Include a simple mark/icon that can also work alone as a square logo.
Deliver: PNG, transparent background, 1600x400. Keep generous padding.
\"\"\"

### B) Compact logo (square mark)
Output:
- PNG with transparent background, 512x512.

Prompt:
\"\"\"
Create a square app-style logo mark for \"<BRAND_NAME>\".
No text, only the icon/mark. Must remain recognizable at small sizes.
Style: <STYLE_KEYWORDS>. Colors: <HEX_PRIMARY>, <HEX_ACCENT>.
Deliver: PNG, transparent background, 512x512.
\"\"\"

### C) Favicon
Output:
- PNG 512x512 (then convert to .ico), or directly .ico if supported.

Prompt:
\"\"\"
Create a very simple favicon icon for \"<BRAND_NAME>\".
No text. High contrast. Works at 16x16 and 32x32.
Use 1-2 colors max from: <HEX_PRIMARY>, <HEX_ACCENT>.
Deliver: PNG, transparent background, 512x512.
\"\"\"

### D) Login background (optional)
Output:
- JPG/PNG 1920x1080 (or 2560x1440), subtle.

Prompt:
\"\"\"
Create a subtle, low-distraction login page background for a Moodle learning site.
Theme: mathematics + learning, age 10-12, friendly but not childish.
Style: <STYLE_KEYWORDS>. Colors: mostly white/light background with accents of <HEX_PRIMARY> and <HEX_SECONDARY>.
Leave space in the center for a login form (avoid busy detail there).
Deliver: PNG or JPG, 1920x1080.
\"\"\"

### E) Course cover image (Mathe 6)
Output:
- 1200x600 (safe for many card layouts) or 1024x512.

Prompt:
\"\"\"
Create a course cover image for \"Mathe 6\".
Theme: math symbols and friendly geometry shapes, clean layout, readable.
Include the text: \"Mathe 6\".
Style: <STYLE_KEYWORDS>. Colors: <HEX_PRIMARY>, <HEX_SECONDARY>, light background.
Deliver: PNG, 1200x600.
\"\"\"

### F) Badge icon set (Mathe 6 lessons)
Output:
- PNG 512x512 transparent (Moodle will resize).

Prompt (base style for the whole set):
\"\"\"
Design a badge icon in a consistent set for a Moodle course.
Shape: circular or shield outline, with a clear symbol in the center.
Style: <STYLE_KEYWORDS>, clean and high contrast, suitable for kids 10-12.
Colors: use <HEX_PRIMARY> as base, accent <HEX_ACCENT>.
Deliver: PNG, transparent background, 512x512.
\"\"\"

Prompt additions per badge:
- For lesson badges `M6_LXX_PASS`: add a small \"XX\" number label (01..24) and a theme symbol (e.g., compass, ruler, pi, fraction bar, angles).
- For `M6_MATH_WIZARD`: a trophy/star/hat symbol (stronger, more "final").

## How To Insert / Configure In Moodle (No Core Edits)

### Site logo + favicon (recommended path)
In Moodle (admin):
- Site administration -> Appearance -> Logos
  - Upload: Logo
  - Upload: Compact logo
  - Upload: Favicon

If your theme uses separate settings:
- Site administration -> Appearance -> Themes -> Theme settings (or Boost)

After changes:
- Purge caches: Site administration -> Development -> Purge caches

### Badge icons (this repo)
1) Put files under:
   - `content/courses/mathe6/badges/`
2) Ensure `content/courses/mathe6/badges.json` references them (relative paths like `badges/m6_l01.png`).
3) Re-import/apply:
   - `SET_COMPLETION=quiz BADGES=1 ./scripts/import_content.sh`

### Course cover image
Options:
1) Manual (UI): Course -> Settings -> Course image (varies by theme/block).
2) Automated (future): extend importer to set `course->overviewfiles` (requires Moodle file API work).

## Notes / Constraints
- Do not edit `moodle_src/moodle/pix/moodlelogo.*` or any Moodle core image files.
- Prefer PNG with transparency for logos and badges.
- Keep badge icons simple: Moodle will display them small in many places.

