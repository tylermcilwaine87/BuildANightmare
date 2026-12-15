#!/bin/bash
# usage: cmd.sh "lua code" [TitlePrefix] [Index]  -> runs it in that Studio window's command bar
U="$(dirname "$0")"
printf '%s' "$1" > "$U/_cmd.luau"
powershell -NoProfile -Command "Get-Content -Raw '$U/_cmd.luau' | Set-Clipboard"
T="${2:-Build A Nightmare}"; I="${3:-0}"
# the command bar runs along the bottom of the window; find it from the window height
H=$(powershell -NoProfile -ExecutionPolicy Bypass -File "$U/shot.ps1" -Out "$U/_tmp.png" -Title "$T" -Index $I -Scale 0.1 | sed -n 's/^window [^ ]* [0-9]*x\([0-9]*\);.*/\1/p')
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/click.ps1" -X 600 -Y $((H - 60)) -Title "$T" -Index $I >/dev/null
sleep 0.3
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/keys.ps1" -Keys "^a^v" -Title "$T" -Index $I >/dev/null
sleep 0.3
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/keys.ps1" -Keys "^{ENTER}" -Title "$T" -Index $I >/dev/null
echo "ran in $T #$I (bar at y=$((H - 60)))"
