<?php
// Apply assignment grading + completion defaults for a course.
//
// Why: Assignments created by our importer may be ungraded (grade=0), which means
// no grade items are created. Completion rules like "passing grade" then cannot work.

define('CLI_SCRIPT', true);

require(__DIR__ . '/../../../config.php');
require_once($CFG->libdir . '/clilib.php');
require_once($CFG->dirroot . '/mod/assign/lib.php');
require_once($CFG->libdir . '/gradelib.php');

global $DB;

[$options, $unrecognized] = cli_get_params(
    [
        'help' => false,
        'courseid' => null,
        'course-shortname' => null,
        'grademax' => 10,
        'gradepass' => 2,
        'force' => false,
    ],
    [
        'h' => 'help',
    ]
);

if (!empty($options['help'])) {
    $help = <<<EOF
Set assignment grading + completion defaults for a course.

Options:
  --courseid=<id>               Moodle course id
  --course-shortname=<short>    Moodle course shortname (e.g. M6)
  --grademax=<n>                Assignment max grade (default: 10)
  --gradepass=<n>               Passing grade (default: 2)
  --force                        Overwrite existing values (default: off)

Examples:
  php local/contentimport/cli/set_assign_rules.php --course-shortname=M6 --force
  php local/contentimport/cli/set_assign_rules.php --courseid=88 --grademax=10 --gradepass=2

EOF;
    echo $help;
    exit(0);
}

$course = null;
if (!empty($options['courseid'])) {
    $course = $DB->get_record('course', ['id' => (int)$options['courseid']], '*', MUST_EXIST);
} else if (!empty($options['course-shortname'])) {
    $course = $DB->get_record('course', ['shortname' => $options['course-shortname']], '*', MUST_EXIST);
} else {
    cli_error('Missing --courseid or --course-shortname');
}

$grademax = (int)$options['grademax'];
$gradepass = (float)$options['gradepass'];
$force = !empty($options['force']);

$assigns = $DB->get_records('assign', ['course' => $course->id], 'id ASC');
if (!$assigns) {
    echo "No assignments found in course {$course->shortname} ({$course->id}).\n";
    exit(0);
}

echo "Course: {$course->shortname} ({$course->id})\n";
echo "Assignments: " . count($assigns) . "\n";
echo "Target grademax={$grademax} gradepass={$gradepass} force=" . ($force ? '1' : '0') . "\n";

foreach ($assigns as $assign) {
    $cm = get_coursemodule_from_instance('assign', $assign->id, $course->id, false, MUST_EXIST);

    // 1) Ensure assignment is graded so a grade item exists.
    $needsgrade = ($assign->grade == 0);
    if ($force || $needsgrade) {
        if ($assign->grade != $grademax) {
            $assign->grade = $grademax;
            $DB->update_record('assign', $assign);
        }
    }

    // 2) Ensure grade item exists/updated in gradebook.
    $assignforgrade = (object)[
        'id' => $assign->id,
        'course' => $course->id,
        'courseid' => $course->id,
        'name' => $assign->name,
        'grade' => $assign->grade,
        'cmidnumber' => $cm->idnumber ?? '',
    ];
    assign_grade_item_update($assignforgrade);

    // 3) Set gradepass.
    $gradeitem = grade_item::fetch([
        'courseid' => $course->id,
        'itemmodule' => 'assign',
        'iteminstance' => $assign->id,
        'itemnumber' => 0,
    ]);
    if ($gradeitem) {
        if ($force || empty($gradeitem->gradepass)) {
            $gradeitem->gradepass = $gradepass;
            $gradeitem->update();
        }
    }

    // 4) Completion: passing grade.
    $cmrec = $DB->get_record('course_modules', ['id' => $cm->id], '*', MUST_EXIST);
    if ($force || (int)$cmrec->completion === 0) {
        $cmrec->completion = 2;
        $cmrec->completionview = 0;
        $cmrec->completionpassgrade = 1;
        $cmrec->completiongradeitemnumber = 0;
        $cmrec->completionexpected = 0;
        $DB->update_record('course_modules', $cmrec);
    }

    echo "OK assign={$assign->id} cmid={$cm->id} grade={$assign->grade}\n";
}

echo "Done.\n";
