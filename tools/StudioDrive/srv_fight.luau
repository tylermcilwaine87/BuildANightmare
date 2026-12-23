-- server: a REAL boss fight (BossService:StartEncounter) with _G.BOSS, made to use each of its attacks in turn
-- on the player, who stands _G.AT studs (12) in front of it and is healed. Prints, for each clip it plays: how
-- long after it began each hit landed, and the windup it was told to play to. Then kills it: _G.KILL_IN = an attack
-- to kill it _G.KILL_AFTER seconds into (default: standing), and says where the body lies. Prints [FIGHT]
local P = game.Players:GetPlayers()[1]
local id = _G.BOSS or "ScrapTitan"
local lab = workspace:FindFirstChild("LabBoss"); if lab then lab:Destroy() end
local bridge = game.ServerStorage.DevBridge
local module; for _, d in game.ServerScriptService:GetDescendants() do if d.Name == id and d:IsA("ModuleScript") then module = d end end
local names = _G.ATTACKS
if not names then names = {}; for n in require(module:Clone()).Attacks do table.insert(names, n) end table.sort(names) end
workspace:SetAttribute("ForceBossAttack", names[1])
bridge:Invoke("BossService", "Leave", P, false) -- (the victory screen of the last one)
-- (and a boss still up from a fight that was cut short: this one must not watch that)
for _, e in game:GetService("CollectionService"):GetTagged("Boss") do if e:IsDescendantOf(workspace) and not e:GetAttribute("Dormant") then e.Name = "OldBoss"; e:SetAttribute("BossId", nil) end end
task.wait(1.5)
local r = bridge:Invoke("BossService", "StartEncounter", P, id, "Normal")
print("[FIGHT]", id, "start", r and r.Ok, r and r.Error)
if not r or not r.Ok then return end
task.spawn(function()
	local m
	repeat task.wait(0.1); for _, e in game:GetService("CollectionService"):GetTagged("Boss") do if e:GetAttribute("BossId") == id and e:IsDescendantOf(workspace) and not e:GetAttribute("Defeated") and e:FindFirstChildOfClass("Humanoid").Health > 0 then m = e end end until m
	_G.FIGHT_BOSS = m; _G.FIGHT_PLATE = nil
	local bh, root = m:FindFirstChildOfClass("Humanoid"), m.PrimaryPart
	local hum = P.Character:FindFirstChildOfClass("Humanoid"); hum.MaxHealth = 1e5; hum.Health = 1e5
	local began, clip, hits = 0, nil, {}
	local function flush()
		if clip then print(string.format("[FIGHT] %-15s windup %.2f  hits at %s", clip, m:GetAttribute("LastW") or 0, #hits > 0 and table.concat(hits, " ") or "-")) end
		hits = {}
	end
	m:GetAttributeChangedSignal("ActionSeq"):Connect(function()
		task.defer(function() flush(); began = os.clock(); clip = m:GetAttribute("ActionName"); m:SetAttribute("LastW", m:GetAttribute("ActionWindup")) end)
	end)
	local last = hum.Health
	hum.HealthChanged:Connect(function(h)
		if h < last - 0.5 then table.insert(hits, string.format("%.2f(-%d)", os.clock() - began, last - h)) end
		last = h
	end)
	-- (and on their Nightmare, N: the boss goes for either, and a clip that "missed" the player was often aimed at it)
	local mine = bridge:Invoke("NightmareSpawnService", "GetNightmare", P)
	local nh = mine and mine:FindFirstChildOfClass("Humanoid")
	if mine and _G.STILL then -- (held where it stands: a miss is then the attack's, not a step out of its way)
		task.spawn(function() while m.Parent and task.wait(0.05) do mine.PrimaryPart.Anchored = true end end)
	end
	if nh then
		nh.MaxHealth = 1e5; nh.Health = 1e5
		local was = nh.Health
		nh.HealthChanged:Connect(function(h)
			if h < was - 0.5 then table.insert(hits, string.format("N%.2f(-%d)", os.clock() - began, was - h)) end
			was = h
		end)
	end
	local seen, i, t0 = 0, 1, os.clock()
	local seq = m:GetAttribute("ActionSeq") or 0
	while i <= #names and os.clock() - t0 < (_G.FIGHT_TIME or 75) and m.Parent do
		workspace:SetAttribute("ForceBossAttack", names[i])
		local c = P.Character and P.Character.PrimaryPart
		if c and not m:GetAttribute("Busy") and (os.clock() - began > 3 or began == 0) then
			local at = root.Position + root.CFrame.LookVector * Vector3.new(1, 0, 1) * (root.Size.Z / 2 + (_G.AT or 8))
			-- (never outside the walls: put in front of a boss that faced one, the player stood 10 studs past it)
			local plate = _G.FIGHT_PLATE
			if not plate then
				for _, d in workspace:GetDescendants() do
					if d.Name == "FloorCatcher" and (not plate or (d.Position - root.Position).Magnitude < (plate.Position - root.Position).Magnitude) then plate = d end
				end
				_G.FIGHT_PLATE = plate
			end
			local arena = plate.Position
			local out = (at - arena) * Vector3.new(1, 0, 1)
			local limit = math.max(plate.Size.X, plate.Size.Z) / 2 - 12 + (_G.PIN or -6) -- (the arena's Radius; the wall is 3 past it)
			if out.Magnitude > limit or _G.PIN then at = arena + (out.Magnitude > 0.1 and out.Unit or Vector3.zAxis) * limit end
			P.Character:PivotTo(CFrame.new(at.X, c.Position.Y, at.Z)); hum.Health = 1e5; last = 1e5
		end
		local s = m:GetAttribute("ActionSeq") or 0
		if s ~= seq then seq = s; seen = os.clock() end
		if seen > 0 and os.clock() - seen > 2.6 then i += 1; seen = 0 end
		task.wait(0.1)
	end
	flush(); clip = nil
	if _G.KILL_IN then
		workspace:SetAttribute("ForceBossAttack", _G.KILL_IN)
		local s = m:GetAttribute("ActionSeq"); local t = os.clock()
		repeat task.wait() until m:GetAttribute("ActionSeq") ~= s or os.clock() - t > 9
		if _G.KILL_AIR then -- (only once it is off the floor)
			local low = root.Position.Y; t = os.clock()
			repeat task.wait(); low = math.min(low, root.Position.Y) until root.Position.Y > low + 2.5 or os.clock() - t > 9
		else
			task.wait(_G.KILL_AFTER or 0.7)
		end
	end
	local rp = RaycastParams.new(); rp.FilterDescendantsInstances = { m, P.Character, workspace:FindFirstChild("Nightmares") }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), rp)
	local floor = hit and hit.Position.Y or 0
	local y0, doing = root.Position.Y - floor, m:GetAttribute("ActionName")
	bh.Health = 0
	workspace:SetAttribute("ForceBossAttack", nil)
	task.wait(2.5)
	print(string.format("[FIGHT] killed in %s at height %.2f, lies at %.2f, stands at %.2f above the floor; anchored %s", doing, y0, root.Position.Y - floor, bh.HipHeight + root.Size.Y / 2, tostring(root.Anchored)))
end)
