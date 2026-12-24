#!/bin/bash
# parks a copy of the test body on each kind of legs side by side on the test floor (Lab_<legs>), so one run can
# measure them all at once (cli_sweep.luau). COPIES=4 (8 at most: the floor ends): that many of each, to share the clips between them (~4 times as quick)
#   PARTS="..." clonelab.sh ScrapLegs MangyHoundLegs ...
U="$(dirname "$0")"; i=0
bash "$U/cmd.sh" "for _, x in workspace:GetDescendants() do if x:IsA('Model') and x.Name:find('^Lab') then x:Destroy() end end" Server 0 >/dev/null
for l in "$@"; do
	bash "$U/body.sh" "$l" >/dev/null
	bash "$U/cmd.sh" "local n = game.ServerStorage.DevBridge:Invoke('NightmareSpawnService', 'GetNightmare', game.Players:GetPlayers()[1]) n.Archivable = true
	for k = 1, ${COPIES:-1} do local c = n:Clone() c.Name = 'Lab_$l' c:SetAttribute('LabCopy', k) c:SetAttribute('OwnerUserId', nil) c.Parent = n.Parent c:PivotTo(CFrame.new(20 + (k - 1) * 22, n:GetPivot().Position.Y, -60 + $i * 25)) c.PrimaryPart:SetNetworkOwner(nil) end print('[CLONE]', '$l', n:GetAttribute('Archetype'))" Server 0 >/dev/null
	i=$((i + 1))
done
bash "$U/qlog.sh" "CLONE\]" $i | grep -o "CLONE.*"
