#!/bin/bash
# a poison or a burn ticking on the player's Nightmare must not rock it as a blow does; a shock (a zap) does.   tick.sh [Poison|Burn|Shock]
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"; s=$(($(wc -l < "$L") + 1))
bash "$U/cmd.sh" "_G.TICK_ID = \"${1:-Poison}\" $(cat "$U/srv_tick.luau")" Server 0 >/dev/null
bash "$U/cmd.sh" "$(cat "$U/cli_tick.luau")" Place1 0 >/dev/null
for i in $(seq 1 15); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[TICK\] done" && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[TICK\]\|CreatorError" | sed 's/.*Output\] //' | cut -c1-200
