#!/bin/bash
# films one clip on the test body, close, from any side.   chainfilm.sh out angle clip duration windup [frames] [every ms]
# (angle: degrees round from its right side toward its front; 215 = its front left, 250 = behind it)
U="$(dirname "$0")"
bash "$U/cmd.sh" "_G.CAM_SECONDS=1200 _G.CAM_ANGLE=$2 _G.CAM_DIST=${CAM_DIST:-16} _G.CAM_LOOK=0 _G.CAM_UP=3; $(cat "$U/cli_cam2.luau")" Place1 0 >/dev/null; sleep 0.8
bash "$U/cmd.sh" "_G.REEL={{'$3',$5,$4}}; _G.REEL_GAP=0.4; _G.REEL_ID=(_G.REEL_ID or 0)+1; $(cat "$U/cli_reel.luau")" Place1 0 >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$1_" -Count "${6:-20}" -EveryMs "${7:-110}" -DelayMs 100 -Title Place1 -Scale "${SCALE:-0.4}" -Region "300,170,900,640" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$1_" -Out "$1.png" -Cols 5 >/dev/null
