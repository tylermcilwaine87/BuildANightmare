-- server: the test body takes _G.REACTS (e.g. {"Heavy","Cross"}) one after another
local P = game.Players:GetPlayers()[1]
local m = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P)
local h = m:FindFirstChildOfClass("Humanoid"); h:MoveTo(m.PrimaryPart.Position)
local remote = require(game.ReplicatedStorage.Shared.Net).Get("CombatFeedback")
task.spawn(function()
	for _, kind in _G.REACTS or { "Heavy", "Cross", "Body", "Leg", "Upper" } do
		remote:FireAllClients("Damage", { Target = m, Amount = 0, Position = m.PrimaryPart.Position, Dir = -m.PrimaryPart.CFrame.LookVector, React = kind })
		print("[RW] fired", kind)
		task.wait(0.9)
	end
end)
