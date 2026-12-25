-- server: with srv_fight running: each time a boss strikes at a place (DamageCircle / DamageBox / DamageBoxes), where the
-- player stood against it (inside or how far out) and whether their health went down. Prints [WHY]
local P = game.Players:GetPlayers()[1]
local boss = _G.FIGHT_BOSS
local hum = P.Character:FindFirstChildOfClass("Humanoid")
local n = 0
hum.HealthChanged:Connect(function() n += 1 end)
local last = 0
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("BasePart") and (d.Name:find("Telegraph") or d.Name:find("Circle") or d.Name:find("Box")) then
		print(string.format("[WHY] shown %s size %.0f %.0f %.0f, player %.1f from it, boss %.1f from player, in %s", d.Name, d.Size.X, d.Size.Y, d.Size.Z, ((d.Position - P.Character.PrimaryPart.Position) * Vector3.new(1, 0, 1)).Magnitude, ((boss.PrimaryPart.Position - P.Character.PrimaryPart.Position) * Vector3.new(1, 0, 1)).Magnitude, tostring(boss:GetAttribute("ActionName"))))
	end
end)
