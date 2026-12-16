#!/bin/bash
# answers Studio's one-time "only paste code you trust" check in that window (my own code):
# click the dialog's text box (middle of the window), type the phrase, click the blue Paste
U="$(dirname "$0")"; T="${1:-Build A Nightmare}"; I="${2:-0}"
# (only if the dialog is really up: typed into a running game, the phrase's letters are hotkeys)
[ "$(powershell -NoProfile -ExecutionPolicy Bypass -File "$U/findpaste.ps1" -Title "$T" -Index $I -Detect)" = "dialog" ] || { echo "no dialog"; exit 0; }
read W H < <(powershell -NoProfile -ExecutionPolicy Bypass -File "$U/shot.ps1" -Out "$U/_tmp.png" -Title "$T" -Index $I -Scale 0.1 | sed -n 's/^window [^ ]* \([0-9]*\)x\([0-9]*\);.*/\1 \2/p')
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/click.ps1" -X $((W / 2 + 14)) -Y $((H / 2 + 250)) -Title "$T" -Index $I >/dev/null; sleep 0.3
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/keys.ps1" -Keys "^a{BACKSPACE}I trust this code" -Title "$T" -Index $I >/dev/null; sleep 0.6
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/findpaste.ps1" -Title "$T" -Index $I; sleep 0.5
