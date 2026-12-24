#!/bin/bash
# The lines desk on this machine, with throwaway words: http://localhost:8017/  (guest: test-guest, owner: test-owner)
#   wsl bash tools/lines_desk/dev.sh
# Its data is a copy on WSL's own disk (SQLite can't lock a file properly on a Windows drive seen from WSL).
cd "$(dirname "$0")" || exit 1
[ -f build/data/content.json ] || { echo "Run build_content.py first."; exit 1; }
export LINES_DATA="$HOME/.cache/lines-desk-dev"
mkdir -p "$LINES_DATA" && rm -rf "$LINES_DATA/img" "$LINES_DATA/lines.sqlite" && cp -r build/data/content.json build/data/img "$LINES_DATA/" || exit 1
php8.3 -r 'file_put_contents(getenv("LINES_DATA") . "/config.php", "<?php return " . var_export(["guest" => password_hash("test-guest", PASSWORD_DEFAULT), "owner" => password_hash("test-owner", PASSWORD_DEFAULT), "salt" => "dev"], true) . ";\n");'
PHP_CLI_SERVER_WORKERS=6 exec php8.3 -S 0.0.0.0:8017 -t site
