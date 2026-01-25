<?php
/**
 * CLI helper to materialize badges from a JSON spec into Moodle.
 */
define('CLI_SCRIPT', true);
$MOODLE_ROOT = '/opt/bitnami/moodle';
require_once($MOODLE_ROOT . '/config.php');
require_once($CFG->libdir . '/clilib.php');
require_once($CFG->libdir . '/badgeslib.php');

list($options, $unrecognized) = cli_get_params([
    'course' => null,
    'spec' => null,
    'help' => false,
], [
    'h' => 'help',
]);

if (!empty($options['help'])) {
    echo "Usage: php scripts/badge_cli.php --course=<shortname> --spec=<path>\n";
    echo "Reads <path> (JSON) and creates/updates badges for the course.\n";
    exit(0);
}

if (empty($options['course']) || empty($options['spec'])) {
    cli_error('Course shortname and spec path are required.');
}

$course = $DB->get_record('course', ['shortname' => $options['course']], '*', MUST_EXIST);
$specpath = realpath($options['spec']);
if ($specpath === false || !is_file($specpath)) {
    cli_error('Spec file not found: ' . $options['spec']);
}

$specdata = json_decode(file_get_contents($specpath), true);
if (!is_array($specdata)) {
    cli_error('Invalid JSON badge spec: ' . json_last_error_msg());
}

$badges = $specdata['badges'] ?? $specdata;
if (!is_array($badges) || empty($badges)) {
    cli_error('No badges defined in spec.');
}

$admin = get_admin();
if (!$admin) {
    cli_error('No admin user configured (set $CFG->siteadmins).');
}

global $USER;
$USER = $admin;

$course_root = dirname($specpath);
$errors = [];

foreach ($badges as $index => $definition) {
    $label = $definition['shortname'] ?? ('badge-' . ($index + 1));
    badge_cli_writeln("Processing badge $label...");
    try {
        process_badge_definition($definition, $course, $course_root);
    } catch (Exception $ex) {
        $msg = $ex->getMessage();
        if (property_exists($ex, 'debuginfo') && !empty($ex->debuginfo)) {
            $msg .= ' | ' . $ex->debuginfo;
        }
        $errors[] = $msg;
        badge_cli_writeln("  ERROR: " . $msg);
    }
}

if (!empty($errors)) {
    cli_error('Badge import completed with errors.');
}
badge_cli_writeln('Badge import completed.');
exit(0);

function process_badge_definition(array $definition, stdClass $course, string $course_root): void {
    global $CFG, $DB;
    $name = trim($definition['name'] ?? '');
    $shortname = trim($definition['shortname'] ?? '');
    $description = trim($definition['description'] ?? '');
    if ($name === '' || $shortname === '' || $description === '') {
        throw new Exception('Badge definition requires name, shortname and description.');
    }

    $image = $definition['image'] ?? null;
    $active = !empty($definition['active']);
    $autoissue = !empty($definition['autoissue']);

    // Moodle core badges do not have a dedicated \"shortname\" column; use the badge name as the stable lookup key.
    // Keep JSON \"shortname\" for human/dev convenience, but persist/identify by (courseid, name).
    $badge_record = $DB->get_record('badge', [
        'courseid' => $course->id,
        'type' => BADGE_TYPE_COURSE,
        'name' => $name,
    ]);
    $site = get_site();
    $urlparts = parse_url($CFG->wwwroot);
    $scheme = $urlparts['scheme'] ?? 'http';
    $host = $urlparts['host'] ?? '';
    if ($host === '') {
        $host = preg_replace('#^https?://#', '', $CFG->wwwroot);
        $host = strtok($host, '/') ?: 'localhost';
    }
    $issuerurl = $scheme . '://' . $host;

    $data = new stdClass();
    $data->name = $name;
    $data->description = $description;
    $data->version = $definition['version'] ?? '1';
    $data->language = $definition['language'] ?? current_language();
    $data->issuername = $definition['issuername'] ?? ($CFG->badges_defaultissuername ?: format_string($site->fullname));
    $data->issuerurl = $definition['issuerurl'] ?? $issuerurl;
    $data->issuercontact = $definition['issuercontact'] ?? ($CFG->badges_defaultissuercontact ?? '');
    $data->imagecaption = $definition['imagecaption'] ?? '';
    $data->expiry = 0;

    if ($badge_record === false) {
        $badge = badge::create_badge($data, $course->id);
        badge_cli_writeln("  Created badge {$badge->name}");
    } else {
        $badge = new badge($badge_record->id);
        $badge->update($data);
        $badge = new badge($badge->id);
        badge_cli_writeln("  Updated badge {$badge->name}");
    }

    if ($image !== null) {
        try {
            apply_badge_image($badge, resolve_image_path($image, $course_root));
        } catch (Exception $ex) {
            badge_cli_writeln('  WARN: ' . $ex->getMessage());
        }
    }

    $badge = reset_criteria($badge);
    $criteria = $definition['criteria'] ?? [];
    if (!empty($criteria)) {
        foreach ($criteria as $criterion) {
            create_badge_criterion($badge, $course, $criterion);
        }
    }

    if ($active) {
        $badge->set_status(BADGE_STATUS_ACTIVE);
        badge_cli_writeln('  Badge marked active.');
    } else {
        $badge->set_status(BADGE_STATUS_INACTIVE);
        badge_cli_writeln('  Badge left inactive.');
    }

    if ($autoissue && $badge->is_active() && $badge->has_criteria()) {
        $awards = $badge->review_all_criteria();
        badge_cli_writeln("  Auto-issued $awards awards.");
    }
}

