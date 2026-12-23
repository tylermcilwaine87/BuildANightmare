#!/bin/bash
# plays every clip a boss has on the lab boss and prints what goes under the floor ([DEEP]).   bossdeep.sh BossId   (ONLY=GetUp: just those)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
bash "$U/cmd.sh" "_G.WALK=nil _G.BOSS='$1' $(cat "$U/srv_titan.luau")" Server 0 >/dev/null; sleep 2
n=$(grep -ac "CreatorOutput\] \[DEEP\] done" "$L")
bash "$U/cmd.sh" "local lib = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.BossPoses)['$1']; local list, sum = {}, 0
for name, d in lib do if type(d) == 'table' and d.Duration and d.Keys and not d.Loop and not name:find('Death') and name:find('${ONLY:-.}') then local hit = d.Duration * 0.45; for _, k in d.Markers or {} do if k[2] == 'Hit' then hit = k[1] break end end table.insert(list, { name, hit, d.Duration }) sum += d.Duration + 0.2 end end
table.sort(list, function(a, b) return a[1] < b[1] end) print('[BD] $1', #list, 'clips', math.ceil(sum), 's') _G.CLIPS = list _G.BODY = 'LabBoss' _G.HULLS = nil
$(cat "$U/cli_deep.luau")" Place1 0 >/dev/null
for i in $(seq 1 ${MAX:-95}); do sleep 1; [ "$(grep -ac "CreatorOutput\] \[DEEP\] done" "$L")" -gt "$n" ] && break; done
tail -3000 "$L" | grep -a "CreatorOutput\] \[BD\] \|CreatorOutput\] \[DEEP\] \|CreatorError" | tac | awk '{print} /\[BD\]/{exit}' | tac | cut -c70-330
