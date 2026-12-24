<?php
// The lines desk's only door to its data. GET reads, POST writes (JSON in, JSON out).
declare(strict_types=1);
require __DIR__ . '/lib.php';

function answer(array $data, int $code = 200): never
{
    http_response_code($code);
    headers_for('application/json; charset=utf-8');
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);
    exit;
}

function refuse(string $why, int $code = 400): never
{
    answer(['error' => $why], $code);
}

/** One line of text: no line breaks or control characters, spaces tidied. */
function words(mixed $value, int $most, bool $breaks = false): string
{
    $text = is_string($value) && mb_check_encoding($value, 'UTF-8') ? $value : '';
    $text = $breaks ? preg_replace('/[^\P{C}\n]+/u', ' ', $text) : preg_replace('/[\p{C}\s]+/u', ' ', $text);
    $text = trim((string) $text);
    if (mb_strlen($text) > $most) {
        refuse("That's too long: $most characters at most.");
    }
    return $text;
}

/** line id => [its talk's id, its words, where it is in the game]; and every talk's id. */
function lines(): array
{
    $content = json_decode((string) file_get_contents(data_dir() . '/content.json'), true, 64, JSON_THROW_ON_ERROR);
    $lines = $talks = [];
    foreach ($content['people'] as $p) {
        foreach ($p['talks'] as $talk) {
            $talks[$talk['id']] = true;
            foreach ($talk['parts'] as $part) {
                foreach ($part['rows'] as $row) {
                    $lines[$row['id']] = [$talk['id'], $row['text'], $row['src']];
                }
            }
        }
    }
    return [$lines, $talks];
}

