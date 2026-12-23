-- server: real play. Puts the player beside live Training enemies with the companion's own AI on, walks the
-- player about, and logs every 0.5 s for 40 s what the companion is doing: its action, whether it is down, its
-- health and the nearest enemy's. No clip is started by hand. [PF] (KEEP_AI=true)
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local CS = game:GetService("CollectionService")
local spot
for _, e in CS:GetTagged("Enemy") do
	if e:GetAttribute("EnemyType") == (_G.PF_KIND or "Scrapling") and e.PrimaryPart then spot = e.PrimaryPart.Position break end
end
local char = P.Character
char:PivotTo(CFrame.new(spot + Vector3.new(0, 3, 16), spot))
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
m:PivotTo(CFrame.new(spot + Vector3.new(6, 4, 18)))
local seen, downs, kills, hits, last, alive = {}, 0, 0, 0, nil, {}
m:GetAttributeChangedSignal("ActionSeq"):Connect(function() local a = m:GetAttribute("ActionName") or "?" seen[a] = (seen[a] or 0) + 1 end)
m:GetAttributeChangedSignal("Ragdolled"):Connect(function() if m:GetAttribute("Ragdolled") then downs += 1 end end)
task.spawn(function()
	local t0, far = os.clock(), 0
	local h = m:FindFirstChildOfClass("Humanoid")
	while os.clock() - t0 < 40 and m.Parent do
		local t = os.clock() - t0
		char.Humanoid:MoveTo(spot + Vector3.new(math.cos(t * 0.4) * 14, 0, math.sin(t * 0.4) * 14))
		char.Humanoid.Health = char.Humanoid.MaxHealth
		for _, e in CS:GetTagged("Enemy") do
			local eh = e:FindFirstChildOfClass("Humanoid")
			if eh and alive[e] and eh.Health < alive[e] then hits += 1 if eh.Health <= 0 then kills += 1 end end
			if eh then alive[e] = eh.Health end
		end
		if m.PrimaryPart then far = math.max(far, (m.PrimaryPart.Position - char:GetPivot().Position).Magnitude) end
		task.wait(0.25)
	end
	local o = {} for a, n in seen do table.insert(o, a .. "x" .. n) end table.sort(o)
	print("[PF] actions:", table.concat(o, " "))
	print("[PF] enemy hurt", hits, "beaten", kills, "| companion floored", downs, "health", math.floor(h.Health), "/", h.MaxHealth, "| furthest from me", math.floor(far))
end)
print("[PF] start", spot)
