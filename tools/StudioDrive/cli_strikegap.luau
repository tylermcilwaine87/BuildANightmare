-- client: for 40 s of a real fight (srv_playfight.luau): at every aimed blow (not burns, nor what others do) landed on an enemy beside the player's Nightmare, how near
-- the nearest of its hands, feet, head or tail came to that enemy's body in the 0.12 s either side, and how far off the
-- server's place it was being drawn then. [GAP]
local P, RS = game.Players.LocalPlayer, game:GetService("RunService")
local function mine() for _, x in game:GetService("CollectionService"):GetTagged("Nightmare") do if x:GetAttribute("OwnerUserId") == P.UserId and x.PrimaryPart then return x end end end
-- (_G.GAP_BY = "champion": the champion's blows on it instead)
local m = mine()
if _G.GAP_BY == "champion" then for _, x in workspace:GetDescendants() do if x:IsA("Model") and x.Name:find("^Champion_") and x.PrimaryPart then m = x end end end
local core, base for _, j in m:GetDescendants() do if j:IsA("Motor6D") and j.Name == "Joint_Core" then core, base = j, j.C0 end end
local limbs = {}
for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 1 then table.insert(limbs, p) end end
local function nearest(part, point)
	local a, h = part.CFrame:PointToObjectSpace(point), part.Size / 2
	return part.CFrame:PointToWorldSpace(Vector3.new(math.clamp(a.X, -h.X, h.X), math.clamp(a.Y, -h.Y, h.Y), math.clamp(a.Z, -h.Z, h.Z)))
end
local function gapTo(e)
	local best, who = 99, "?"
	for _, t in e:GetDescendants() do if t:IsA("BasePart") and t.Transparency < 1 and t.Name ~= "HumanoidRootPart" then
		for _, p in limbs do
			-- (from one box to the other and back till it settles on their nearest points: once, from the middle, read a tilted
			-- skull that touches as half a stud off)
			local at, d = p.Position, 0
			for _ = 1, 12 do
				local on = nearest(t, at)
				local back = nearest(p, on)
				d = (on - back).Magnitude
				if d < 0.01 or (back - at).Magnitude < 0.005 then break end
				at = back
			end
			if d < best then best, who = d, p.Name end
		end
	end end
	return best, who
end
local open, gaps, offs, most = {}, {}, {}, 0
-- (when, into the action, it landed)
local acted = os.clock()
m:GetAttributeChangedSignal("ActionSeq"):Connect(function() acted = os.clock() end)
local remote = require(game.ReplicatedStorage.Shared.Net).Get("CombatFeedback")
local hurt, byAct = 0, {}
-- which blow of its string this is, by when it landed (a wide shockwave isn't one: nothing has to touch)
local moves, counted = {}, {}
for _, def in require(game.ReplicatedStorage.Shared.Config).Nightmare.Moveset do moves[def.Action] = def.Hits end
for _, kind in require(game.ReplicatedStorage.Shared.Config).Underground.Fight.Moves do
	for _, def in kind do moves[def.Action] = moves[def.Action] or def.Hits end -- (the ring's)
end
local function blowOf(action, into)
	local best, off = nil, 0.16
	for _, hit in moves[action] or {} do
		if math.abs(into - hit[1]) < off then best, off = hit, math.abs(into - hit[1]) end
	end
	return best and not (type(best[6]) == "table" and best[6].Radius) and best[1] or nil
end
local c1 = remote.OnClientEvent:Connect(function(kind, d)
	-- (a tick of poison or fire just before a blow was counted as the blow, and the blow itself then left out as counted)
	if type(d) == "table" and type(d.Source) == "string" and d.Source:sub(1, 7) == "Status:" then return end
	if kind == "Damage" and type(d) == "table" and d.Target == m then hurt = os.clock() end
	if kind == "Damage" and type(d) == "table" and (d.React or blowOf(m:GetAttribute("ActionName"), os.clock() - acted)) and d.Target and d.Target ~= m and d.Target ~= P.Character and d.Target.PrimaryPart and m.PrimaryPart and (d.Target.PrimaryPart.Position - m.PrimaryPart.Position).Magnitude < 14 then
		-- (each blow once: poison or fire hurting at the same moment isn't another)
		local action, into = m:GetAttribute("ActionName"), os.clock() - acted
		local which = acted .. "@" .. tostring(blowOf(action, into) or into)
		if counted[which] then return end
		counted[which] = true
		table.insert(open, { E = d.Target, At = os.clock(), Best = 99, Who = "?", Act = m:GetAttribute("ActionName"), React = d.React, Into = os.clock() - acted, Hurt = os.clock() - hurt, Apart = (d.Target.PrimaryPart.Position - m.PrimaryPart.Position).Magnitude, Front = m.PrimaryPart.CFrame:PointToObjectSpace(d.Target.PrimaryPart.Position) })
	end
end)
local t0 = os.clock()
RS:BindToRenderStep("StrikeGap", Enum.RenderPriority.Last.Value + 60, function()
	local off = (core.C0.Position - base.Position).Magnitude
	most = math.max(most, off)
	for i = #open, 1, -1 do
		local o = open[i]
		if o.E.Parent then local g, who = gapTo(o.E) if g < o.Best then o.Best, o.Who, o.Off = g, who, off end end
		if os.clock() - o.At > 0.12 or not o.E.Parent then
			table.remove(open, i)
			if o.Best < 99 then
				local key = string.format("%s@%.2f", tostring(o.Act), blowOf(o.Act, o.Into) or o.Into)
				local a = byAct[key] or { 0, 0 } byAct[key] = a
				a[1] += 1 if o.Best < 0.3 then a[2] += 1 end
				table.insert(gaps, o.Best) table.insert(offs, o.Off) if o.Best > 0.6 then print(string.format("[GAP] %s@%.2f %s missed %s by %.2f (%s), drawn %.2f off, roots %.1f apart, %.0f deg off its front, hit itself %.2f s before", tostring(o.Act), o.Into, tostring(o.React), o.E.Name, o.Best, o.Who, o.Off, o.Apart, math.deg(math.atan2(math.abs(o.Front.X), -o.Front.Z)), o.Hurt)) end end
		end
	end
	if os.clock() - t0 > (_G.GAP_FOR or 40) then
		RS:UnbindFromRenderStep("StrikeGap") c1:Disconnect()
		table.sort(gaps) table.sort(offs)
		local n, touch, rows = #gaps, 0, {}
		for k, a in byAct do table.insert(rows, string.format("%s %d/%d", k, a[2], a[1])) end table.sort(rows)
		print("[GAP] touching, by blow:", table.concat(rows, ", "))
		for _, g in gaps do if g < 0.3 then touch += 1 end end
		print(string.format("[GAP] %d blows, %d touching (under 0.3), middle %.2f, nine in ten under %.2f, worst %.2f | drawn off the server's place at a blow: middle %.2f, nine in ten %.2f; most ever %.2f", n, touch, gaps[math.ceil(n / 2)] or -1, gaps[math.ceil(n * 0.9)] or -1, gaps[n] or -1, offs[math.ceil(n / 2)] or -1, offs[math.ceil(n * 0.9)] or -1, most))
	end
end)
