#!/bin/bash
# parks a copy of the test body on each kind of legs side by side on the test floor (Lab_<legs>), so one run can
# measure them all at once (cli_sweep.luau).   PARTS="..." clonelab.sh ScrapLegs MangyHoundLegs ...
U="$(dirname "$0")"; i=0
bash "$U/cmd.sh" "for _, x in workspace:GetDescendants() do if x:IsA('Model') and x.Name:find('^Lab') then x:Destroy() end end" Server 0 >/dev/null
for l in "$@"; do
	bash "$U/body.sh" "$l" >/dev/null
	bash "$U/cmd.sh" "local n = game.ServerStorage.DevBridge:Invoke('NightmareSpawnService', 'GetNightmare', game.Players:GetPlayers()[1]) n.Archivable = true
	local c = n:Clone() c.Name = 'Lab_$l' c:SetAttribute('OwnerUserId', nil) c.Parent = n.Parent c:PivotTo(CFrame.new(60, n:GetPivot().Position.Y, -60 + $i * 25)) c.PrimaryPart:SetNetworkOwner(nil) print('[CLONE]', c.Name, c:GetAttribute('Archetype'), c.PrimaryPart.Position)" Server 0 >/dev/null
	i=$((i + 1))
done
bash "$U/qlog.sh" "CLONE\]" $i | grep -o "CLONE.*"
