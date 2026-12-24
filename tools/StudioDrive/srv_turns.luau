-- server: the test body does nothing but turn for _G.TURN_TIME (32) seconds: small circles both ways, square corners, and
-- straight back the way it came, at walking and running speed, round the middle of the test floor. [TURNS]
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
B:Invoke("NightmareAIService", "Unregister", m)
local h, root = m:FindFirstChildOfClass("Humanoid"), m.PrimaryPart
for _, a in root:GetChildren() do if a:IsA("AlignOrientation") then a.Enabled = false end end
h.AutoRotate = true
local o = Vector3.new(root.Position.X, 601, root.Position.Z)
task.spawn(function()
	local t0, phase = os.clock(), 0
	local function mode(name) m:SetAttribute("TurnMode", name) end
	while os.clock() - t0 < (_G.TURN_TIME or 32) do
		phase += 1
		local dir = phase % 2 == 0 and 1 or -1
		mode("circle") h.WalkSpeed = 8
		for i = 1, 9 do local a = i * 0.7 * dir h:MoveTo(o + Vector3.new(7 * math.cos(a), 0, 7 * math.sin(a))) task.wait(0.5) end
		mode("corner") h.WalkSpeed = phase % 2 == 0 and 15 or 8
		for i = 1, 4 do local a = math.floor(i) * math.pi / 2 * dir h:MoveTo(o + Vector3.new(12 * math.cos(a), 0, 12 * math.sin(a))) task.wait(0.9) end
		mode("back") h.WalkSpeed = phase % 2 == 0 and 8 or 15
		for i = 1, 4 do h:MoveTo(o + Vector3.new(i % 2 == 0 and 12 or -12, 0, 0)) task.wait(0.8) end
	end
	mode("done")
	h:MoveTo(root.Position)
end)
