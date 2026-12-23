-- server: finishes one Training enemy of each kind off with a heavy blow, all at once, and prints how each lies:
-- every 0.4 s its middle's speed, its fastest piece, its tilt and how far its middle is off the ground. [EKO]
local P = game.Players:GetPlayers()[1]
local seen = {}
for _, m in game:GetService("CollectionService"):GetTagged("Enemy") do
	local kind = m:GetAttribute("EnemyType") or m.Name
	local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
	if not seen[kind] and h and h.Health > 0 and r and not m:GetAttribute("BossId") then
		seen[kind] = true
		task.spawn(function()
			local was = r.Anchored
			h.Health = 1
			local dealt = game.ServerStorage.DevBridge:Invoke("CombatService", "ApplyDamage", { Target = m, Attacker = P.Character, AllowSourceless = true, BaseDamage = 900, Unblockable = true, IgnoreDefence = true, HitDirection = -r.CFrame.LookVector, Source = "Handler:Test", React = "Cross", Heavy = true, Knockback = 30 })
			local t0, rows = os.clock(), {}
			while m.Parent and os.clock() - t0 < 2.7 do
				if os.clock() - t0 >= (#rows + 1) * 0.4 then
					local top, name = 0, "-"
					for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.AssemblyLinearVelocity.Magnitude > top then top, name = p.AssemblyLinearVelocity.Magnitude, p.Name end end
					local rp = RaycastParams.new(); rp.FilterDescendantsInstances = { m }
					local hit = workspace:Raycast(r.Position, Vector3.new(0, -30, 0), rp)
					table.insert(rows, string.format("%.1f%s:%.1f %s %.0f /%d h%.1f", os.clock() - t0, r.Anchored and "a" or "", r.AssemblyLinearVelocity.Magnitude, name, top, math.deg(math.acos(math.clamp(r.CFrame.UpVector.Y, -1, 1))), hit and hit.Distance or -1))
				end
				task.wait()
			end
			print("[EKO]", kind, "anchored", was, "dealt", dealt, "ragdolled", m:GetAttribute("Ragdolled"), "|", table.concat(rows, " | "))
		end)
	end
end
