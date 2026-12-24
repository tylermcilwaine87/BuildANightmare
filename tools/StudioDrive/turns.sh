#!/bin/bash
# the test body turning for 32 s (srv_turns + cli_turnslip): how many steps slid, by kind of turn, and why ([TURN]).
#   turns.sh [Legs]        (Play up, no AI; Legs: puts a fresh body on those first)
U="$(dirname "$0")"; [ -n "$1" ] && bash "$U/body.sh" "$1" >/dev/null
L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"; s=$(($(wc -l < "$L") + 1))
bash "$U/cmd.sh" "_G.TURN_ROWS = ${ROWS:-false} $(cat "$U/cli_turnslip.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.TURN_TIME = ${SECS:-32} $(cat "$U/srv_turns.luau")" Server 0 >/dev/null
for i in $(seq 1 $((${SECS:-32} + 18))); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[TURN\] done" && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[TURN\]\|CreatorError" | sed 's/.*Output\] //' | cut -c1-260
tail -n +$s "$L" | grep -a "CreatorOutput\] \[TURN\] all: 0 of 0" >/dev/null && echo "NOTHING MEASURED: no foot came down on the test floor (is the body on it? wait for [GAITD] spawned)"
true
