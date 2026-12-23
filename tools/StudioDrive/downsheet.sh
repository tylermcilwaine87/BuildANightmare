#!/bin/bash
# knocks the test body down and films it falling, lying and getting up (24 frames, 0.15 s apart).
#   downsheet.sh out-prefix back|front|left|right
U="$(dirname "$0")"
rm -f "$1"[0-9][0-9].png
s=$(date +%s%N)
bash "$U/cmd.sh" "_G.RD_WAY = '$2'; _G.RD_TIME = 1.4; _G.RD_DELAY = 10; $(cat $U/srv_ragdoll.luau)" Server >/dev/null
bash "$U/cmd.sh" "_G.X = 1" Place1 >/dev/null # (the client's tab in front: takes up to 5 s)
w=$(( 13600 - ($(date +%s%N) - s) / 1000000 ))
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$1" -DelayMs $(( w > 0 ? w : 0 )) -Count 24 -EveryMs 130 -Title Place1 -Scale 0.33 -Region "250,150,1000,690" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$1" -Out "$1_sheet.png" -Cols 6 >/dev/null
bash "$U/qlog.sh" "RD\]" 2 | cut -c66-120
