-- server: what the boss is doing, once a second for _G.STALL_FOR (25) s: where it is, how far from the player, busy or not,
-- and every attribute that can hold it up. For a boss that stops attacking. Prints [STALL]
task.spawn(function()
	local P = game.Players:GetPlayers()[1]
	task.wait(3)
	local b = _G.FIGHT_BOSS
	for _ = 1, _G.STALL_FOR or 25 do
		if not b.Parent then break end
		local r, h, o = b.PrimaryPart, b:FindFirstChildOfClass("Humanoid"), {}
		for k, v in b:GetAttributes() do
			if (type(v) == "boolean" and v) or (type(v) == "number" and tostring(k):find("Until") and v > workspace:GetServerTimeNow()) then table.insert(o, k) end
		end
		print(string.format("[STALL] %s seq %s, %.0f from the player, anchored %s, speed %.1f, state %s, hp %.0f%% | %s", tostring(b:GetAttribute("ActionName")), tostring(b:GetAttribute("ActionSeq")), ((r.Position - P.Character.PrimaryPart.Position) * Vector3.new(1, 0, 1)).Magnitude, tostring(r.Anchored), r.AssemblyLinearVelocity.Magnitude, h:GetState().Name, h.Health / h.MaxHealth * 100, table.concat(o, " ")))
		task.wait(1)
	end
end)
