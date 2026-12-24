-- server: the companion, its brain held off, casts its own Bite (_G.BC_ID: another ability it has) at a Scrapling
-- _G.BC_GAP studs off (7), six times. With cli_strikegap.luau: does it touch? [BC]
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
local id = _G.BC_ID or "Bite"
local slot = m:GetAttribute("Ability1Id") == id and 1 or m:GetAttribute("Ability2Id") == id and 2
print("[BC]", id, "slot", slot, "of", m:GetAttribute("Ability1Id"), m:GetAttribute("Ability2Id"))
if not slot then return end
local e, near = nil, math.huge
for _, x in game:GetService("CollectionService"):GetTagged("Enemy") do
	local d = x.PrimaryPart and x:GetAttribute("EnemyType") == "Scrapling" and (x.PrimaryPart.Position - m.PrimaryPart.Position).Magnitude or math.huge
	if d < near then e, near = x, d end
end
local spot = e.PrimaryPart.Position
P.Character:PivotTo(CFrame.new(spot + Vector3.new(0, 3, 24), spot))
B:Invoke("AbilityService", "DevHoldBrain", P, true)
task.spawn(function()
	local h = e:FindFirstChildOfClass("Humanoid")
	for i = 1, _G.BC_TIMES or 6 do
		if not e.Parent then print("[BC] the enemy is gone") break end
		h.MaxHealth = 1e6 h.Health = 1e6
		e:PivotTo(CFrame.new(spot))
		m:PivotTo(CFrame.lookAt(spot + Vector3.new(0, m.PrimaryPart.Position.Y - m.PrimaryPart.Position.Y + 1, _G.BC_GAP or 7), spot + Vector3.new(0, 1, 0)))
		task.wait(0.5)
		local h0, t0, held = h.Health, os.clock(), 0
		B:Invoke("AbilityService", "DevCast", P, slot, e)
		local furthest = 0
		while os.clock() - t0 < 2.6 do
			local t = os.clock() - t0
			if t > 0.45 and t < 1.6 then furthest = math.max(furthest, ((e.PrimaryPart.Position - m.PrimaryPart.Position) * Vector3.new(1, 0, 1)).Magnitude) end
			task.wait()
		end
		print(string.format("[BC] %d: hurt %d, furthest apart while clamped %.1f", i, h0 - h.Health, furthest))
		task.wait(1)
	end
	B:Invoke("AbilityService", "DevHoldBrain", P, false)
	print("[BC] done")
end)
