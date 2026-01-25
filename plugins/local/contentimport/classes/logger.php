<?php
// Logging helpers for content import.

namespace local_contentimport;

defined('MOODLE_INTERNAL') || die();

class logger {
    public static function log_action(string $message, bool $dryrun): void {
        if ($dryrun) {
            echo "[dry-run] {$message}\n";
        } else {
            echo "{$message}\n";
        }
    }
}
