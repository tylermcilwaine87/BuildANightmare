-- server: the test body stands, begins an idle habit, and sets off walking part way through it (and, to compare, from
-- standing), again and again: does the first step slide? cli_turnslip.luau counts. [TURN]  (starts.sh)
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
B:Invoke("NightmareAIService", "Unregister", m)
local h, root = m:FindFirstChildOfClass("Humanoid"), m.PrimaryPart
for _, a in root:GetChildren() do if a:IsA("AlignOrientation") then a.Enabled = false end end
h.AutoRotate = true
local o = Vector3.new(root.Position.X, 601, root.Position.Z)
local HABITS = { "Idle_ShadowTentacle", "Idle_ObsidianHeart", "Idle_FrostHorns" }
task.spawn(function()
	for i = 1, _G.STARTS or 16 do
		local habit = i % 4 ~= 0
		if habit then m:SetAttribute("PlayHabit", nil) m:SetAttribute("PlayHabit", HABITS[i % 3 + 1]) end
		task.wait(0.5 + 0.1 * (i % 5))
		m:SetAttribute("TurnMode", habit and "off a habit" or "standing")
		h.WalkSpeed = i % 2 == 0 and 8 or 14
		local a = i * 2.4
		h:MoveTo(o + Vector3.new(9 * math.cos(a), 0, 9 * math.sin(a)))
		task.wait(1)
		h:MoveTo(root.Position)
		task.wait(1.1)
	end
	m:SetAttribute("TurnMode", "done")
end)
