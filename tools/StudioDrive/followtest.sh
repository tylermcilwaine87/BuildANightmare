#!/bin/bash
# the companion (AI on) follows its owner round a 40-stud square; measures its feet (prints [GAITM2])
U="$(dirname "$0")"
F() { powershell -NoProfile -ExecutionPolicy Bypass -File "$U/focus.ps1" -Which "$1" -Show $2 >/dev/null; }
F Place1 3
bash "$U/cmd.sh" "_G.CAM_SECONDS = 1200; _G.CAM_ANGLE = 30; _G.CAM_DIST = 20; $(cat $U/cli_cam2.luau)" Place1 0 >/dev/null
sleep 1
bash "$U/cmd.sh" "_G.MEASURE_SECONDS = 14; _G.SLIPLOG = ${SLIPLOG:-6}; $(cat $U/cli_measure2.luau)" Place1 0 >/dev/null
F Server 3; sleep 0.2
bash "$U/cmd.sh" "$(cat $U/srv_follow.luau)" Server 0 >/dev/null
F Server 6; F Place1 3
sleep 17
bash "$U/qlog.sh" "GAITM2\] [a-z]\|GAITS" 14 | cut -c66-230
