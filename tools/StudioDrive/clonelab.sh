#!/bin/bash
# parks a copy of the test body on each kind of legs side by side on the test floor (Lab_<legs>), so one run can
# measure them all at once (cli_sweep.luau). COPIES=4 (8 at most: the floor ends): that many of each, to share the clips between them (~4 times as quick)
#   PARTS="Head='DragonSkull', ..." clonelab.sh ScrapLegs MangyHoundLegs ...
# (one server script builds them all; the first body, from replay.sh, must be there: it makes the floor)
U="$(dirname "$0")"; list=$(printf "'%s'," "$@")
bash "$U/cmd.sh" "for _, x in workspace:GetDescendants() do if x:IsA('Model') and x.Name:find('^Lab') then x:Destroy() end end
for i, legs in { $list } do
	_G.KEEP_AI = false _G.TEST_LEGS = legs _G.NO_DRIVE = true _G.TEST_PARTS = { $PARTS }
	do $(cat "$U/srv_drive.luau") end
	task.wait(1.5) -- (till it stands)
	local n = game.ServerStorage.DevBridge:Invoke('NightmareSpawnService', 'GetNightmare', game.Players:GetPlayers()[1]) n.Archivable = true
	for k = 1, ${COPIES:-1} do local c = n:Clone() c.Name = 'Lab_' .. legs c:SetAttribute('LabCopy', k) c:SetAttribute('OwnerUserId', nil) c.Parent = n.Parent c:PivotTo(CFrame.new(20 + (k - 1) * 22, n:GetPivot().Position.Y, -85 + i * 25)) c.PrimaryPart:SetNetworkOwner(nil) end
	print('[CLONE]', legs, n:GetAttribute('Archetype'), n:GetPivot().Position.Y)
end print('[CLONED]')" Server 0 >/dev/null
L="$LOCALAPPDATA/Roblox/logs"
for i in $(seq 1 $((6 * $# + 5))); do sleep 1; bash "$U/qlog.sh" "CLONE" $# | grep -c "Lab\|CLONE\]" | grep -q "^$#$" && break; done
bash "$U/qlog.sh" "CLONE\]" $# | grep -o "CLONE.*"
