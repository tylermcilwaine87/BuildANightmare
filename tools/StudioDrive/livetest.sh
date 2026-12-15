#!/bin/bash
# full live check: restart Play, spawn the test body (TEST_LEGS), camera on it, measure the drive
U="$(dirname "$0")"
F() { powershell -NoProfile -ExecutionPolicy Bypass -File "$U/focus.ps1" -Which "$1" -Show $2 >/dev/null; }
[ "$1" = "noreplay" ] || bash "$U/replay.sh"
F Place1 3; sleep 0.5
bash "$U/cmd.sh" "_G.MEASURE_SECONDS = ${SECS:-36}; _G.SLIPLOG = 10; $(cat $U/cli_measure2.luau)" Place1 0 >/dev/null
F Server 3; sleep 0.3
bash "$U/cmd.sh" "$(cat $U/srv_drive2.luau)" Server 0 >/dev/null
F Server 6; F Place1 3
sleep $(( ${SECS:-36} + 6 ))
bash "$U/qlog.sh" "GAITM2\|GAITS" 18 | cut -c66-230
