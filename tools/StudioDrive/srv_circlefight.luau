-- server: a real fight with _G.BOSS for _G.FIGHT_TIME s (28), its own choice of attacks, the player running round it
-- (cli_circlerun.luau): attacks, hits, how far off its front the target was as each began,
-- its quickest turn. _G.ENRAGE: at 40% health from the start (Overdrive). [CIRCLE]
local P = game.Players:GetPlayers()[1]
local id, T = _G.BOSS or "ScrapTitan", _G.FIGHT_TIME or 28
local bridge = game.ServerStorage.DevBridge
workspace:SetAttribute("ForceBossAttack", nil)
bridge:Invoke("BossService", "Leave", P, false)
local CS = game:GetService("CollectionService")
for _, e in CS:GetTagged("Boss") do if e:IsDescendantOf(workspace) and not e:GetAttribute("Dormant") then e.Name = "OldBoss"; e:SetAttribute("BossId", nil) end end
task.wait(1.5)
local r = bridge:Invoke("BossService", "StartEncounter", P, id, "Normal")
if not r or not r.Ok then print("[CIRCLE] no fight", r and r.Error) print("[CIRCLE] done") return end
task.spawn(function()
	local m, t0 = nil, os.clock()
	repeat task.wait(0.1); for _, e in CS:GetTagged("Boss") do if e:GetAttribute("BossId") == id and e:IsDescendantOf(workspace) and not e:GetAttribute("Defeated") then m = e end end until m or os.clock() - t0 > 10
	if not m then print("[CIRCLE] no boss") print("[CIRCLE] done") return end
	workspace:SetAttribute("CircleBoss", id)
	local root, hum = m.PrimaryPart, P.Character:FindFirstChildOfClass("Humanoid")
	hum.MaxHealth = 1e6; hum.Health = 1e6
	local mine = bridge:Invoke("NightmareSpawnService", "GetNightmare", P)
	local nh = mine and mine:FindFirstChildOfClass("Humanoid")
	if nh then nh.MaxHealth = 1e6; nh.Health = 1e6 end
	local bh = m:FindFirstChildOfClass("Humanoid")
	bh.Health = bh.MaxHealth * (_G.ENRAGE and 0.4 or 1)
	local hits, nhits, last, nlast = 0, 0, hum.Health, nh and nh.Health
	hum.HealthChanged:Connect(function(h) if h < last - 0.5 then hits += 1 end last = h end)
	if nh then nh.HealthChanged:Connect(function(h) if h < nlast - 0.5 then nhits += 1 end nlast = h end) end
	local acts, offs, quick, lastYaw = {}, {}, 0, nil
	m:GetAttributeChangedSignal("ActionSeq"):Connect(function()
		task.defer(function()
			table.insert(acts, tostring(m:GetAttribute("ActionName")))
			local best = 180
			for _, who in { P.Character, mine } do
				local at = who and who.PrimaryPart and root.CFrame:PointToObjectSpace(who.PrimaryPart.Position)
				if at then best = math.min(best, math.abs(math.deg(math.atan2(at.X, -at.Z)))) end
			end
			table.insert(offs, best)
		end)
	end)
	t0 = os.clock()
	while os.clock() - t0 < T and m.Parent do
		local dt = game:GetService("RunService").Heartbeat:Wait()
		local l = root.CFrame.LookVector
		local yaw = math.atan2(-l.X, -l.Z)
		if lastYaw and dt < 0.05 then quick = math.max(quick, math.deg(math.abs((yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi)) / dt) end
		lastYaw = yaw
	end
	workspace:SetAttribute("CircleBoss", nil)
	table.sort(offs)
	print(string.format("[CIRCLE] %s%s: %d attacks in %.0f s, %d hits on the player, %d on the Nightmare | target off its front as it began: middle %.0f most %.0f deg | quickest turn %.0f deg/s", id, _G.ENRAGE and " (enraged)" or "", #acts, os.clock() - t0, hits, nhits, offs[math.ceil(#offs / 2)] or -1, offs[#offs] or -1, quick))
	print("[CIRCLE] " .. table.concat(acts, " "))
	bridge:Invoke("BossService", "Leave", P, false)
	print("[CIRCLE] done")
end)
