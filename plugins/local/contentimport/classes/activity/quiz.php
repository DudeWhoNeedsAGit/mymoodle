<?php
// Quiz activity builder.

namespace local_contentimport\activity;

use local_contentimport\logger;
use local_contentimport\markdown_helper;
use stdClass;
use context_module;

defined('MOODLE_INTERNAL') || die();

class quiz extends base {
    public function handles(string $type): bool {
        return $type === 'quiz' || $type === 'quiz-inline';
    }

    public function build(array $activity, stdClass $course, int $sectionnum, array $context): void {
        if (($activity['type'] ?? '') === 'quiz-inline') {
            $this->build_inline($activity, $course, $sectionnum, $context);
        } else {
            $this->build_manifest_quiz($activity, $course, $sectionnum, $context);
        }
    }

    private function build_inline(array $activity, stdClass $course, int $sectionnum, array $context): void {
        global $DB;

        $name = $activity['name'] ?? 'Quiz';
        logger::log_action('Creating inline quiz: ' . $name, (bool)$context['dryrun']);

        if (!$this->handle_existing($course, $sectionnum, 'quiz', $name, $activity, $context)) {
            return;
        }

        $module = $DB->get_record('modules', ['name' => 'quiz'], '*', MUST_EXIST);
        $moduleinfo = new stdClass();
        $moduleinfo->modulename = 'quiz';
        $moduleinfo->module = $module->id;
        $moduleinfo->section = $sectionnum;
        $moduleinfo->name = $name;
        $moduleinfo->intro = $activity['intro'] ?? '';
        $moduleinfo->introformat = FORMAT_MARKDOWN;
        $moduleinfo->visible = 1;

        $this->apply_quiz_defaults($moduleinfo);

        if (!empty($context['dryrun'])) {
            return;
        }

        $cm = add_moduleinfo($moduleinfo, $course);
        $cmid = $cm->coursemodule ?? null;
        $modcontext = context_module::instance($cmid);
        $quiz = $DB->get_record('quiz', ['id' => $cm->instance]);
        if ($quiz) {
            $sourcefile = $activity['sourcefile'] ?? $context['course_root'];
            $quiz->intro = markdown_helper::store_files_from_markdown(
                $moduleinfo->intro,
                $context['course_root'],
                dirname($sourcefile),
                $modcontext,
                'mod_quiz',
                'intro',
                0,
                false
            );
            $quiz->introformat = FORMAT_MARKDOWN;
            $DB->update_record('quiz', $quiz);
            $inlinequestions = $activity['questions'] ?? [];
            if (!empty($inlinequestions) && isset($context['import_quiz_questions'])) {
                $context['import_quiz_questions']($quiz, $modcontext, $course, $inlinequestions);
            }
        }
    }

