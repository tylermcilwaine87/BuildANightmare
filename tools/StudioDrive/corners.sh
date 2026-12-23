#!/bin/bash
# a boss with no brain walks a square for 36 s: how fast it turns at each corner and how far its feet slide there ([CORNER]).
#   corners.sh [BossId] [walk speed]      (Play up)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
bash "$U/cmd.sh" "_G.WALK=true _G.WALK_SPEED=${2:-nil} _G.BOSS='${1:-ScrapTitan}' $(cat "$U/srv_titan.luau")" Server 0 >/dev/null; sleep 2; s=$(($(wc -l < "$L") + 1))
bash "$U/cmd.sh" "_G.BODY='LabBoss' _G.CORNER_FOR=${FOR:-36} $(cat "$U/cli_corner.luau")" Place1 0 >/dev/null
for i in $(seq 1 $((${FOR:-36} + 8))); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[CORNER\] done" && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[CORNER\]\|CreatorError" | sed 's/.*Output\] \[CORNER\] //' | cut -c1-300
