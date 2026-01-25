<?php
// Assignment activity builder.

namespace local_contentimport\activity;

use local_contentimport\logger;
use local_contentimport\markdown_helper;
use stdClass;
use context_module;

defined('MOODLE_INTERNAL') || die();

class assign extends base {
    public function handles(string $type): bool {
        return $type === 'assign';
    }

    public function build(array $activity, stdClass $course, int $sectionnum, array $context): void {
        global $DB;

        $name = $activity['name'] ?? 'Assignment';
        logger::log_action('Creating assignment: ' . $name, (bool)$context['dryrun']);

        if (!$this->handle_existing($course, $sectionnum, 'assign', $name, $activity, $context)) {
            return;
        }

        $module = $DB->get_record('modules', ['name' => 'assign'], '*', MUST_EXIST);
        $moduleinfo = new stdClass();
        $moduleinfo->modulename = 'assign';
        $moduleinfo->module = $module->id;
        $moduleinfo->section = $sectionnum;
        $moduleinfo->name = $name;
        $moduleinfo->intro = $activity['intro'] ?? markdown_helper::read_file($activity['introfile'] ?? '');
        $moduleinfo->introformat = FORMAT_MARKDOWN;
        $moduleinfo->alwaysshowdescription = 1;
        $moduleinfo->submissiondrafts = 0;
        $moduleinfo->requiresubmissionstatement = 0;
        $moduleinfo->sendnotifications = 0;
        $moduleinfo->sendlatenotifications = 0;
        $moduleinfo->duedate = 0;
        $moduleinfo->cutoffdate = 0;
        $moduleinfo->gradingduedate = 0;
        $moduleinfo->allowsubmissionsfromdate = 0;
        $moduleinfo->grade = 0;
        $moduleinfo->completionsubmit = 0;
        $moduleinfo->teamsubmission = 0;
        $moduleinfo->requireallteammemberssubmit = 0;
        $moduleinfo->blindmarking = 0;
        $moduleinfo->markingworkflow = 0;
        $moduleinfo->markingallocation = 0;
        $moduleinfo->preventsubmissionnotingroup = 0;
        $moduleinfo->maxattempts = 1;
        $moduleinfo->attemptreopenmethod = 'untilpass';
        $moduleinfo->assignsubmission_onlinetext_enabled = 1;
        $moduleinfo->assignsubmission_onlinetext_wordlimit_enabled = 0;
        $moduleinfo->assignsubmission_onlinetext_wordlimit = 0;
        $moduleinfo->assignsubmission_file_enabled = 1;
        $moduleinfo->assignsubmission_file_maxfiles = 1;
        $moduleinfo->assignsubmission_file_maxsizebytes = 0;
        $moduleinfo->assignsubmission_file_filetypes = '';
        $moduleinfo->visible = 1;

        if (!empty($context['dryrun'])) {
            return;
        }

        $cm = add_moduleinfo($moduleinfo, $course);
        $cmid = $cm->coursemodule ?? null;
        $modcontext = context_module::instance($cmid);
        $assign = $DB->get_record('assign', ['id' => $cm->instance]);
        if ($assign) {
            $sourcefile = $activity['sourcefile'] ?? ($activity['introfile'] ?? $context['course_root']);
            $assign->intro = markdown_helper::store_files_from_markdown(
                $moduleinfo->intro,
                $context['course_root'],
                dirname($sourcefile),
                $modcontext,
                'mod_assign',
                'intro',
                0,
                false
            );
            $assign->introformat = FORMAT_MARKDOWN;
            $DB->update_record('assign', $assign);
        }
    }
}
