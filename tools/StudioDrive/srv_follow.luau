-- server: the companion (AI on) follows its owner while the owner's character walks a square
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
local ch = P.Character
local hum = ch:FindFirstChildOfClass("Humanoid")
local o = ch.PrimaryPart.Position
task.spawn(function()
	hum.WalkSpeed = 16
	for _, p in { Vector3.new(40, 0, 0), Vector3.new(40, 0, 40), Vector3.new(0, 0, 40), Vector3.new(0, 0, 0) } do
		hum:MoveTo(o + p)
		task.wait(3)
	end
	print("[FOLLOW] done")
end)
print("[FOLLOW] start", m and m.Name)
