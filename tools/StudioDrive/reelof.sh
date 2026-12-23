#!/bin/bash
# films several clips one after another on a named body.   reelof.sh out body angle count ms "{'UG_Jab',0.25,0.62},{...}"
U="$(dirname "$0")"
bash "$U/cmd.sh" "_G.BODY='$2' _G.CAM_HOLD=true _G.CAM_SECONDS=1200 _G.CAM_ANGLE=$3 _G.CAM_DIST=${CAM_DIST:-17} _G.CAM_LOOK=0 _G.CAM_UP=3; $(cat "$U/cli_cam2.luau")" Place1 0 >/dev/null; sleep 0.6
bash "$U/cmd.sh" "_G.REEL={$6}; _G.REEL_GAP=0.25; _G.REEL_ID=(_G.REEL_ID or 0)+1; $(cat "$U/cli_reel.luau")" Place1 0 >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$1_" -Count "$4" -EveryMs "$5" -DelayMs 60 -Title Place1 -Scale "${SCALE:-0.33}" -Region "300,170,900,640" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$1_" -Out "$1.png" -Cols 6 >/dev/null
