-- client: while srv_circlefight runs, the player runs round the boss, _G.ROUND studs off (16), turning back now and then
local P = game.Players.LocalPlayer
task.spawn(function()
	local a, way, t0 = 0, 1, os.clock()
	while os.clock() - t0 < 600 do
		task.wait(0.15)
		local id = workspace:GetAttribute("CircleBoss")
		local hum = P.Character and P.Character:FindFirstChildOfClass("Humanoid")
		if id and hum then
			local boss for _, e in game:GetService("CollectionService"):GetTagged("Boss") do if e:GetAttribute("BossId") == id and e:IsDescendantOf(workspace) then boss = e end end
			if boss and boss.PrimaryPart then
				local d = P.Character.PrimaryPart.Position - boss.PrimaryPart.Position
				if math.random() < 0.03 then way = -way end
				a = math.atan2(d.Z, d.X) + way * 0.5
				hum:MoveTo(boss.PrimaryPart.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * (_G.ROUND or 16))
			end
		end
	end
end)
print("[CIRCLE] running")
