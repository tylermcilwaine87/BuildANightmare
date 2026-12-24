#!/bin/bash
# full live check: restart Play, spawn the test body (TEST_LEGS), camera on it, measure the drive
U="$(dirname "$0")"
F() { powershell -NoProfile -ExecutionPolicy Bypass -File "$U/focus.ps1" -Which "$1" -Show $2 >/dev/null; }
[ "$1" = "noreplay" ] || bash "$U/replay.sh"
L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"; s=$(($(wc -l < "$L") + 1)) # (only this run's lines: it once showed the last body's for its own)
F Place1 3; sleep 0.5
bash "$U/cmd.sh" "_G.BODY = nil; _G.MEASURE_SECONDS = ${SECS:-36}; _G.SLIPLOG = 10; $(cat $U/cli_measure2.luau)" Place1 0 >/dev/null
F Server 3; sleep 0.3
bash "$U/cmd.sh" "$(cat $U/srv_drive2.luau)" Server 0 >/dev/null
F Server 6; F Place1 3
sleep $(( ${SECS:-36} + 6 ))
out=$(tail -n +$s "$L" | grep -a "CreatorOutput\] \[GAITM2\]\|CreatorOutput\] \[GAITS\]\|CreatorError" | cut -c60-230)
[ -n "$out" ] && echo "$out" || echo "NOTHING MEASURED"
