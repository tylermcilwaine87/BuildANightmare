#!/bin/bash
# films a named body taking a heavy blow of each kind (Heavy, Cross, Body, Leg, Upper).   reactfilm.sh out body [angle] [frames] [ms]
U="$(dirname "$0")"
bash "$U/cmd.sh" "_G.BODY='$2' _G.CAM_HOLD=true _G.CAM_SECONDS=1200 _G.CAM_ANGLE=${3:-45} _G.CAM_DIST=${CAM_DIST:-17} _G.CAM_LOOK=${CAM_LOOK:-0} _G.CAM_UP=3; $(cat "$U/cli_cam2.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.REACT_BODY='$2' _G.REACT_GAP=1.0 _G.REACTS={{'Heavy',0.15,true},{'Cross',0.15,true},{'Body',0.15,true},{'Leg',0.15,true},{'Upper',0.15,true}} task.wait(2.6) $(cat "$U/srv_react.luau")" Server 0 >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$1_" -Count "${4:-36}" -EveryMs "${5:-150}" -DelayMs 300 -Title Place1 -Scale 0.3 -Region "250,150,1000,690" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$1_" -Out "$1.png" -Cols 6 >/dev/null
