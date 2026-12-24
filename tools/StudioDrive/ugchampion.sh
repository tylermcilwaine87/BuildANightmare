#!/bin/bash
# a champion of the ladder fights the player's fighter, which stands there and never tires: how many of its blows touch,
# and 40 frames of it.   ugchampion.sh 2..5 out-prefix      (a fresh Play up, KEEP_AI=true; nothing is saved)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"; s=$(($(wc -l < "$L") + 1)); T="${SECS:-32}"
bash "$U/cmd.sh" "workspace:SetAttribute('DevLadderOpen', true) _G.UG_INDEX = $1 _G.UG_CASES = {}; $(cat "$U/srv_ugthrow.luau")" Server 0 >/dev/null
for i in $(seq 1 20); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[UT\] done" && break; done
bash "$U/cmd.sh" "_G.UG_INDEX = nil task.spawn(function() local m = game.ServerStorage.DevBridge:Invoke('NightmareSpawnService', 'GetNightmare', game.Players:GetPlayers()[1]) for _ = 1, $((T * 5)) do local h = m.Parent and m:FindFirstChildOfClass('Humanoid') if not h or h.Health <= 0 then break end h.Health = h.MaxHealth task.wait(0.2) end end)" Server 0 >/dev/null
bash "$U/cmd.sh" "_G.BODY = nil _G.CAM_HOLD = nil _G.CAM_SECONDS = 1200 _G.CAM_ANGLE = 80 _G.CAM_DIST = 19 _G.CAM_LOOK = 0 _G.CAM_UP = 3; $(cat "$U/cli_cam2.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.GAP_BY = 'champion' _G.GAP_FOR = $T $(cat "$U/cli_strikegap.luau")" Place1 0 >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$2_" -Count 40 -EveryMs 160 -Title Place1 -Scale 0.33 -Region "300,170,900,640" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$2_" -Out "$2.png" -Cols 8 >/dev/null
for i in $(seq 1 $((T + 10))); do tail -n +$s "$L" | grep -aq "CreatorOutput\] \[GAP\] [0-9]* blows" && break; sleep 1; done
bash "$U/cmd.sh" "_G.GAP_BY = nil _G.GAP_FOR = nil" Place1 0 >/dev/null
tail -n +$s "$L" | grep -a "CreatorOutput\] \[\(GAP\|UT\)\]\|CreatorError" | sed 's/.*Output\] //;s/touching, by blow: //;s/, /\n   /g' | grep -v "drawn\|hit itself\|off its" | cut -c1-200
