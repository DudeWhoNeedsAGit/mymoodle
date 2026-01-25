<?php
// Label activity builder.

namespace local_contentimport\activity;

use local_contentimport\logger;
use local_contentimport\markdown_helper;
use stdClass;
use context_module;

defined('MOODLE_INTERNAL') || die();

class label extends base {
    public function handles(string $type): bool {
        return $type === 'label';
    }

    public function build(array $activity, stdClass $course, int $sectionnum, array $context): void {
        global $DB;

        $name = $activity['name'] ?? 'Label';
        logger::log_action('Creating label: ' . $name, (bool)$context['dryrun']);

        if (!$this->handle_existing($course, $sectionnum, 'label', $name, $activity, $context)) {
            return;
        }

        $module = $DB->get_record('modules', ['name' => 'label'], '*', MUST_EXIST);
        $moduleinfo = new stdClass();
        $moduleinfo->modulename = 'label';
        $moduleinfo->module = $module->id;
        $moduleinfo->section = $sectionnum;
        $moduleinfo->name = $name;
        $moduleinfo->intro = $activity['text'] ?? markdown_helper::read_file($activity['textfile'] ?? '');
        $moduleinfo->introformat = FORMAT_MARKDOWN;
        $moduleinfo->visible = 1;

        if (!empty($context['dryrun'])) {
            return;
        }

        $cm = add_moduleinfo($moduleinfo, $course);
        $cmid = $cm->coursemodule ?? null;
        $modcontext = context_module::instance($cmid);
        $label = $DB->get_record('label', ['id' => $cm->instance], '*', MUST_EXIST);
        $sourcefile = $activity['sourcefile'] ?? ($activity['textfile'] ?? $context['course_root']);

        $label->intro = markdown_helper::store_files_from_markdown(
            $moduleinfo->intro,
            $context['course_root'],
            dirname($sourcefile),
            $modcontext,
            'mod_label',
            'intro',
            0,
            false
        );
        $label->introformat = FORMAT_MARKDOWN;
        $DB->update_record('label', $label);
    }
}
