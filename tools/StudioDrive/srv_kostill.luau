-- server: finishes the player's test body off (`_G.KO_LABEL` names the run) and prints how still it lies: every
-- 0.4 s its middle's speed and the piece that moves fastest. [KOS]
local P = game.Players:GetPlayers()[1]
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") and x.PrimaryPart and x.PrimaryPart.Position.Y > 500 then m = x end end
local h, r = m:FindFirstChildOfClass("Humanoid"), m.PrimaryPart
h.Health = 1
local groups = {}
for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 then groups[p.CollisionGroup] = (groups[p.CollisionGroup] or 0) + 1 end end
local g = "" for k, n in groups do g ..= k .. "x" .. n .. " " end
game.ServerStorage.DevBridge:Invoke("CombatService", "ApplyDamage", { Target = m, Attacker = P.Character, AllowSourceless = true, BaseDamage = 500, Unblockable = true, IgnoreDefence = true, HitDirection = -r.CFrame.LookVector, Source = "Handler:Test", React = "Cross", Heavy = true, Knockback = 30 })
local t0, rows = os.clock(), {}
while m.Parent and os.clock() - t0 < 2.7 do
	if os.clock() - t0 >= (#rows + 1) * 0.4 then
		local top, name, anchored = 0, "-", 0
		for _, p in m:GetDescendants() do if p:IsA("BasePart") then
			if p.Anchored then anchored += 1 end
			if p.AssemblyLinearVelocity.Magnitude > top then top, name = p.AssemblyLinearVelocity.Magnitude, p.Name end
		end end
		table.insert(rows, string.format("%.1f:%.1f %s %.0f%s", os.clock() - t0, r.AssemblyLinearVelocity.Magnitude, name, top, anchored > 5 and " HELD" or ""))
	end
	task.wait()
end
print("[KOS]", _G.KO_LABEL, g, "|", table.concat(rows, " | "))
