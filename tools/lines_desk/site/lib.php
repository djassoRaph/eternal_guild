<?php
// The lines desk: what index.php and api.php share. Nothing here prints.
declare(strict_types=1);

const COOKIE = 'lines_desk';
const DAYS = 120;

/** Outside the web folder: config.php (the two words), content.json, img/ and the database. */
function data_dir(): string
{
    $dir = getenv('LINES_DATA');
    return $dir !== false && $dir !== '' ? rtrim($dir, '/') : dirname(__DIR__, 3) . '/game-lines';
}

function config(): array
{
    static $config = null;
    if ($config === null) {
        $file = data_dir() . '/config.php';
        $config = is_file($file) ? require $file : [];
    }
    return $config;
}

function db(): PDO
{
    static $db = null;
    if ($db !== null) {
        return $db;
    }
    $db = new PDO('sqlite:' . data_dir() . '/lines.sqlite', null, null, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);
    $db->exec('PRAGMA busy_timeout = 5000');
    $db->exec('PRAGMA foreign_keys = ON');
    $db->exec("CREATE TABLE IF NOT EXISTS people (
        id INTEGER PRIMARY KEY, name TEXT NOT NULL, role TEXT NOT NULL, token TEXT NOT NULL UNIQUE, joined INTEGER NOT NULL)");
    // `original` is the line as it was when the suggestion was made: the game's line may change later.
    $db->exec("CREATE TABLE IF NOT EXISTS suggestions (
        id INTEGER PRIMARY KEY, line TEXT NOT NULL, talk TEXT NOT NULL, original TEXT NOT NULL, text TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '', person INTEGER NOT NULL REFERENCES people(id),
        status TEXT NOT NULL DEFAULT 'open', made INTEGER NOT NULL, decided INTEGER)");
    $db->exec("CREATE TABLE IF NOT EXISTS notes (
        id INTEGER PRIMARY KEY, talk TEXT NOT NULL, text TEXT NOT NULL, person INTEGER NOT NULL REFERENCES people(id), made INTEGER NOT NULL)");
    $db->exec('CREATE TABLE IF NOT EXISTS wrong_words (who TEXT NOT NULL, at INTEGER NOT NULL)');
    $db->exec('CREATE INDEX IF NOT EXISTS suggestions_line ON suggestions (line)');
    return $db;
}

function ask(string $sql, array $values = []): PDOStatement
{
    $q = db()->prepare($sql);
    $q->execute($values);
    return $q;
}

function person(): ?array
{
    $token = $_COOKIE[COOKIE] ?? '';
    if (!is_string($token) || !preg_match('/^[0-9a-f]{64}$/', $token)) {
        return null;
    }
    $row = ask('SELECT id, name, role FROM people WHERE token = ?', [hash('sha256', $token)])->fetch();
    return $row ?: null;
}

function is_local(): bool
{
    return in_array(explode(':', $_SERVER['HTTP_HOST'] ?? '')[0], ['localhost', '127.0.0.1'], true);
}

function set_token(string $token, int $until): void
{
    setcookie(COOKIE, $token, [
        'expires' => $until,
        'path' => rtrim(dirname($_SERVER['SCRIPT_NAME']), '/\\') . '/',
        'secure' => !is_local(),
        'httponly' => true,
        'samesite' => 'Lax',
    ]);
}

function headers_for(string $type): void
{
    header('Content-Type: ' . $type);
    header('X-Robots-Tag: noindex, nofollow, noarchive');
    header('X-Content-Type-Options: nosniff');
    header('X-Frame-Options: DENY');
    header('Referrer-Policy: no-referrer');
    // no-transform: o2switch's pagespeed would rewrite the page, and the policy below would then block it.
    header('Cache-Control: private, no-cache, no-transform');
    header("Content-Security-Policy: default-src 'self'; img-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'");
}