function marks(array $me): array
{
    $mine = fn(array $r): array => ['mine' => (int) $r['person'] === (int) $me['id']] + array_diff_key($r, ['person' => 0]);
    return [
        'suggestions' => array_map($mine, ask('SELECT s.id, s.line, s.talk, s.original, s.text, s.note, s.status, s.made, s.person, p.name AS by
            FROM suggestions s JOIN people p ON p.id = s.person ORDER BY s.id')->fetchAll()),
        'notes' => array_map($mine, ask('SELECT n.id, n.talk, n.text, n.made, n.person, p.name AS by
            FROM notes n JOIN people p ON p.id = n.person ORDER BY n.id')->fetchAll()),
    ];
}

try {
    $do = is_string($_GET['do'] ?? null) ? $_GET['do'] : '';
    $post = $_SERVER['REQUEST_METHOD'] === 'POST';
    if (!config()) {
        refuse('The desk is not set up yet.', 503);
    }
    $in = [];
    if ($post) {
        // Another site can't send this header without asking first, so it can't write in somebody's name.
        if (($_SERVER['HTTP_X_LINES_DESK'] ?? '') !== '1') {
            refuse('Not from here.', 403);
        }
        $in = json_decode((string) file_get_contents('php://input', false, null, 0, 20000), true);
        $in = is_array($in) ? $in : [];
    }
    $me = person();

    if ($do === 'join' && $post) {
        $who = hash_hmac('sha256', $_SERVER['REMOTE_ADDR'] ?? '', config()['salt']);
        ask('DELETE FROM wrong_words WHERE at < ?', [time() - 900]);
        if ((int) ask('SELECT COUNT(*) FROM wrong_words WHERE who = ?', [$who])->fetchColumn() >= 10) {
            refuse('Too many wrong words. Try again in 15 minutes.', 429);
        }
        $name = words($in['name'] ?? '', 40);
        if ($name === '') {
            refuse('Type your name first.');
        }
        $word = is_string($in['word'] ?? null) ? trim($in['word']) : '';
        $role = password_verify($word, config()['owner']) ? 'owner' : (password_verify($word, config()['guest']) ? 'guest' : '');
        if ($role === '') {
            ask('INSERT INTO wrong_words VALUES (?, ?)', [$who, time()]);
            refuse("That isn't the word. Ask Raphael for it.", 403);
        }
        $token = bin2hex(random_bytes(32));
        ask('INSERT INTO people (name, role, token, joined) VALUES (?, ?, ?, ?)', [$name, $role, hash('sha256', $token), time()]);
        set_token($token, time() + DAYS * 86400);
        answer(['name' => $name, 'role' => $role]);
    }

    if ($me === null) {
        refuse('Come in first.', 401);
    }
    $owner = $me['role'] === 'owner';

    if (!$post) {
        switch ($do) {
            case 'me':
                answer(['name' => $me['name'], 'role' => $me['role']]);
            case 'content':
                headers_for('application/json; charset=utf-8');
                readfile(data_dir() . '/content.json');
                exit;
            case 'marks':
                answer(marks($me));
            case 'img':
                $name = is_string($_GET['name'] ?? null) ? $_GET['name'] : '';
                $file = data_dir() . "/img/$name.webp";
                if (!preg_match('/^(face|scene)_[a-z_]+$/', $name) || !is_file($file)) {
                    refuse('No such picture.', 404);
                }
                headers_for('image/webp');
                header('Cache-Control: private, max-age=86400, no-transform');
                header('Content-Length: ' . filesize($file));
                readfile($file);
                exit;
            case 'chosen':
                if (!$owner) {
                    refuse('Only Raphael can do that.', 403);
                }
                [$lines] = lines();
                $out = [];
                foreach (ask("SELECT s.line, s.original, s.text, s.note, p.name AS by FROM suggestions s JOIN people p ON p.id = s.person
                        WHERE s.status = 'chosen' ORDER BY s.id")->fetchAll() as $r) {
                    $at = $lines[$r['line']][2] ?? null;
                    $out[] = ['file' => $at[0] ?? null, 'title' => $at[1] ?? null, 'line_number' => $at[2] ?? null, 'in_the_game' => $at[3] ?? null,
                        'was' => $r['original'], 'now' => $r['text'], 'by' => $r['by'], 'why' => $r['note']];
                }
                header('Content-Disposition: attachment; filename="chosen-lines-' . date('Y-m-d') . '.json"');
                answer(['made' => date('c'), 'lines' => $out]);
        }
        refuse('No such thing.', 404);
    }

    switch ($do) {
        case 'suggest':
            [$lines] = lines();
            $line = is_string($in['line'] ?? null) ? $in['line'] : '';
            if (!isset($lines[$line])) {
                refuse('That line has just changed in the game. Reload the page.', 409);
            }
            $text = words($in['text'] ?? '', 400);
            $note = words($in['note'] ?? '', 500);
            if ($text === '') {
                refuse('Write your version first.');
            }
            if ($text === $lines[$line][1]) {
                refuse("That's the line as it is now.");
            }
            if (ask("SELECT 1 FROM suggestions WHERE line = ? AND text = ? AND status != 'no'", [$line, $text])->fetchColumn()) {
                refuse('Somebody already suggested exactly that.', 409);
            }
            ask('INSERT INTO suggestions (line, talk, original, text, note, person, made) VALUES (?, ?, ?, ?, ?, ?, ?)',
                [$line, $lines[$line][0], $lines[$line][1], $text, $note, $me['id'], time()]);
            break;
        case 'note':
            [, $talks] = lines();
            $talk = is_string($in['talk'] ?? null) ? $in['talk'] : '';
            $text = words($in['text'] ?? '', 1500, true);
            if (!isset($talks[$talk]) || $text === '') {
                refuse('Write your note first.');
            }
            ask('INSERT INTO notes (talk, text, person, made) VALUES (?, ?, ?, ?)', [$talk, $text, $me['id'], time()]);
            break;
        case 'remove':
            // Your own, as long as it hasn't been chosen; Raphael can remove any.
            $table = ($in['what'] ?? '') === 'note' ? 'notes' : 'suggestions';
            $mine = $owner ? '' : ' AND person = ' . (int) $me['id'] . ($table === 'suggestions' ? " AND status != 'chosen'" : '');
            if (ask("DELETE FROM $table WHERE id = ?$mine", [(int) ($in['id'] ?? 0)])->rowCount() === 0) {
                refuse("That one can't be taken back.", 403);
            }
            break;
        case 'decide':
            if (!$owner) {
                refuse('Only Raphael can do that.', 403);
            }
            $status = $in['status'] ?? '';
            if (!in_array($status, ['open', 'chosen', 'no'], true)) {
                refuse('No such answer.');
            }
            $line = ask('SELECT line FROM suggestions WHERE id = ?', [(int) ($in['id'] ?? 0)])->fetchColumn();
            if ($line === false) {
                refuse('That suggestion is gone.', 404);
            }
            db()->beginTransaction();
            if ($status === 'chosen') {   // one per line
                ask("UPDATE suggestions SET status = 'open', decided = NULL WHERE line = ? AND status = 'chosen'", [$line]);
            }
            ask('UPDATE suggestions SET status = ?, decided = ? WHERE id = ?', [$status, $status === 'open' ? null : time(), (int) $in['id']]);
            db()->commit();
            break;
        case 'leave':
            ask("UPDATE people SET token = 'left-' || id WHERE id = ?", [$me['id']]);
            set_token('', 1);
            answer(['left' => true]);
        default:
            refuse('No such thing.', 404);
    }
    answer(marks($me));
} catch (Throwable $e) {
    error_log('lines desk: ' . $e->getMessage() . ' at ' . $e->getFile() . ':' . $e->getLine());
    refuse('Something broke on the server. Your text is still on this page: try again in a minute.', 500);
}
