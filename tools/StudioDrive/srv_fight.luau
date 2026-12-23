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
task.wait(1.5)
local r = bridge:Invoke("BossService", "StartEncounter", P, id, "Normal")
print("[FIGHT]", id, "start", r and r.Ok, r and r.Error)
if not r or not r.Ok then return end
task.spawn(function()
	local m
	repeat task.wait(0.1); for _, e in game:GetService("CollectionService"):GetTagged("Boss") do if e:GetAttribute("BossId") == id and e:IsDescendantOf(workspace) then m = e end end until m
	_G.FIGHT_BOSS = m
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
	local seen, i, t0 = 0, 1, os.clock()
	local seq = m:GetAttribute("ActionSeq") or 0
	while i <= #names and os.clock() - t0 < (_G.FIGHT_TIME or 75) and m.Parent do
		workspace:SetAttribute("ForceBossAttack", names[i])
		local c = P.Character and P.Character.PrimaryPart
		if c and not m:GetAttribute("Busy") and (os.clock() - began > 3 or began == 0) then
			local at = root.Position + root.CFrame.LookVector * Vector3.new(1, 0, 1) * (root.Size.Z / 2 + (_G.AT or 8))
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
