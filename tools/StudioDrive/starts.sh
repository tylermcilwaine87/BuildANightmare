#!/bin/bash
# the test body setting off, from standing and in the middle of an idle habit: how many of its steps slid ([TURN]).
#   STARTS=16 starts.sh        (Play up, no AI)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"; s=$(($(wc -l < "$L") + 1))
bash "$U/cmd.sh" "_G.TURN_ROWS = ${ROWS:-false} $(cat "$U/cli_turnslip.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.STARTS = ${STARTS:-16} $(cat "$U/srv_starts.luau")" Server 0 >/dev/null
for i in $(seq 1 $((${STARTS:-16} * 3 + 10))); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[TURN\] done" && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[TURN\]\|CreatorError" | sed 's/.*Output\] //' | cut -c1-260