    private function build_manifest_quiz(array $activity, stdClass $course, int $sectionnum, array $context): void {
        global $DB, $CFG;

        $quizdef = $activity['quizdef'] ?? [];
        $name = $quizdef['name'] ?? 'Quiz';
        logger::log_action('Creating quiz: ' . $name, (bool)$context['dryrun']);

        if (!$this->handle_existing($course, $sectionnum, 'quiz', $name, $activity, $context)) {
            return;
        }

        $module = $DB->get_record('modules', ['name' => 'quiz'], '*', MUST_EXIST);
        $moduleinfo = new stdClass();
        $moduleinfo->modulename = 'quiz';
        $moduleinfo->module = $module->id;
        $moduleinfo->section = $sectionnum;
        $moduleinfo->name = $name;
        $moduleinfo->intro = markdown_helper::read_file($quizdef['introfile'] ?? '');
        $moduleinfo->introformat = FORMAT_MARKDOWN;
        $moduleinfo->visible = 1;
        $moduleinfo->grade = $quizdef['grade'] ?? 10;
        if (!empty($quizdef['slug'])) {
            // Course module idnumber lives on course_modules; add_moduleinfo expects it as 'cmidnumber'.
            $moduleinfo->cmidnumber = $quizdef['slug'];
        }

        $this->apply_quiz_defaults($moduleinfo);

        if (!empty($context['dryrun'])) {
            return;
        }

        $cm = add_moduleinfo($moduleinfo, $course);
        $cmid = $cm->coursemodule ?? null;
        $modcontext = context_module::instance($cmid);
        $quiz = $DB->get_record('quiz', ['id' => $cm->instance], '*', MUST_EXIST);

        $quiz->intro = markdown_helper::store_files_from_markdown(
            $moduleinfo->intro,
            $context['course_root'],
            dirname($quizdef['introfile'] ?? $context['course_root']),
            $modcontext,
            'mod_quiz',
            'intro',
            0,
            false
        );
        $quiz->introformat = FORMAT_MARKDOWN;
        $DB->update_record('quiz', $quiz);

        $questionsfile = $quizdef['questionsfile'] ?? '';
        if ($questionsfile && file_exists($questionsfile)) {
            $gift = '';
            if (preg_match('/\\.gift$/i', $questionsfile)) {
                $gift = file_get_contents($questionsfile);
            } else {
                $questionsdata = json_decode(file_get_contents($questionsfile), true);
                $questions = $questionsdata['questions'] ?? [];
                $gift = $context['gift_from_questions']($questions);
            }
            if ($gift !== '') {
                $tmpdir = make_request_directory();
                $giftfile = $tmpdir . '/import.gift';
                file_put_contents($giftfile, $gift);

                require_once($CFG->dirroot . '/question/format/gift/format.php');
                $qformat = new \qformat_gift();
                $category = question_get_default_category($modcontext->id, true);
                $category->context = $modcontext;
                $contexts = new \core_question\local\bank\question_edit_contexts($modcontext);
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
        }
    }

    private function apply_quiz_defaults(stdClass $moduleinfo): void {
        $moduleinfo->quizpassword = '';
        $moduleinfo->timeopen = 0;
        $moduleinfo->timeclose = 0;
        $moduleinfo->timelimit = 0;
        $moduleinfo->overduehandling = 'autoabandon';
        $moduleinfo->graceperiod = 0;
        $moduleinfo->preferredbehaviour = 'interactive';
        $moduleinfo->canredoquestions = 0;
        $moduleinfo->attempts = 0;
        $moduleinfo->attemptonlast = 0;
        $moduleinfo->grademethod = 1;
        $moduleinfo->decimalpoints = 2;
        $moduleinfo->questiondecimalpoints = -1;
        $moduleinfo->reviewattempt = 0;
        $moduleinfo->reviewcorrectness = 0;
        $moduleinfo->reviewmaxmarks = 0;
        $moduleinfo->reviewmarks = 0;
        $moduleinfo->reviewspecificfeedback = 0;
        $moduleinfo->reviewgeneralfeedback = 0;
        $moduleinfo->reviewrightanswer = 0;
        $moduleinfo->reviewoverallfeedback = 0;
        $moduleinfo->questionsperpage = 0;
        $moduleinfo->navmethod = 'free';
        $moduleinfo->shuffleanswers = 0;
        $moduleinfo->sumgrades = 0;
        $moduleinfo->grade = $moduleinfo->grade ?? 0;
        $moduleinfo->password = '';
        $moduleinfo->subnet = '';
        $moduleinfo->browsersecurity = '';
        $moduleinfo->delay1 = 0;
        $moduleinfo->delay2 = 0;
        $moduleinfo->showuserpicture = 0;
        $moduleinfo->showblocks = 0;
        $moduleinfo->completionattemptsexhausted = 0;
        $moduleinfo->completionminattempts = 0;
        $moduleinfo->allowofflineattempts = 0;
        $moduleinfo->precreateattempts = 0;
        foreach (['attempt', 'correctness', 'maxmarks', 'marks', 'specificfeedback', 'generalfeedback', 'rightanswer', 'overallfeedback'] as $field) {
            foreach (['during', 'immediately', 'open', 'closed'] as $when) {
                $prop = $field . $when;
                $moduleinfo->$prop = 0;
            }
        }
        // Enable feedback during attempt so "Check" shows correctness.
        $moduleinfo->correctnessduring = 1;
        $moduleinfo->specificfeedbackduring = 1;
        $moduleinfo->rightanswerduring = 0;
        $moduleinfo->marksduring = 1;
    }
}
