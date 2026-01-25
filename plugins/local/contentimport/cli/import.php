<?php
// Content import CLI for markdown-based courses.
// Author: AI

define('CLI_SCRIPT', true);

require_once(__DIR__ . '/../../../config.php');
require_once($CFG->libdir . '/clilib.php');
require_once($CFG->dirroot . '/course/lib.php');
require_once($CFG->dirroot . '/course/modlib.php');
require_once($CFG->dirroot . '/lib/modinfolib.php');
require_once($CFG->dirroot . '/lib/questionlib.php');
require_once($CFG->dirroot . '/question/editlib.php');
require_once($CFG->dirroot . '/question/format.php');
require_once($CFG->dirroot . '/mod/quiz/lib.php');
require_once($CFG->dirroot . '/mod/quiz/locallib.php');
require_once($CFG->dirroot . '/local/contentimport/classes/logger.php');
require_once($CFG->dirroot . '/local/contentimport/classes/markdown_helper.php');
require_once($CFG->dirroot . '/local/contentimport/classes/section_parser.php');
require_once($CFG->dirroot . '/local/contentimport/classes/activity/contract.php');
require_once($CFG->dirroot . '/local/contentimport/classes/activity/base.php');
require_once($CFG->dirroot . '/local/contentimport/classes/activity/book.php');
require_once($CFG->dirroot . '/local/contentimport/classes/activity/page.php');
require_once($CFG->dirroot . '/local/contentimport/classes/activity/label.php');
require_once($CFG->dirroot . '/local/contentimport/classes/activity/forum.php');
require_once($CFG->dirroot . '/local/contentimport/classes/activity/assign.php');
require_once($CFG->dirroot . '/local/contentimport/classes/activity/quiz.php');

use local_contentimport\logger;
use local_contentimport\markdown_helper;
use local_contentimport\section_parser;
use local_contentimport\activity\book as book_activity;
use local_contentimport\activity\page as page_activity;
use local_contentimport\activity\label as label_activity;
use local_contentimport\activity\forum as forum_activity;
use local_contentimport\activity\assign as assign_activity;
use local_contentimport\activity\quiz as quiz_activity;

if (getenv('CONTENTIMPORT_DEBUG')) {
    $CFG->debug = DEBUG_DEVELOPER;
    $CFG->debugdisplay = 1;
    set_exception_handler(function (Throwable $e): void {
        fwrite(STDERR, $e->getMessage() . PHP_EOL);
        fwrite(STDERR, $e->getTraceAsString() . PHP_EOL);
        exit(1);
    });
}

if (!defined('CONTENTIMPORT_SKIP_EXEC')) {
    list($options, $unrecognized) = cli_get_params([
        'manifest' => null,
        'categoryid' => null,
        'dry-run' => false,
        'overwrite' => false,
        'update' => false,
        'help' => false,
    ], [
        'h' => 'help',
    ]);

    if (!empty($options['help']) || empty($options['manifest'])) {
        $help = "Content import CLI\n\n" .
            "Options:\n" .
            "  --manifest=/path/to/manifest.json   Required\n" .
            "  --categoryid=ID                    Override category id\n" .
            "  --overwrite                        Update existing course by shortname\n" .
            "  --update                           Update matching activities only\n" .
            "  --dry-run                          Print actions only\n" .
            "  -h, --help                         Show help\n";
        echo $help;
        exit(0);
    }

    $manifestpath = $options['manifest'];
    if (!file_exists($manifestpath)) {
        cli_error('Manifest not found: ' . $manifestpath);
    }

    contentimport_run($manifestpath, $options);
    exit(0);
}

