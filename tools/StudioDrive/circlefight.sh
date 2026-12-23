#!/bin/bash
# a real fight with the player running round the boss, its own attacks (needs replay with KEEP_AI=true):
#   [FOR=28] [ENRAGE=true] circlefight.sh BossId [BossId ...]       see srv_circlefight.luau
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
bash "$U/cmd.sh" "$(cat "$U/cli_circlerun.luau")" Place1 0 >/dev/null
for id in "$@"; do
	s=$(($(wc -l < "$L") + 1))
	bash "$U/cmd.sh" "$(cat "$U/cli_drawnturn.luau")" Place1 0 >/dev/null
	bash "$U/cmd.sh" "_G.BOSS='$id' _G.FIGHT_TIME=${FOR:-28} _G.ENRAGE=${ENRAGE:-nil} $(cat "$U/srv_circlefight.luau")" Server 0 >/dev/null
	for i in $(seq 1 $((${FOR:-28} + 20))); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[CIRCLE\] done" && break; done
	tail -n +$s "$L" | grep -a "CreatorOutput\] \[CIRCLE\]\|CreatorOutput\] \[DRAWN\]\|CreatorError" | grep -v "done$" | sed 's/.*Creator[A-Za-z]*\] //' | cut -c1-420
done
