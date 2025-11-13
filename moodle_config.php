<?php
unset($CFG);
global $CFG;
$CFG = new stdClass();

// Database configuration
$CFG->dbtype    = 'mysqli';
$CFG->dblibrary = 'native';
$CFG->dbhost    = '192.168.122.10';
$CFG->dbname    = 'moodle';
$CFG->dbuser    = 'moodleuser';
$CFG->dbpass    = 'MoodleSecurePass2024!';
$CFG->prefix    = 'mdl_';
$CFG->dboptions = array(
    'dbpersist' => 0,
    'dbport' => 3306,
    'dbsocket' => '',
    'dbcollation' => 'utf8mb4_unicode_ci',
);

// IMPORTANT: Use HTTPS load balancer URL
$CFG->wwwroot   = 'https://192.168.122.10:9443';

// Shared data directory
$CFG->dataroot  = '/moodledata';

// Admin directory
$CFG->admin = 'admin';

// Directory permissions
$CFG->directorypermissions = 02775;

// Session handling for load balanced environment
$CFG->session_handler_class = '\core\session\database';
$CFG->session_database_acquire_lock_timeout = 120;

// Enable reverse proxy support
$CFG->reverseproxy = true;
$CFG->sslproxy = true;

// Performance settings
$CFG->cachedir = '/moodledata/cache';
$CFG->tempdir = '/moodledata/temp';
$CFG->localcachedir = '/moodledata/localcache';

require_once(__DIR__ . '/lib/setup.php');
