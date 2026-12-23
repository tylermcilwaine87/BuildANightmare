#!/bin/bash
# plays the five get-ups on the player's test body and prints what goes under the floor ([DEEP]).
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
n=$(grep -ac "CreatorOutput\] \[DEEP\] done" "$L")
bash "$U/cmd.sh" "_G.HULLS=nil _G.BODY=nil _G.CLIPS={{'GetUp_Back',0.7,1.6},{'GetUp_Front',0.7,1.6},{'GetUp_SideL',0.8,1.8},{'GetUp_SideR',0.8,1.8},{'GetUp_Feet',0.27,0.6}} $(cat "$U/cli_deep.luau")" Place1 0 >/dev/null
for i in $(seq 1 25); do sleep 1; [ "$(grep -ac "CreatorOutput\] \[DEEP\] done" "$L")" -gt "$n" ] && break; done
grep -a "CreatorOutput\] \[DEEP\] GetUp" "$L" | tail -5 | cut -c70-420
