#!/bin/bash
# floors a body all four ways and prints, for each get-up, the biggest jump and what goes under the floor ([GU]).
#   falls.sh mine | BossId        (~22 s)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
B=nil; if [ "$1" != mine ]; then B="'LabBoss'"; bash "$U/cmd.sh" "_G.WALK=nil _G.BOSS='$1' $(cat "$U/srv_titan.luau")" Server 0 >/dev/null; sleep 1.5; fi
n=$(grep -ac "CreatorOutput\] \[GU\] under" "$L")
bash "$U/cmd.sh" "_G.BODY=$B _G.GU_TIMES=4 _G.GU_LEAST=${LEAST:-0.15} $(cat "$U/cli_getup.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.LIE_MINE=$([ "$1" = mine ] && echo true || echo nil) $(cat "$U/srv_lie.luau")" Server 0 >/dev/null
for i in $(seq 1 30); do sleep 1; [ "$(grep -ac "CreatorOutput\] \[GU\] under" "$L")" -ge "$((n + 4))" ] && break; done
grep -a "CreatorOutput\] \[GU\]" "$L" | tail -8 | cut -c70-${WIDE:-330}
