<?php
declare(strict_types=1);
require __DIR__ . '/lib.php';
headers_for('text/html; charset=utf-8');
$v = fn(string $f): string => $f . '?v=' . filemtime(__DIR__ . '/' . $f);
?>
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>Eternal Guild: rewrite the tavern</title>
<link rel="stylesheet" href="<?= $v('style.css') ?>">
<script src="<?= $v('app.js') ?>" defer></script>
</head>
<body>
<div id="app"><noscript>This page needs JavaScript.</noscript></div>
<div id="say" role="status" aria-live="polite"></div>
</body>
</html>
