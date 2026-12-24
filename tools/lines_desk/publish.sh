#!/bin/bash
# Puts the lines desk online at https://raphaelreck.com/secret/game/ , or updates it. From PowerShell:
#   wsl bash "/mnt/f/GAME I AM MAKING/shiningsun/tools/lines_desk/publish.sh"
#   add  --new-words  to change the two words (everybody already in stays in)
# It touches two folders of the hosting account and nothing else:
#   ~/raphaelreck.com/secret/game/   the page
#   ~/game-lines/                    the lines, the pictures, the words (hashed) and the database, outside the web folder
# What people wrote is never overwritten: a copy of the database comes back to build/backup/ first.
set -euo pipefail
cd "$(dirname "$0")"
HOST=o2switch
WEB=raphaelreck.com/secret/game
DATA=game-lines
[ -f build/data/content.json ] || { echo "Run  python tools/lines_desk/build_content.py  first."; exit 1; }

echo "Checking the server..."
ssh "$HOST" "test -d raphaelreck.com && php -r 'exit(PHP_VERSION_ID >= 80100 && extension_loaded(\"pdo_sqlite\") && extension_loaded(\"mbstring\") ? 0 : 1);'" \
	|| { echo "Stopped: no raphaelreck.com folder there, or its PHP has no SQLite. Nothing was changed."; exit 1; }
ssh "$HOST" "mkdir -p $WEB $DATA && chmod 700 $DATA"
if ssh "$HOST" "test -f $DATA/lines.sqlite"; then
	mkdir -p build/backup
	rsync -t "$HOST:$DATA/lines.sqlite" "build/backup/lines-$(date +%Y%m%d-%H%M%S).sqlite"
	echo "Saved a copy of what people wrote in build/backup/."
fi

echo "Sending..."
rsync -rt --chmod=D700,F600 build/data/content.json build/data/img "$HOST:$DATA/"
rsync -rt --delete --chmod=D755,F644 site/ "$HOST:$WEB/"

if [ "${1:-}" = "--new-words" ] || ! ssh "$HOST" "test -f $DATA/config.php"; then
	# The words are made on the server and shown here once. Only their hashes are kept.
	ssh "$HOST" "DATA=$DATA php" <<'PHP'
<?php
$list = explode(' ', 'amber anvil apple barley bell bramble bread candle cellar chestnut cider clover copper crow ember fable feather fiddle flint fox hazel hearth heron honey ivy juniper kettle lantern linen maple meadow mill moss oak otter owl pepper pine plum quill raven reed river rye saddle sage spoon sparrow thistle thyme timber velvet walnut wicker willow wren');
$make = fn(int $n): string => implode('-', array_map(fn() => $list[random_int(0, count($list) - 1)], range(1, $n))) . '-' . random_int(10, 99);
$guest = $make(3);
$owner = $make(5);
$file = getenv('HOME') . '/' . getenv('DATA') . '/config.php';
$old = is_file($file) ? require $file : [];
umask(0077);
file_put_contents($file, '<?php return ' . var_export(['guest' => password_hash($guest, PASSWORD_DEFAULT),
    'owner' => password_hash($owner, PASSWORD_DEFAULT), 'salt' => $old['salt'] ?? bin2hex(random_bytes(16))], true) . ";\n");
echo "\nKeep these two. They are shown only now.\n\n";
echo "  Send this link to your friends:  https://raphaelreck.com/secret/game/#word=$guest\n";
echo "  Only for you:                    https://raphaelreck.com/secret/game/#word=$owner\n";
PHP
else
	echo "The words are the same as before."
fi
echo
echo "Online: https://raphaelreck.com/secret/game/"
