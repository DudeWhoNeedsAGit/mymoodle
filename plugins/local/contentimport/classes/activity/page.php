<?php
// Page activity builder.

namespace local_contentimport\activity;

use local_contentimport\logger;
use local_contentimport\markdown_helper;
use stdClass;
use context_module;

defined('MOODLE_INTERNAL') || die();

class page extends base {
    public function handles(string $type): bool {
        return $type === 'page';
    }

    public function build(array $activity, stdClass $course, int $sectionnum, array $context): void {
        global $DB;

        $name = $activity['name'] ?? 'Page';
        logger::log_action('Creating page: ' . $name, (bool)$context['dryrun']);

        if (!$this->handle_existing($course, $sectionnum, 'page', $name, $activity, $context)) {
            return;
        }

        $module = $DB->get_record('modules', ['name' => 'page'], '*', MUST_EXIST);
        $moduleinfo = new stdClass();
        $moduleinfo->modulename = 'page';
        $moduleinfo->module = $module->id;
        $moduleinfo->section = $sectionnum;
        $moduleinfo->name = $name;
        $moduleinfo->intro = $activity['intro'] ?? markdown_helper::read_file($activity['introfile'] ?? '');
        $moduleinfo->introformat = FORMAT_MARKDOWN;
        $moduleinfo->content = $activity['content'] ?? markdown_helper::read_file($activity['contentfile'] ?? '');
        $moduleinfo->contentformat = FORMAT_MARKDOWN;
        $moduleinfo->visible = 1;

        if (!empty($context['dryrun'])) {
            return;
        }

        $cm = add_moduleinfo($moduleinfo, $course);
        $cmid = $cm->coursemodule ?? null;
        $modcontext = context_module::instance($cmid);
        $page = $DB->get_record('page', ['id' => $cm->instance], '*', MUST_EXIST);
        $sourcefile = $activity['sourcefile'] ?? ($activity['contentfile'] ?? $activity['introfile'] ?? $context['course_root']);

        $page->intro = markdown_helper::store_files_from_markdown(
            $moduleinfo->intro,
            $context['course_root'],
            dirname($sourcefile),
            $modcontext,
            'mod_page',
            'intro',
            0,
            false
        );
        $page->introformat = FORMAT_MARKDOWN;
        $page->content = markdown_helper::store_files_from_markdown(
            $moduleinfo->content,
            $context['course_root'],
            dirname($sourcefile),
            $modcontext,
            'mod_page',
            'content',
            0,
            false
        );
        $page->contentformat = FORMAT_MARKDOWN;
        $DB->update_record('page', $page);
    }
}
