-- server: an Underground champion fight (started if there isn't one), then one HEAVY THROW a time:
-- (_G.UG_SEQ = "TLLH": the ABYSSAL SLAM instead; _G.UG_PARTS builds the fighter for it before the fight)
-- _G.UG_CASES = { "hit", "guard", "slip", "bot" ("bot": the champion throws it at the player), "parry" (the champion
-- throws it, the player's guard comes up inside the parry window round the catch), "jabparry" (the same press against a
-- plain jab: is the parry itself working?) }. [UT]
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local function call(s, f, ...) return B:Invoke(s, f, ...) end
task.spawn(function()
	local mine = call("NightmareSpawnService", "GetNightmare", P)
	if not (mine and mine:GetAttribute("UGFighter")) then
		if _G.UG_PARTS then call("NightmareSpawnService", "DevSpawn", P, { Name = "Grabber", Parts = _G.UG_PARTS }) task.wait(2) end
		local r = call("UGChallengeService", "Fight", P, _G.UG_INDEX or 1)
		print("[UT] fight", r.Ok, r.Error)
		task.wait(9)
		mine = call("NightmareSpawnService", "GetNightmare", P)
		_G.UT_MID = nil
	end
	local bot
	for _, x in workspace:GetDescendants() do if x:IsA("Model") and x ~= mine and x:GetAttribute("DuelId") == mine:GetAttribute("DuelId") and x:FindFirstChild("HumanoidRootPart") and not game.Players:GetPlayerFromCharacter(x) then bot = x end end
	_G.UT_MID = _G.UT_MID or (mine.PrimaryPart.Position + bot.PrimaryPart.Position) / 2
	for _, case in _G.UG_CASES or { "hit" } do
		for _, x in { mine, bot } do local h = x:FindFirstChildOfClass("Humanoid"); h.Health = h.MaxHealth end
		for _ = 1, 40 do if not mine:GetAttribute("Ragdolled") and not bot:GetAttribute("Ragdolled") and not mine:GetAttribute("Gripped") and not bot:GetAttribute("Gripped") then break end task.wait(0.1) end
		task.wait(1.5)
		local by, on = mine, bot
		if case == "bot" or case:find("parry") then by, on = bot, mine; bot:SetAttribute("Ability1Id", "Bite") end
		if _G.UG_SEQ == "TLLH" then by:SetAttribute("Ability1Id", "TentacleLash") end -- (its string needs that ability equipped)
		local a, b = by.PrimaryPart, on.PrimaryPart
		-- (too winded to attack, not to slip: a champion mid-strike can't slip, and its blows stop a grab)
		call("UndergroundFightService", "DevState", bot, 20)
		call("PossessionService", "AllowBurst", mine, 2)
		by:PivotTo(CFrame.lookAt(Vector3.new(_G.UT_MID.X, a.Position.Y, _G.UT_MID.Z), Vector3.new(b.Position.X, a.Position.Y, b.Position.Z + 0.01)))
		task.wait(0.4)
		on:PivotTo(CFrame.lookAt(a.Position + a.CFrame.LookVector * 5.5, a.Position))
		task.wait(0.15)
		local h = on:FindFirstChildOfClass("Humanoid"); local h0 = h.Health; local s0 = call("UndergroundFightService", "StateOf", on); local d0 = s0 and s0.Downs
		local owner = not b.Anchored and b:GetNetworkOwner()
		local threw = call("UndergroundFightService", "DevThrow", by == mine and P or bot, case == "jabparry" and "L" or _G.UG_SEQ or "SLLH")
		if case:find("parry") then task.wait(case == "parry" and 0.17 or 0.08) call("UndergroundFightService", "Guard", P, true, false) end
		if case == "guard" then call("BlockService", "Press", on, 0) end
		if case == "slip" then task.wait(0.12); call("UndergroundFightService", "Dodge", on == mine and P or bot, "Back") end
		local t0, gripped, freed, down, top = os.clock(), nil, nil, false, 0
		local y0 = b.Position.Y
		while os.clock() - t0 < 2.6 do
			local g = on:GetAttribute("Gripped")
			if g and not gripped then gripped = os.clock() - t0 elseif gripped and not g and not freed then freed = os.clock() - t0 end
			if on:GetAttribute("Ragdolled") then down = true end
			if case:find("parry") and (call("UndergroundFightService", "DevState", mine) or {}).Counter then _G.UT_PARRIED = true end
			top = math.max(top, b.Position.Y - y0)
			task.wait()
		end
		if case:find("parry") then print("[UT]", case, "the player has a counter from a parry:", (call("UndergroundFightService", "DevState", mine) or {}).Counter or _G.UT_PARRIED == true) call("UndergroundFightService", "Guard", P, false) end
		_G.UT_PARRIED = nil
		local after = not b.Anchored and b:GetNetworkOwner()
		print("[UT]", case, "threw", threw, "gripped", gripped and string.format("%.2f", gripped), "freed", freed and string.format("%.2f", freed), "damage", math.floor(h0 - h.Health), "lift", string.format("%.1f", top), "down", down, "counted", d0, "->", (call("UndergroundFightService", "StateOf", on) or {}).Downs, "owner", tostring(owner), "->", tostring(after), "anchored", b.Anchored, "group", b.CollisionGroup, "grip left", by:FindFirstChild("Grip") ~= nil)
	end
	print("[UT] done")
end)
