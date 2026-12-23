-- server: the player's test body is finished off by a blow, `_G.KO` = "straight" | "heavy" | "upper" | "burn"
-- (nothing hit it), and how it falls is printed: how far over it goes, how low its middle comes to rest, and
-- when it is taken away. [KO]
local P = game.Players:GetPlayers()[1]
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") and x.PrimaryPart and x.PrimaryPart.Position.Y > 500 then m = x end end
local kind = _G.KO or "straight"
local h, r = m:FindFirstChildOfClass("Humanoid"), m.PrimaryPart
h.Health = 1
local from = r.CFrame.LookVector
local params = { Target = m, Attacker = kind ~= "burn" and P.Character or nil, AllowSourceless = true, BaseDamage = 500, Unblockable = true, IgnoreDefence = true, HitDirection = -from, Source = "Handler:Test", React = "Cross" }
if kind == "heavy" then params.Heavy, params.Knockback = true, 45
elseif kind == "upper" then params.Launch, params.Heavy = { Lift = 34, Push = 12, Spin = 5 }, true end
task.wait(_G.KO_WAIT or 3.5)
local y0 = r.Position.Y - 601
local dealt = game.ServerStorage.DevBridge:Invoke("CombatService", "ApplyDamage", params)
local t0, top, rows = os.clock(), 0, {}
local under
while m.Parent and os.clock() - t0 < 6 do
	local t = os.clock() - t0
	top = math.max(top, r.Position.Y - 601)
	if #rows < t / 0.3 then table.insert(rows, string.format("%.1f:%.1f/%d", t, r.Position.Y - 601, math.deg(math.acos(math.clamp(r.CFrame.UpVector.Y, -1, 1))))) end
	if t > 2.4 and not under and m.Parent then
		local low, at = 99, "?"
		for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 then
			local cf, s = p.CFrame, p.Size
			local y = cf.Position.Y - (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2 - 601
			if y < low then low, at = y, p.Name end
		end end
		local held = m:FindFirstChild("Core_Root", true)
		under = string.format("lowest %.2f %s, chest %.2f, speed %.1f", low, at, held and held.Position.Y - 601 or 0, r.AssemblyLinearVelocity.Magnitude)
	end
	task.wait()
end
-- (how far its lowest solid piece and its chest are off the floor as it lies: neither should hang)
print("[KO]", under or "", kind, "dealt", dealt, "ragdolled", m:GetAttribute("Ragdolled"), string.format("stood %.1f top %.1f gone after %.2f | t:height/tilt", y0, top, os.clock() - t0), table.concat(rows, " "))
