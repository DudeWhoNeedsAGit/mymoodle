<?php
// Tests for content import CLI.

defined('MOODLE_INTERNAL') || die();

class local_contentimport_import_testcase extends advanced_testcase {
    private function write_file(string $path, string $content): void {
        $dir = dirname($path);
        if (!is_dir($dir)) {
            mkdir($dir, 0777, true);
        }
        file_put_contents($path, $content);
    }

    private function build_manifest(string $root, string $shortname, string $fullname): string {
        $coursefile = $root . '/course.md';
        $sectionfile = $root . '/sections/01-section.md';
        $bookintro = $root . '/books/lektion-1/intro.md';
        $bookchapter = $root . '/books/lektion-1/01-ziele.md';
        $pageintro = $root . '/pages/intro.md';
        $pagecontent = $root . '/pages/body.md';
        $labeltext = $root . '/labels/note.md';

        $this->write_file($coursefile, 'Course summary.');
        $this->write_file($sectionfile, 'Section summary.');
        $this->write_file($bookintro, 'Book intro.');
        $this->write_file($bookchapter, 'Book chapter.');
        $this->write_file($pageintro, 'Page intro.');
        $this->write_file($pagecontent, 'Page content.');
        $this->write_file($labeltext, 'Label text.');

        $manifest = [
            'course' => [
                'fullname' => $fullname,
                'shortname' => $shortname,
                'categoryid' => 1,
                'summaryfile' => $coursefile,
                'format' => 'topics',
                'numsections' => 1,
            ],
            'sections' => [
                [
                    'number' => 1,
                    'name' => 'Section 1',
                    'summaryfile' => $sectionfile,
                    'book' => 'lektion-1',
                    'activities' => [
                        [
                            'type' => 'page',
                            'name' => 'Intro Page',
                            'introfile' => $pageintro,
                            'contentfile' => $pagecontent,
                        ],
                        [
                            'type' => 'label',
                            'name' => 'Note',
                            'textfile' => $labeltext,
                        ],
                    ],
                ],
            ],
            'books' => [
                [
                    'slug' => 'lektion-1',
                    'name' => 'Book 1',
                    'introfile' => $bookintro,
                    'chapters' => [
                        [
                            'title' => 'Ziele',
                            'file' => $bookchapter,
                            'subchapter' => 0,
                        ],
                    ],
                ],
            ],
        ];

        $manifestpath = $root . '/manifest.json';
        $this->write_file($manifestpath, json_encode($manifest, JSON_PRETTY_PRINT));
        return $manifestpath;
    }

    public function test_import_creates_course_modules(): void {
        global $CFG, $DB;

        $this->resetAfterTest(true);

        $root = $CFG->dataroot . '/contentimport_test_1';
        $manifest = $this->build_manifest($root, 'TEST1', 'Test Course 1');

        if (!defined('CONTENTIMPORT_SKIP_EXEC')) {
            define('CONTENTIMPORT_SKIP_EXEC', true);
        }
        require_once($CFG->dirroot . '/local/contentimport/cli/import.php');

        contentimport_run($manifest, [
            'categoryid' => 1,
            'overwrite' => true,
            'update' => false,
            'dry-run' => false,
        ]);

        $course = $DB->get_record('course', ['shortname' => 'TEST1'], '*', MUST_EXIST);
        $modinfo = get_fast_modinfo($course);
        $mods = [
            'book' => 0,
            'page' => 0,
            'label' => 0,
        ];
        foreach ($modinfo->get_cms() as $cm) {
            if (isset($mods[$cm->modname])) {
                $mods[$cm->modname] += 1;
            }
        }

        $this->assertSame(1, $mods['book']);
        $this->assertSame(1, $mods['page']);
        $this->assertSame(1, $mods['label']);
    }

    public function test_update_keeps_unlisted_modules(): void {
        global $CFG, $DB;

        $this->resetAfterTest(true);

        $root = $CFG->dataroot . '/contentimport_test_2';
        $manifest = $this->build_manifest($root, 'TEST2', 'Test Course 2');

        if (!defined('CONTENTIMPORT_SKIP_EXEC')) {
            define('CONTENTIMPORT_SKIP_EXEC', true);
        }
        require_once($CFG->dirroot . '/local/contentimport/cli/import.php');

        contentimport_run($manifest, [
            'categoryid' => 1,
            'overwrite' => true,
            'update' => false,
            'dry-run' => false,
        ]);

        $course = $DB->get_record('course', ['shortname' => 'TEST2'], '*', MUST_EXIST);
        $module = $DB->get_record('modules', ['name' => 'label'], '*', MUST_EXIST);
        $labelinfo = (object) [
            'modulename' => 'label',
            'module' => $module->id,
            'section' => 1,
            'name' => 'Extra',
            'intro' => 'Extra label.',
            'introformat' => FORMAT_MARKDOWN,
            'visible' => 1,
        ];
        add_moduleinfo($labelinfo, $course);

        contentimport_run($manifest, [
            'categoryid' => 1,
            'overwrite' => false,
            'update' => true,
            'dry-run' => false,
        ]);

        $modinfo = get_fast_modinfo($course);
        $names = [];
        foreach ($modinfo->get_cms() as $cm) {
            if ($cm->modname === 'label') {
                $names[] = $cm->name;
            }
        }

        $this->assertContains('Extra', $names);
    }
}
