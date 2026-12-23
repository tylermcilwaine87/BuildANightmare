-- server: knocks the lab boss (_G.BOSS) down all four ways, one after another, and prints how far over it is
-- (_G.LIE_MINE: the player's own test body instead) every 0.2 s (degrees) and which get-up it is given. [LIE]
local m = workspace:FindFirstChild("LabBoss")
if _G.LIE_MINE then m = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", game.Players:GetPlayers()[1]) end
local r = m.PrimaryPart
local weight = 0 for _, p in m:GetDescendants() do if p:IsA("BasePart") and p ~= r and not p.Massless then weight += p:GetMass() end end
task.spawn(function() for _, w in { "back", "front", "left", "right" } do
	local cf = r.CFrame
	local way = ({ back = -cf.LookVector, front = cf.LookVector, left = -cf.RightVector, right = cf.RightVector })[w]
	game.ServerStorage.DevBridge:Invoke("RagdollService", "Ragdoll", m, way * 6, way, 1.6, { IgnoreCooldown = true, AllowImmune = true, SpinScale = not _G.LIE_MINE and 0.4 or nil })
	local limbs = 0 for _, p in m:GetDescendants() do if p:IsA("BasePart") and p ~= r and not p.Massless then limbs += p:GetMass() end end
	local t0, rows = os.clock(), {}
	while m:GetAttribute("Ragdolled") and os.clock() - t0 < 4 do
		if os.clock() - t0 >= #rows * 0.2 then table.insert(rows, string.format("%.0f", math.deg(math.acos(math.clamp(r.CFrame.UpVector.Y, -1, 1))))) end
		task.wait()
	end
	print("[LIE]", m:GetAttribute("BossId") or m:GetAttribute("Archetype") or "Mine", w, "body", math.floor(r:GetMass()), "limbs", math.floor(limbs), "|", table.concat(rows, " "), "| up from", m:GetAttribute("GetUpFrom"))
	task.wait(3.4)
end print("[LIE] done") end)
