-- server: real play. Puts the player beside live Training enemies with the companion's own AI on, walks the
-- player about, and logs every 0.5 s for 40 s what the companion is doing: its action, whether it is down, its
-- health and the nearest enemy's. No clip is started by hand. [PF] (KEEP_AI=true)
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local CS = game:GetService("CollectionService")
local spot
for _, e in CS:GetTagged("Enemy") do
	if e:GetAttribute("EnemyType") == (_G.PF_KIND or "Scrapling") and e.PrimaryPart then spot = e.PrimaryPart.Position _G.PF_FOE = e break end
end
-- (all inside the training pit's cage: placed 18 studs apart they fought through its fence, and its blows fell short)
local mat = workspace:FindFirstChild("PitMat", true)
local pit = mat and _G.PF_ONE
if pit then spot = Vector3.new(mat.Position.X, spot.Y, mat.Position.Z) _G.PF_FOE:PivotTo(CFrame.new(spot + Vector3.new(0, 1, 0))) end
local char = P.Character
char:PivotTo(CFrame.new(spot + (pit and Vector3.new(0, 3, 10) or Vector3.new(0, 3, 16)), spot))
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
m:PivotTo(CFrame.new(spot + (pit and Vector3.new(6, 2, 6) or Vector3.new(6, 4, 18))))
-- (_G.PF_STRING: it throws that string every time)
pcall(function() B:Invoke("NightmareAIService", "DevForceString", P, _G.PF_STRING or nil, _G.PF_STRING and true or nil) end)
local seen, downs, kills, hits, last, alive = {}, 0, 0, 0, nil, {}
m:GetAttributeChangedSignal("ActionSeq"):Connect(function() local a = m:GetAttribute("ActionName") or "?" seen[a] = (seen[a] or 0) + 1 end)
m:GetAttributeChangedSignal("Ragdolled"):Connect(function() if m:GetAttribute("Ragdolled") then downs += 1 end end)
task.spawn(function()
	local t0, far, one = os.clock(), 0, nil
	local h = m:FindFirstChildOfClass("Humanoid")
	local list, thrown = _G.PF_STRINGS, 0 -- (or these strings in turn, _G.PF_EACH (8) seconds each)
	while os.clock() - t0 < (list and #list * (_G.PF_EACH or 8) or 40) and m.Parent do
		local t = os.clock() - t0
		if list and math.floor(t / (_G.PF_EACH or 8)) + 1 ~= thrown then
			thrown = math.floor(t / (_G.PF_EACH or 8)) + 1
			B:Invoke("NightmareAIService", "DevForceString", P, list[thrown], true)
		end
		if list then h.Health = h.MaxHealth end
		char.Humanoid:MoveTo(spot + Vector3.new(math.cos(t * 0.4) * (pit and 9 or 14), 0, math.sin(t * 0.4) * (pit and 9 or 14)))
		char.Humanoid.Health = char.Humanoid.MaxHealth
		if _G.PF_ONE then -- (one enemy at a time, that doesn't die: every blow is meant for it)
			if not one or not one.Parent or not one.PrimaryPart then
				one = nil
				local near = math.huge
				for _, e in CS:GetTagged("Enemy") do
					local d = e.PrimaryPart and e:GetAttribute("EnemyType") == (_G.PF_KIND or "Scrapling") and (e.PrimaryPart.Position - spot).Magnitude or math.huge
					if d < near then one, near = e, d end
				end
			end
			for _, e in CS:GetTagged("Enemy") do
				if e ~= one and e.PrimaryPart and (e.PrimaryPart.Position - spot).Magnitude < 120 then e:Destroy() end
			end
			local eh = one and one:FindFirstChildOfClass("Humanoid")
			if eh then eh.MaxHealth = 1e6 eh.Health = 1e6 alive[one] = 1e6 end
		end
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