function gift_from_questions(array $questions): string {
    $lines = [];
    foreach ($questions as $index => $question) {
        $type = $question['type'] ?? '';
        $name = $question['name'] ?? ('Question ' . ($index + 1));
        $text = $question['text'] ?? $question['question'] ?? '';
        if (is_array($text)) {
            $text = implode("\n", $text);
        }
        $text = trim($text);
        if ($text === '') {
            continue;
        }

        if ($type === 'multichoice') {
            $single = (bool)($question['single'] ?? true);
            $answers = $question['answers'] ?? [];
            $answerlines = [];
            foreach ($answers as $answer) {
                $fraction = isset($answer['fraction']) ? (float)$answer['fraction'] : 0.0;
            $answertext = $answer['text'] ?? '';
            if (is_array($answertext)) {
                $answertext = implode("\n", $answertext);
            }
                if ($fraction >= 0.999) {
                    $answerlines[] = '=' . $answertext;
                } else if ($fraction <= 0.001) {
                    $answerlines[] = '~' . $answertext;
                } else {
                    $percent = (int)round($fraction * 100);
                    $answerlines[] = '~%' . $percent . '%' . $answertext;
                }
            }
            if (!empty($answerlines)) {
                $lines[] = '::' . $name . '::' . $text . '{' . implode("\n", $answerlines) . '}';
            }
        } else if ($type === 'truefalse') {
            $answer = $question['answer'] ?? true;
            $lines[] = '::' . $name . '::' . $text . '{' . ($answer ? 'TRUE' : 'FALSE') . '}';
        } else if ($type === 'shortanswer') {
            $answers = $question['answers'] ?? [];
            $answerlines = [];
            foreach ($answers as $answer) {
                $answertext = $answer['text'] ?? '';
                if ($answertext !== '') {
                    $answerlines[] = '=' . $answertext;
                }
            }
            if (!empty($answerlines)) {
                $lines[] = '::' . $name . '::' . $text . '{' . implode("\n", $answerlines) . '}';
            }
        }
    }

    return implode("\n\n", $lines) . "\n";
}

function import_quiz_questions(stdClass $quiz, context $context, stdClass $course, array $questions): void {
    global $CFG;
    if (empty($questions)) {
        return;
    }
    $gift = gift_from_questions($questions);
    if ($gift === '') {
        return;
    }

    $tmpdir = make_request_directory();
    $giftfile = $tmpdir . '/import.gift';
    file_put_contents($giftfile, $gift);

    require_once($CFG->dirroot . '/question/format/gift/format.php');
    $qformat = new qformat_gift();
    $category = question_get_default_category($context->id, true);
    $category->context = $context;
    $contexts = new core_question\local\bank\question_edit_contexts($context);
    $qformat->setCategory($category);
    $qformat->setContexts($contexts->having_one_edit_tab_cap('import'));
    $qformat->setCourse($course);
    $qformat->setFilename($giftfile);
    $qformat->setRealfilename('import.gift');
    $qformat->setMatchgrades('error');
    $qformat->setCatfromfile(0);
    $qformat->setContextfromfile(0);
    $qformat->setStoponerror(false);
    $qformat->displayprogress = false;
    $qformat->importpreprocess();
    $qformat->importprocess();
    $qformat->importpostprocess();

    $questionids = $qformat->questionids ?? [];
    foreach ($questionids as $questionid) {
        quiz_add_quiz_question($questionid, $quiz);
    }
    quiz_update_sumgrades($quiz);
}

