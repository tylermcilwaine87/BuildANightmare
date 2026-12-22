-- server: the test body plays clips _G.CLIPS ({ {name, windup, duration, [next after]}, ... }) one after another
local P = game.Players:GetPlayers()[1]
local m = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P)
local h = m:FindFirstChildOfClass("Humanoid"); h:MoveTo(m.PrimaryPart.Position)
task.spawn(function()
	for _, c in _G.CLIPS or { { "Gym_Roundhouse", 0.5, 1.5 } } do
		m:SetAttribute("ActionName", c[1]); m:SetAttribute("ActionWindup", c[2]); m:SetAttribute("ActionDuration", c[3])
		m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		print("[RW] clip", c[1])
		task.wait(c[4] or (c[3] + 0.4)) -- (c[4]: start the next that soon, cutting into this one as a chained string does)
	end
end)
