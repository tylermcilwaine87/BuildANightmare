-- server: the test body itself (AI off) walks a 40-stud square at _G.SQ_SPEED with Humanoid:MoveTo
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
B:Invoke("NightmareAIService", "Unregister", m)
local hum = m:FindFirstChildOfClass("Humanoid")
local o = m.PrimaryPart.Position
task.spawn(function()
	hum.WalkSpeed = _G.SQ_SPEED or 16
	for _, p in { Vector3.new(40, 0, 0), Vector3.new(40, 0, 40), Vector3.new(0, 0, 40), Vector3.new(0, 0, 0) } do
		hum:MoveTo(o + p)
		hum.MoveToFinished:Wait()
	end
	print("[SQ] done")
end)
print("[SQ] start")