function contentimport_run(string $manifestpath, array $options): int {
    global $DB, $CFG;

    $manifestdata = file_get_contents($manifestpath);
    $manifest = json_decode($manifestdata, true);
    if (json_last_error() !== JSON_ERROR_NONE) {
        cli_error('Invalid JSON in manifest: ' . json_last_error_msg());
    }

    $courseinfo = $manifest['course'] ?? null;
    if (empty($courseinfo)) {
        cli_error('Missing course block in manifest.');
    }

$dryrun = !empty($options['dry-run']);
$overwrite = !empty($options['overwrite']);
$update = !empty($options['update']);
$categoryid = $options['categoryid'] ?: ($courseinfo['categoryid'] ?? null);
if (empty($categoryid)) {
    cli_error('Category ID missing (use --categoryid or set course.categoryid).');
}

$shortname = $courseinfo['shortname'] ?? '';
if ($shortname === '') {
    cli_error('Course shortname missing in manifest.');
}

$course_root = rtrim(dirname($manifestpath), '/');
$summary = markdown_helper::read_file($courseinfo['summaryfile'] ?? '');

$course = new stdClass();
$course->fullname = $courseinfo['fullname'] ?? 'New course';
$course->shortname = $shortname;
$course->category = (int)$categoryid;
$course->summary = $summary;
$course->summaryformat = FORMAT_MARKDOWN;
$course->format = $courseinfo['format'] ?? 'topics';
$course->numsections = (int)($courseinfo['numsections'] ?? 0);

if ($overwrite && $update) {
    $update = false;
    logger::log_action('Both --overwrite and --update set; using --overwrite', $dryrun);
}

$existing = $DB->get_record('course', ['shortname' => $shortname]);
if ($overwrite) {
    if ($existing) {
        $course->id = $existing->id;
        $course->visible = $existing->visible;
        if (!$dryrun) {
            update_course($course);
        }
        logger::log_action('Updated existing course ID: ' . $course->id, $dryrun);

        if (!$dryrun) {
            $modinfo = get_fast_modinfo($course->id);
            $cmids = [];
            foreach ($modinfo->get_cms() as $cm) {
                $cmids[] = $cm->id;
            }
            if (!empty($cmids)) {
                foreach ($cmids as $cmid) {
                    course_delete_module($cmid);
                }
                logger::log_action('Cleared existing course modules', $dryrun);
            }
        }
    } else {
        if (!$dryrun) {
            $course = create_course($course);
        } else {
            $course->id = 0;
        }
        logger::log_action('Created course ID: ' . $course->id, $dryrun);
    }
} else if ($update) {
    if ($existing) {
        $course->id = $existing->id;
        $course->visible = $existing->visible;
        if (!$dryrun) {
            update_course($course);
        }
        logger::log_action('Updated existing course ID: ' . $course->id, $dryrun);
    } else {
        if (!$dryrun) {
            $course = create_course($course);
        } else {
            $course->id = 0;
        }
        logger::log_action('Created course ID: ' . $course->id, $dryrun);
    }
} else {
    if (!$dryrun) {
        $course = create_course($course);
    } else {
        $course->id = 0;
    }
    logger::log_action('Created course ID: ' . $course->id, $dryrun);
}

if ($dryrun) {
    logger::log_action('Dry run complete (no changes applied)', true);
    exit(0);
}

$coursecontext = context_course::instance($course->id);
$summary = markdown_helper::store_files_from_markdown(
    $summary,
    $course_root,
    dirname($courseinfo['summaryfile'] ?? $course_root),
    $coursecontext,
    'course',
    'summary',
    0,
    false
);
$course->summary = $summary;
$course->summaryformat = FORMAT_MARKDOWN;
update_course($course);

$sections = $manifest['sections'] ?? [];
$books = $manifest['books'] ?? [];
$quizzes = $manifest['quizzes'] ?? [];
$bookmap = [];
foreach ($books as $book) {
    if (!empty($book['slug'])) {
        $bookmap[$book['slug']] = $book;
    }
}
$quizmap = [];
foreach ($quizzes as $quizdef) {
    if (!empty($quizdef['slug'])) {
        $quizmap[$quizdef['slug']] = $quizdef;
    }
}
$activity_builders = [
    new book_activity(),
    new page_activity(),
    new label_activity(),
    new forum_activity(),
    new assign_activity(),
    new quiz_activity(),
];

$format = course_get_format($course);
$sectionnums = [];
foreach ($sections as $sectiondef) {
    $num = (int)($sectiondef['number'] ?? 0);
    if ($num > 0) {
        $sectionnums[] = $num;
    }
}
if (!empty($sectionnums)) {
    course_create_sections_if_missing($course, $sectionnums);
}

if (getenv('CONTENTIMPORT_DEBUG')) {
    set_exception_handler(function (Throwable $e): void {
        fwrite(STDERR, $e->getMessage() . PHP_EOL);
        fwrite(STDERR, $e->getTraceAsString() . PHP_EOL);
        exit(1);
    });
}

foreach ($sections as $sectiondef) {
    $number = (int)($sectiondef['number'] ?? 0);
    if ($number <= 0) {
        continue;
    }
    $section = $format->get_section($number);
    if (!$section || empty($section->id)) {
        cli_error('Section missing for number: ' . $number);
    }
    $sectionsummaryraw = markdown_helper::read_file($sectiondef['summaryfile'] ?? '');
    [$sectionsummary, $parsedactivities] = section_parser::parse_section_blocks(
        $sectionsummaryraw,
        $sectiondef['summaryfile'] ?? $course_root
    );
    $data = [
        'name' => $sectiondef['name'] ?? '',
        'summary' => $sectionsummary,
        'summaryformat' => FORMAT_MARKDOWN,
    ];
    if (!$dryrun) {
        $sectioncontext = context_course::instance($course->id);
        $sectionsummary = markdown_helper::store_files_from_markdown(
            $sectionsummary,
            $course_root,
            dirname($sectiondef['summaryfile'] ?? $course_root),
            $sectioncontext,
            'course',
            'section',
            $section->id,
            false
        );
        $data['summary'] = $sectionsummary;
    }
    course_update_section($course, $section, $data);
    logger::log_action('Updated section ' . $number, $dryrun);

    $activities = array_merge($parsedactivities, $sectiondef['activities'] ?? []);
    $bookslug = $sectiondef['book'] ?? null;
    $chapterquestions = [];
    if ($bookslug && isset($bookmap[$bookslug])) {
        $bookdef = $bookmap[$bookslug];
        foreach ($bookdef['chapters'] ?? [] as $chapter) {
            $chaptercontent = markdown_helper::read_file($chapter['file'] ?? '');
            if ($chaptercontent !== '') {
                $chapterquestions = array_merge(
                    $chapterquestions,
                    section_parser::parse_quiz_questions_from_markdown($chaptercontent)
                );
            }
        }
        $activities = array_merge([[
            'type' => 'book',
            'name' => $bookdef['name'] ?? $sectiondef['name'],
            'bookdef' => $bookdef,
            'replace' => $bookdef['replace'] ?? null,
        ]], $activities);
    }

    $builder_context = [
        'course_root' => $course_root,
        'dryrun' => $dryrun,
        'update' => $update,
        'gift_from_questions' => function (array $questions): string {
            return gift_from_questions($questions);
        },
        'import_quiz_questions' => function (stdClass $quiz, context $context, stdClass $course, array $questions): void {
            import_quiz_questions($quiz, $context, $course, $questions);
        },
    ];

    logger::log_action('Creating activities for section ' . $number, $dryrun);
    if (!empty($chapterquestions)) {
        $attached = false;
        foreach ($activities as $index => $activity) {
            if (($activity['type'] ?? '') === 'quiz-inline') {
                $activities[$index]['questions'] = array_merge(
                    $activity['questions'] ?? [],
                    $chapterquestions
                );
                $attached = true;
                break;
            }
        }
        if (!$attached) {
            $activities[] = [
                'type' => 'quiz-inline',
                'name' => 'Quiz 1',
                'intro' => '',
                'questions' => $chapterquestions,
            ];
        }
    }
    foreach ($activities as $activity) {
        $type = $activity['type'] ?? '';
        if ($type === 'quiz') {
            $quizslug = $activity['quiz'] ?? '';
            if ($quizslug === '' || empty($quizmap[$quizslug])) {
                continue;
            }
            $activity['quizdef'] = $quizmap[$quizslug];
        }
        foreach ($activity_builders as $builder) {
            if ($builder->handles($type)) {
                $builder->build($activity, $course, $number, $builder_context);
                break;
            }
        }
    }
}

if (!$dryrun) {
    $selfenrol = $manifest['selfenrol'] ?? null;
    if (is_array($selfenrol)) {
        $enabled = isset($selfenrol['enabled']) ? (bool)$selfenrol['enabled'] : true;
        $enrol = enrol_get_plugin('self');
        if ($enrol) {
            $instances = enrol_get_instances($course->id, true);
            $existing = null;
            foreach ($instances as $instance) {
                if ($instance->enrol === 'self') {
                    $existing = $instance;
                    break;
                }
            }
            if ($enabled) {
                $fields = [
                    'status' => ENROL_INSTANCE_ENABLED,
                    'roleid' => $selfenrol['roleid'] ?? 5,
                    'enrolperiod' => $selfenrol['enrolperiod'] ?? 0,
                    'customint1' => $selfenrol['groupkey'] ?? 0,
                ];
                if ($existing) {
                    $enrol->update_instance($existing, $fields);
                } else {
                    $enrol->add_instance($course, $fields);
                }
            } else if ($existing) {
                $enrol->update_instance($existing, ['status' => ENROL_INSTANCE_DISABLED]);
            }
        }
    }
}

rebuild_course_cache($course->id, true);
logger::log_action('Import complete for course ID: ' . $course->id, false);

    return $course->id;
}
