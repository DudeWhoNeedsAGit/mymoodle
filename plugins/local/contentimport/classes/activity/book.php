<?php
// Book activity builder.

namespace local_contentimport\activity;

use local_contentimport\logger;
use local_contentimport\markdown_helper;
use stdClass;
use context_module;

defined('MOODLE_INTERNAL') || die();

class book extends base {
    public function handles(string $type): bool {
        return $type === 'book';
    }

    public function build(array $activity, stdClass $course, int $sectionnum, array $context): void {
        global $DB;

        $bookdef = $activity['bookdef'] ?? [];
        $bookname = $bookdef['name'] ?? $activity['name'] ?? 'Book';
        logger::log_action('Creating book: ' . $bookname, (bool)$context['dryrun']);

        if (!$this->handle_existing($course, $sectionnum, 'book', $bookname, $activity, $context)) {
            return;
        }

        $module = $DB->get_record('modules', ['name' => 'book'], '*', MUST_EXIST);
        $moduleinfo = new stdClass();
        $moduleinfo->modulename = 'book';
        $moduleinfo->module = $module->id;
        $moduleinfo->section = $sectionnum;
        $moduleinfo->name = $bookname;
        $moduleinfo->intro = markdown_helper::read_file($bookdef['introfile'] ?? '');
        $moduleinfo->introformat = FORMAT_MARKDOWN;
        $moduleinfo->visible = 1;

        if (!empty($context['dryrun'])) {
            return;
        }

        $cm = add_moduleinfo($moduleinfo, $course);
        $cmid = $cm->coursemodule ?? null;
        $bookid = $cm->instance;
        logger::log_action('Book module created (cmid=' . $cmid . ', instance=' . $bookid . ')', false);

        $modulecontext = context_module::instance($cmid);
        $moduleinfo->intro = markdown_helper::store_files_from_markdown(
            $moduleinfo->intro,
            $context['course_root'],
            dirname($bookdef['introfile'] ?? $context['course_root']),
            $modulecontext,
            'mod_book',
            'intro',
            0,
            false
        );
        $DB->set_field('book', 'intro', $moduleinfo->intro, ['id' => $bookid]);
        $DB->set_field('book', 'introformat', FORMAT_MARKDOWN, ['id' => $bookid]);
        logger::log_action('Book content stored: ' . $bookname, false);

        $pagenum = 1;
        $now = time();
        foreach ($bookdef['chapters'] ?? [] as $chapter) {
            $record = new stdClass();
            $record->bookid = $bookid;
            $record->pagenum = $pagenum++;
            $record->subchapter = (int)($chapter['subchapter'] ?? 0);
            $record->title = $chapter['title'] ?? '';
            $record->content = markdown_helper::read_file($chapter['file'] ?? '');
            $record->contentformat = FORMAT_MARKDOWN;
            $record->hidden = 0;
            $record->timecreated = $now;
            $record->timemodified = $now;
            $record->importsrc = 0;
            $chapterid = $DB->insert_record('book_chapters', $record);

            $record->id = $chapterid;
            $record->content = markdown_helper::store_files_from_markdown(
                $record->content,
                $context['course_root'],
                dirname($chapter['file'] ?? $context['course_root']),
                $modulecontext,
                'mod_book',
                'chapter',
                $chapterid,
                false
            );
            $DB->update_record('book_chapters', $record);
        }
        logger::log_action('Book chapters created: ' . $bookname, false);
    }
}
