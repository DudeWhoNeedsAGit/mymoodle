<?php
// Markdown and file handling helpers.

namespace local_contentimport;

use context;

defined('MOODLE_INTERNAL') || die();

class markdown_helper {
    public static function read_file(string $path): string {
        if (!$path || !file_exists($path)) {
            return '';
        }
        return trim(file_get_contents($path));
    }

    public static function is_local_link(string $link): bool {
        $link = trim($link);
        if ($link === '') {
            return false;
        }
        if (preg_match('/^(https?:|mailto:|tel:|#|@@PLUGINFILE@@|data:|javascript:)/i', $link)) {
            return false;
        }
        return true;
    }

    public static function extract_links(string $markdown): array {
        $links = [];
        if ($markdown === '') {
            return $links;
        }
        if (preg_match_all('/!\\[[^\\]]*\\]\\(([^)]+)\\)/', $markdown, $matches)) {
            $links = array_merge($links, $matches[1]);
        }
        if (preg_match_all('/\\[[^\\]]+\\]\\(([^)]+)\\)/', $markdown, $matches)) {
            $links = array_merge($links, $matches[1]);
        }
        $links = array_map('trim', $links);
        return array_values(array_unique($links));
    }

    public static function resolve_content_path(string $link, string $course_root, string $current_dir): ?array {
        $link = trim($link);
        if (!self::is_local_link($link)) {
            return null;
        }
        $full = '';
        if (strpos($link, '/content/') === 0) {
            $full = $link;
        } else if (strpos($link, '/') === 0) {
            return null;
        } else {
            $full = rtrim($current_dir, '/') . '/' . $link;
        }

        if (!file_exists($full) || !is_file($full)) {
            return null;
        }

        $course_root = rtrim($course_root, '/');
        if (strpos($full, $course_root . '/') === 0) {
            $relative = substr($full, strlen($course_root) + 1);
        } else {
            $relative = basename($full);
        }

        return [$full, $relative];
    }

    public static function store_files_from_markdown(
        string $markdown,
        string $course_root,
        string $current_dir,
        context $context,
        string $component,
        string $filearea,
        int $itemid,
        bool $dryrun,
        bool $cleararea = true
    ): string {
        if ($markdown === '') {
            return '';
        }

        $links = self::extract_links($markdown);
        if (empty($links)) {
            return $markdown;
        }

        if (!$dryrun && $cleararea) {
            $fs = get_file_storage();
            $fs->delete_area_files($context->id, $component, $filearea, $itemid);
        }

        foreach ($links as $link) {
            $resolved = self::resolve_content_path($link, $course_root, $current_dir);
            if (!$resolved) {
                continue;
            }
            [$full, $relative] = $resolved;
            $relative = ltrim($relative, '/');
            $filename = basename($relative);
            $filepath = dirname($relative);
            $filepath = ($filepath === '.' ? '/' : '/' . trim($filepath, '/') . '/');

            if (!$dryrun) {
                $fs = get_file_storage();
                $record = [
                    'contextid' => $context->id,
                    'component' => $component,
                    'filearea' => $filearea,
                    'itemid' => $itemid,
                    'filepath' => $filepath,
                    'filename' => $filename,
                ];
                if ($fs->file_exists($context->id, $component, $filearea, $itemid, $filepath, $filename)) {
                    $existing = $fs->get_file($context->id, $component, $filearea, $itemid, $filepath, $filename);
                    if ($existing) {
                        $existing->delete();
                    }
                }
                $fs->create_file_from_pathname($record, $full);
            }

            $markdown = str_replace($link, '@@PLUGINFILE@@/' . $relative, $markdown);
        }

        return $markdown;
    }
}
