<?php
// Shared activity helpers.

namespace local_contentimport\activity;

use cm_info;
use stdClass;

defined('MOODLE_INTERNAL') || die();

abstract class base implements contract {
    protected function find_course_module(stdClass $course, int $sectionnum, string $modname, string $name): ?cm_info {
        $modinfo = get_fast_modinfo($course->id);
        $sections = $modinfo->get_sections();
        if (empty($sections[$sectionnum])) {
            return null;
        }
        foreach ($sections[$sectionnum] as $cmid) {
            $cm = $modinfo->get_cm($cmid);
            if ($cm->modname === $modname && $cm->name === $name) {
                return $cm;
            }
        }
        return null;
    }

    protected function handle_existing(stdClass $course, int $sectionnum, string $modname, string $name, array $activity, array $context): bool {
        $update = (bool)($context['update'] ?? false);
        if (!$update) {
            return true;
        }
        $replace = isset($activity['replace']) ? (bool)$activity['replace'] : $update;
        $existing = $this->find_course_module($course, $sectionnum, $modname, $name);
        if ($existing && $replace) {
            course_delete_module($existing->id);
        } else if ($existing && !$replace) {
            return false;
        }
        return true;
    }
}
