-- server: the test body (or `_G.REACT_BODY`, by name) takes _G.REACTS one after another: a kind ("Heavy", "Cross"...) or
-- { kind, share of its health, heavy? } (how hard: the client scales the reaction by it)
local P = game.Players:GetPlayers()[1]
local m = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P)
if _G.REACT_BODY then m = workspace:FindFirstChild(_G.REACT_BODY, true) end
local h = m:FindFirstChildOfClass("Humanoid"); h:MoveTo(m.PrimaryPart.Position)
local remote = require(game.ReplicatedStorage.Shared.Net).Get("CombatFeedback")
task.spawn(function()
	for _, r in _G.REACTS or { "Heavy", "Cross", "Body", "Leg", "Upper" } do
		local kind, share, heavy = r, 0.1, false
		if type(r) == "table" then kind, share, heavy = r[1], r[2], r[3] == true end
		remote:FireAllClients("Damage", { Target = m, Amount = math.floor(h.MaxHealth * share + 0.5), Position = m.PrimaryPart.Position, Dir = -m.PrimaryPart.CFrame.LookVector, React = kind, Heavy = heavy })
		print("[RW] fired", kind, share, heavy)
		task.wait(_G.REACT_GAP or 0.9)
	end
end)
