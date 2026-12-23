-- server: in the Underground fight that is on (ugthrow.sh starts one), finishes a fighter off (_G.UGKO_WHO = "bot" |
-- "mine"; _G.UGKO_BURN: by no blow at all) and prints how it lies (speed of its middle, its fastest piece, tilt) and whether both stand again for
-- the next round. [UGKO]
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
task.spawn(function()
	local mine = B:Invoke("NightmareSpawnService", "GetNightmare", P)
	local bot
	for _, x in workspace:GetDescendants() do if x:IsA("Model") and x ~= mine and x:GetAttribute("DuelId") == mine:GetAttribute("DuelId") and x:FindFirstChild("HumanoidRootPart") and not game.Players:GetPlayerFromCharacter(x) then bot = x end end
	local on, by = bot, mine
	if _G.UGKO_WHO == "mine" then on, by = mine, bot end
	local r = on.PrimaryPart
	task.wait(_G.UGKO_WAIT or 0) -- (so a film can start before the blow)
	-- (in the middle of the ring, face to face, when the ring can be told from its floor)
	local ring = workspace:Raycast(r.Position, Vector3.new(0, -30, 0), (function() local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude; p.FilterDescendantsInstances = { mine, bot }; return p end)())
	if ring and _G.UGKO_MID ~= false then
		local c = ring.Instance.Position
		local a, b = by.PrimaryPart, r
		B:Invoke("PossessionService", "AllowBurst", mine, 3)
		for _, x in { a, b } do x:SetNetworkOwner(nil) end -- (a driven body goes where its client says: taken from it for the move)
		task.wait(0.1)
		by:PivotTo(CFrame.lookAt(Vector3.new(c.X - 2.5, a.Position.Y, c.Z), Vector3.new(c.X + 2.5, a.Position.Y, c.Z)))
		on:PivotTo(CFrame.lookAt(Vector3.new(c.X + 2.5, b.Position.Y, c.Z), Vector3.new(c.X - 2.5, b.Position.Y, c.Z)))
		mine:SetAttribute("TestMove", mine.PrimaryPart.CFrame) -- (its driver's client makes the move too: ugkofilm.sh listens)
		print("[UGKO] ring", ring.Instance.Name, ring.Instance.Size)
		task.wait(0.05)
		mine.PrimaryPart:SetNetworkOwner(P)
		task.wait(0.5)
	end
	local driven = tostring(on:GetAttribute("PossessedBy"))
	local h = on:FindFirstChildOfClass("Humanoid")
	h.Health = 1
	local dir = (r.Position - by.PrimaryPart.Position) * Vector3.new(1, 0, 1)
	local dealt = B:Invoke("CombatService", "ApplyDamage", { Target = on, Attacker = _G.UGKO_BURN ~= true and by or nil, AllowSourceless = _G.UGKO_BURN or nil, BaseDamage = 500, Unblockable = true, IgnoreDefence = true, HitDirection = dir.Unit, Source = "Handler:Test", React = "Cross", Heavy = true, Knockback = 30 })
	local t0, rows, y0 = os.clock(), {}, r.Position.Y
	task.delay(0.3, function()
		local anchored = 0
		for _, p in on:GetDescendants() do if p:IsA("BasePart") and p.Anchored then anchored += 1 end end
		print("[UGKO] at 0.3:", on.Name, "UGFighter", on:GetAttribute("UGFighter"), "UGKO", on:GetAttribute("UGKO"), "Ragdolled", on:GetAttribute("Ragdolled"), "health", h.Health, "anchored", anchored, "platform", h.PlatformStand, "shield", on:FindFirstChildOfClass("ForceField") ~= nil, "gripped", on:GetAttribute("Gripped"), "service", B:Invoke("RagdollService", "IsRagdolled", on))
	end)
	-- (and what the one still standing does with its win)
	task.spawn(function()
		local wr, wh, w0, won = by.PrimaryPart, by:FindFirstChildOfClass("Humanoid"), by.PrimaryPart.Position, {}
		while by.Parent and os.clock() - t0 < 5 do
			table.insert(won, string.format("%.1f:%s %.1f/%.0f gap%.1f%s", os.clock() - t0, tostring(by:GetAttribute("ActionName")), (wr.Position - w0).Magnitude, wh.WalkSpeed, ((wr.Position - r.Position) * Vector3.new(1, 0, 1)).Magnitude, wr.Anchored and " ANCHORED" or ""))
			task.wait(0.4)
		end
		print("[UGWIN]", table.concat(won, " | "))
	end)
	while on.Parent and os.clock() - t0 < 5 do
		if os.clock() - t0 >= (#rows < 15 and (#rows + 1) * 0.1 or 1.5 + (#rows - 14) * 0.5) then
			local top, name = 0, "-"
			for _, p in on:GetDescendants() do if p:IsA("BasePart") and p.AssemblyLinearVelocity.Magnitude > top then top, name = p.AssemblyLinearVelocity.Magnitude, p.Name end end
			table.insert(rows, string.format("%.1f%s:%.1f %s %.0f /%d y%.1f", os.clock() - t0, r.Anchored and "a" or r:GetNetworkOwner() and "C" or "S", r.AssemblyLinearVelocity.Magnitude, name, top, math.deg(math.acos(math.clamp(r.CFrame.UpVector.Y, -1, 1))), r.Position.Y - y0))
		end
		task.wait()
	end
	print("[UGKO]", _G.UGKO_WHO, "dealt", dealt, "driven by", driven, "gone at", string.format("%.1f", os.clock() - t0), on:GetAttribute("BodyParts"), "|", table.concat(rows, " | "))
	task.wait(6)
	mine = B:Invoke("NightmareSpawnService", "GetNightmare", P)
	print("[UGKO] after 11 s: mine", mine and mine.Parent ~= nil, mine and mine:GetAttribute("Ragdolled"), mine and mine:FindFirstChildOfClass("Humanoid").Health, "bot", bot.Parent ~= nil, bot:GetAttribute("Ragdolled"), bot.Parent and bot:FindFirstChildOfClass("Humanoid").Health)
end)
