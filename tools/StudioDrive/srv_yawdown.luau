-- server: knocks the test body down _G.YD_WAYS one after another; how far it turned about the upright while down,
-- the fastest it turned, how long the legs kept shaking. Prints [YD]
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
local r = m.PrimaryPart
task.spawn(function()
	for _, way in _G.YD_WAYS or { "front", "front", "back", "back", "left", "right" } do
		local cf = r.CFrame
		local dir = ({ back = -cf.LookVector, front = cf.LookVector, left = -cf.RightVector, right = cf.RightVector })[way]
		B:Invoke("RagdollService", "Ragdoll", m, dir * 6, dir, 1.4, { IgnoreCooldown = true })
		local turned, fast, t0, late = 0, 0, os.clock(), {}
		while m:GetAttribute("Ragdolled") and os.clock() - t0 < 5 do
			local dt = task.wait()
			local w = r.AssemblyAngularVelocity.Y
			turned += w * dt; fast = math.max(fast, math.abs(w))
			table.insert(late, string.format("%.1f", w))
		end
		local pick = {}
		for i = 1, #late, math.max(1, math.floor(#late / 12)) do table.insert(pick, late[i]) end
		print(string.format("[YD] %-5s turned %4.0f deg, fastest %.1f rad/s, up from %s, %.1f s | %s", way, math.deg(turned), fast, tostring(m:GetAttribute("GetUpFrom")), os.clock() - t0, table.concat(pick, " ")))
		task.wait(1.8)
	end
	print("[YD] done")
end)
