<?php
// Forum activity builder.

namespace local_contentimport\activity;

use local_contentimport\logger;
use local_contentimport\markdown_helper;
use stdClass;
use context_module;

defined('MOODLE_INTERNAL') || die();

class forum extends base {
    public function handles(string $type): bool {
        return $type === 'forum';
    }

    public function build(array $activity, stdClass $course, int $sectionnum, array $context): void {
        global $DB;

        $name = $activity['name'] ?? 'Forum';
        logger::log_action('Creating forum: ' . $name, (bool)$context['dryrun']);

        if (!$this->handle_existing($course, $sectionnum, 'forum', $name, $activity, $context)) {
            return;
        }

        $module = $DB->get_record('modules', ['name' => 'forum'], '*', MUST_EXIST);
        $moduleinfo = new stdClass();
        $moduleinfo->modulename = 'forum';
        $moduleinfo->module = $module->id;
        $moduleinfo->section = $sectionnum;
        $moduleinfo->name = $name;
        $moduleinfo->intro = $activity['intro'] ?? markdown_helper::read_file($activity['introfile'] ?? '');
        $moduleinfo->introformat = FORMAT_MARKDOWN;
        $moduleinfo->type = 'general';
        $moduleinfo->visible = 1;

        if (!empty($context['dryrun'])) {
            return;
        }

        $cm = add_moduleinfo($moduleinfo, $course);
        $cmid = $cm->coursemodule ?? null;
        $modcontext = context_module::instance($cmid);
        $forum = $DB->get_record('forum', ['id' => $cm->instance]);
        if ($forum) {
            $sourcefile = $activity['sourcefile'] ?? ($activity['introfile'] ?? $context['course_root']);
            $forum->intro = markdown_helper::store_files_from_markdown(
                $moduleinfo->intro,
                $context['course_root'],
                dirname($sourcefile),
                $modcontext,
                'mod_forum',
                'intro',
                0,
                false
            );
            $forum->introformat = FORMAT_MARKDOWN;
            $DB->update_record('forum', $forum);
        }
    }
}
