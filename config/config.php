<?php  // Moodle configuration file

unset($CFG);
global $CFG;
$CFG = new stdClass();

/*
 * wwwroot
 * - local dev: set CFG_WWWROOT=http://localhost:8088 in .env
 * - QNAP: deploy script will generate a .env.qnap with CFG_WWWROOT set appropriately
 */
$CFG->wwwroot = getenv('CFG_WWWROOT') ?: 'http://localhost:8088';

/* Database settings */
$CFG->dbtype    = 'mariadb';
$CFG->dblibrary = 'native';
$CFG->dbhost    = getenv('MOODLE_DATABASE_HOST') ?: 'db';
$CFG->dbname    = getenv('MOODLE_DATABASE_NAME') ?: 'moodle';
$CFG->dbuser    = getenv('MOODLE_DATABASE_USER') ?: 'moodle';
$CFG->dbpass    = getenv('MOODLE_DATABASE_PASSWORD') ?: 'moodlepass';
$CFG->prefix    = 'mdl_';
$dbport = getenv('MOODLE_DATABASE_PORT_NUMBER');
$CFG->dboptions = array (
  'dbpersist' => 0,
  'dbport' => $dbport !== false && $dbport !== '' ? (int)$dbport : 3306,
  'dbsocket' => '',
  'dbcollation' => 'utf8mb4_unicode_ci',
);

/* Moodle data + admin */
$CFG->dataroot  = '/bitnami/moodledata';
$CFG->tempdir = '/bitnami/moodledata/temp';
$CFG->admin     = 'admin';

$CFG->directorypermissions = 02775;

// PHPUnit configuration (safe for local dev).
$CFG->phpunit_dataroot = '/bitnami/moodledata/phpunit';
$CFG->phpunit_prefix = 'phpu_';

require_once(__DIR__ . '/lib/setup.php');
