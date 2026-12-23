#!/bin/bash
# floors the lab boss (srv_titan.luau) the way BossService's odd-time knockdown does, and films it going
# down, lying and getting up (24 frames).   labdown.sh out-prefix back|front|left|right [every-ms]
U="$(dirname "$0")"; rm -f "$1"[0-9][0-9].png
s=$(date +%s%N)
bash "$U/cmd.sh" "_G.RD_BODY = 'LabBoss'; _G.RD_SPIN = 0.4; _G.RD_WAY = '$2'; _G.RD_TIME = 1.6; _G.RD_DELAY = 6.5; $(cat $U/srv_ragdoll.luau)" Server >/dev/null
bash "$U/cmd.sh" "_G.BODY = 'LabBoss'; _G.CAM_HOLD = true; _G.CAM_ANGLE = 20; _G.CAM_DIST = 42; _G.CAM_LOOK = 1; _G.CAM_UP = 4; _G.CAM_SECONDS = 3000; $(cat $U/cli_cam2.luau)" Place1 >/dev/null
w=$(( ${AT:-9500} - ($(date +%s%N) - s) / 1000000 ))
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$1" -DelayMs $(( w > 0 ? w : 0 )) -Count 24 -EveryMs ${3:-230} -Title Place1 -Scale 0.3 -Region "250,150,1000,690" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$1" -Out "$1_sheet.png" -Cols 6 >/dev/null
bash "$U/qlog.sh" "RD\]" 2 | cut -c66-120; echo "waited $w"
