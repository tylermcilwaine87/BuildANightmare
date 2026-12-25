#!/bin/bash
# floors the lab boss (or the player's own test body: mine) sixteen times and shows the frames round any jump as it gets up (cli_getuplag, [LAG]), about 75 s.   getupjump.sh BossId | mine
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
if [ "$1" = mine ]; then B="Nightmare_'..game.Players.LocalPlayer.UserId..'"; MINE=true; else B=LabBoss; MINE=nil; bash "$U/cmd.sh" "_G.WALK=nil _G.BOSS='$1' $(cat "$U/srv_titan.luau")" Server 0 >/dev/null; sleep 1.5; fi; s=$(wc -l < "$L")
bash "$U/cmd.sh" "_G.BODY='$B' _G.LAG_TIMES=16 $(cat "$U/cli_getuplag.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.LIE_MINE = $MINE $(sed "s/task\.wait(3\.4)/task.wait(${GAP:-2.4})/; s/task\.spawn(function() for _, w in/task.spawn(function() for _ = 1, 4 do for _, w in/; s/^end print(\"\[LIE\] done\") end)/end end print(\"[LIE] done\") end)/" "$U/srv_lie.luau")" Server 0 >/dev/null
for i in $(seq 1 90); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[LAG\] done" && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[LAG\]" | sed 's/.*\[LAG\] //'
