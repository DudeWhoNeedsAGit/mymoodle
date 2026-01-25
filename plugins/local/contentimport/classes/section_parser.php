<?php
// Section parsing helpers.

namespace local_contentimport;

defined('MOODLE_INTERNAL') || die();

class section_parser {
    public static function parse_quiz_questions_from_markdown(string $markdown): array {
        $lines = preg_split('/\r?\n/', $markdown);
        $questions = [];
        $current = null;

        $finalize = function (?array $item) use (&$questions): void {
            if (!$item) {
                return;
            }
            $text = trim($item['text'] ?? '');
            if ($text === '') {
                return;
            }
            $kind = $item['kind'] ?? '';
            if ($kind === 'MC') {
                $correct = $item['correct'] ?? '';
                $options = $item['options'] ?? [];
                $answers = [];
                foreach ($options as $index => $option) {
                    $letter = chr(ord('A') + $index);
                    $fraction = ($letter === $correct) ? 1 : 0;
                    $answers[] = [
                        'text' => $option,
                        'fraction' => $fraction,
                    ];
                }
                $questions[] = [
                    'type' => 'multichoice',
                    'name' => 'MC: ' . mb_substr($text, 0, 60),
                    'text' => $text,
                    'single' => true,
                    'answers' => $answers,
                ];
            } else if ($kind === 'Gap-Fill') {
                if (preg_match('/\(([^)]+)\)/', $text, $matches)) {
                    $answer = trim($matches[1]);
                    $answer = preg_replace('/^(Antwort|Loesung):\s*/i', '', $answer);
                    $clean = trim(preg_replace('/\([^)]+\)/', '____', $text));
                    if ($answer !== '') {
                        $questions[] = [
                            'type' => 'shortanswer',
                            'name' => 'Gap: ' . mb_substr($clean, 0, 60),
                            'text' => $clean,
                            'answers' => [
                                ['text' => $answer],
                            ],
                        ];
                    }
                }
            } else if ($kind === 'Short Answer') {
                if (preg_match('/\((Antwort|Loesung):\s*([^)]+)\)/i', $text, $matches)) {
                    $answer = trim($matches[2]);
                    $clean = trim(preg_replace('/\((Antwort|Loesung):\s*[^)]+\)/i', '', $text));
                    if ($answer !== '') {
                        $questions[] = [
                            'type' => 'shortanswer',
                            'name' => 'SA: ' . mb_substr($clean, 0, 60),
                            'text' => $clean,
                            'answers' => [
                                ['text' => $answer],
                            ],
                        ];
                    }
                }
            }
        };

        foreach ($lines as $line) {
            $trimmed = trim($line);
            if ($trimmed === '') {
                continue;
            }

            if (preg_match('/^-?\s*(MC|Gap-Fill|Short Answer):\s*(.+)$/', $trimmed, $matches)) {
                $finalize($current);
                $current = [
                    'kind' => $matches[1],
                    'text' => $matches[2],
                    'options' => [],
                    'correct' => '',
                ];
                continue;
            }

            if ($current && $current['kind'] === 'MC') {
                if (preg_match('/^[A-Z]\)\s*(.+)$/', $trimmed, $matches)) {
                    $current['options'][] = $matches[1];
                    continue;
                }
                if (preg_match('/^Richtige Antwort:\s*([A-Z])/i', $trimmed, $matches)) {
                    $current['correct'] = strtoupper($matches[1]);
                    continue;
                }
            }

            if ($current) {
                $current['text'] .= ' ' . $trimmed;
            }
        }

        $finalize($current);
        return $questions;
    }

    public static function parse_section_blocks(string $markdown, string $sourcefile): array {
        $lines = preg_split('/\r?\n/', $markdown);
        $summary = [];
        $activities = [];
        $current = null;

        foreach ($lines as $line) {
            if (preg_match('/^\[(Moodle Page|Quiz|Forum|Assignment)\]\s*(.*)$/', $line, $matches)) {
                if ($current) {
                    $current['content'] = trim(implode("\n", $current['lines']));
                    unset($current['lines']);
                    $activities[] = $current;
                }
                $current = [
                    'tag' => $matches[1],
                    'title' => trim($matches[2] ?? ''),
                    'lines' => [],
                    'sourcefile' => $sourcefile,
                ];
                continue;
            }

            if ($current) {
                $current['lines'][] = $line;
            } else {
                $summary[] = $line;
            }
        }

        if ($current) {
            $current['content'] = trim(implode("\n", $current['lines']));
            unset($current['lines']);
            $activities[] = $current;
        }

        $typecounts = [
            'Moodle Page' => 0,
            'Quiz' => 0,
            'Forum' => 0,
            'Assignment' => 0,
        ];
        $parsedactivities = [];
        foreach ($activities as $activity) {
            $tag = $activity['tag'] ?? '';
            if ($tag === '' || !array_key_exists($tag, $typecounts)) {
                continue;
            }
            $typecounts[$tag] += 1;
            $title = $activity['title'] ?? '';
            if ($title === '') {
                $title = $tag . ' ' . $typecounts[$tag];
            }
            $content = $activity['content'] ?? '';
            $parsed = [
                'name' => $title,
                'sourcefile' => $activity['sourcefile'] ?? $sourcefile,
            ];
            if ($tag === 'Moodle Page') {
                $parsed['type'] = 'page';
                $parsed['content'] = $content;
                $parsed['intro'] = '';
            } else if ($tag === 'Forum') {
                $parsed['type'] = 'forum';
                $parsed['intro'] = $content;
            } else if ($tag === 'Assignment') {
                $parsed['type'] = 'assign';
                $parsed['intro'] = $content;
        } else if ($tag === 'Quiz') {
            $parsed['type'] = 'quiz-inline';
            $parsed['intro'] = $content;
            $parsed['questions'] = self::parse_quiz_questions_from_markdown($content);
        }
            $parsedactivities[] = $parsed;
        }

        return [trim(implode("\n", $summary)), $parsedactivities];
    }
}