function resolve_image_path(string $value, string $course_root): string {
    if ($value === '') {
        throw new Exception('Badge image path is empty.');
    }
    if (strpos($value, '/') === 0) {
        $resolved = $value;
    } else {
        $resolved = $course_root . '/' . ltrim($value, '/');
    }
    if (!is_file($resolved)) {
        throw new Exception("Badge image not found: $resolved");
    }
    return $resolved;
}

function apply_badge_image(badge $badge, string $source): void {
    if (!is_file($source)) {
        throw new Exception("Badge image missing: $source");
    }
    $tmp = tempnam(sys_get_temp_dir(), 'badgeimg');
    if ($tmp === false) {
        throw new Exception('Unable to create temp file for badge image.');
    }
    copy($source, $tmp);
    badges_process_badge_image($badge, $tmp);
    @unlink($tmp);
    badge_cli_writeln('  Uploaded badge image.');
}

function reset_criteria(badge $badge): badge {
    foreach ($badge->criteria as $type => $criterion) {
        if ($type === BADGE_CRITERIA_TYPE_OVERALL) {
            continue;
        }
        $criterion->delete();
    }
    return ensure_overall_criterion($badge);
}

function ensure_overall_criterion(badge $badge): badge {
    if (!isset($badge->criteria[BADGE_CRITERIA_TYPE_OVERALL])) {
        $overall = award_criteria::build([
            'criteriatype' => BADGE_CRITERIA_TYPE_OVERALL,
            'badgeid' => $badge->id,
            'method' => BADGE_CRITERIA_AGGREGATION_ALL,
        ]);
        $overall->save(['agg' => BADGE_CRITERIA_AGGREGATION_ALL]);
    }
    return new badge($badge->id);
}

function create_badge_criterion(badge $badge, stdClass $course, array $criterion): void {
    $type = $criterion['type'] ?? '';
    switch ($type) {
        case 'coursecompletion':
            add_course_completion_criterion($badge, $course, $criterion);
            break;
        case 'quizgrade':
            add_quiz_grade_criterion($badge, $course, $criterion);
            break;
        default:
            throw new Exception('Unsupported badge criterion type: ' . $type);
    }
}

function add_course_completion_criterion(badge $badge, stdClass $course, array $definition): void {
    $criterion = award_criteria::build([
        'criteriatype' => BADGE_CRITERIA_TYPE_COURSE,
        'badgeid' => $badge->id,
        'method' => BADGE_CRITERIA_AGGREGATION_ALL,
    ]);

    $params = [
        'course_' . $course->id => $course->id,
        'agg' => BADGE_CRITERIA_AGGREGATION_ALL,
    ];
    if (isset($definition['passinggrade'])) {
        $params['grade_' . $course->id] = $definition['passinggrade'];
    }
    $criterion->save($params);
    badge_cli_writeln('  Added course completion criterion.');
}

function add_quiz_grade_criterion(badge $badge, stdClass $course, array $definition): void {
    global $DB;
    $slug = trim($definition['activityshortname'] ?? '');
    if ($slug === '') {
        throw new Exception('quizgrade criterion requires activityshortname.');
    }

    $record = $DB->get_record_sql(
        "SELECT cm.id AS cmid
           FROM {course_modules} cm
           JOIN {modules} m ON m.id = cm.module
          WHERE cm.course = :course
            AND m.name = 'quiz'
            AND cm.idnumber = :slug
          LIMIT 1",
        ['course' => $course->id, 'slug' => $slug]
    );
    if (!$record) {
        throw new Exception('Unable to find quiz with shortname/idnumber "' . $slug . '" in course.');
    }

    $params = [
        'module_' . $record->cmid => $record->cmid,
        'agg' => BADGE_CRITERIA_AGGREGATION_ALL,
    ];
    if (isset($definition['passinggrade'])) {
        $params['grade_' . $record->cmid] = $definition['passinggrade'];
    }

    $criterion = award_criteria::build([
        'criteriatype' => BADGE_CRITERIA_TYPE_ACTIVITY,
        'badgeid' => $badge->id,
        'method' => BADGE_CRITERIA_AGGREGATION_ALL,
    ]);
    $criterion->save($params);
    badge_cli_writeln('  Added quiz grade criterion.');
}

function badge_cli_writeln(string $line): void {
    fwrite(STDOUT, $line . "\n");
}
