<?php
// Activity builder contract.

namespace local_contentimport\activity;

use context;
use stdClass;

defined('MOODLE_INTERNAL') || die();

interface contract {
    public function handles(string $type): bool;

    public function build(array $activity, stdClass $course, int $sectionnum, array $context): void;
}
