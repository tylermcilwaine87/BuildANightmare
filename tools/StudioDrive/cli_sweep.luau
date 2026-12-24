-- client: plays every clip whose name matches one of _G.SWEEP (Lua patterns) on every Lab_ body at once
-- (clonelab.sh), and prints for each body and clip what went more than _G.SWEEP_LEAST (0.25) under the test
-- floor (601), its worst piece and when, and a jump of the middle over 0.8 in a frame. [SWEEP]
local P = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.NightmarePoses)
local RS = game:GetService("RunService")
local least = _G.SWEEP_LEAST or 0.25
local left = 0
local function low(p)
	if p:IsA("Part") and p.Shape == Enum.PartType.Ball then return p.Position.Y - p.Size.X / 2 - 601 end
	local c, s = p.CFrame, p.Size
	local x, y, z = c.RightVector.Y * s.X, c.UpVector.Y * s.Y, c.LookVector.Y * s.Z
	-- (a moulded piece: half way between the box round it and a rounded shape in it)
	local box, round = math.abs(x) + math.abs(y) + math.abs(z), math.sqrt(x * x + y * y + z * z)
	return c.Position.Y - (p:IsA("MeshPart") and (box + round) / 4 or box / 2) - 601
end
for _, m in workspace:GetDescendants() do
	if not (m:IsA("Model") and m.Name:find("^Lab_") and m.PrimaryPart) then continue end
	left += 1
	-- (further than that from the camera the game does not animate it, and every figure is of a frozen body)
	if (workspace.CurrentCamera.CFrame.Position - m.PrimaryPart.Position).Magnitude > 155 then print("[SWEEP]", m.Name, "TOO FAR FROM THE CAMERA: not animated") end
	task.spawn(function()
		local lib = P[m:GetAttribute("Archetype") or "Biped"] or {}
		local list = {}
		for _, t in { lib, P.Common } do for n, d in t do
			if type(d) == "table" and d.Duration and d.Keys and not list[n] and (t == lib or not lib[n]) then
				for _, pattern in _G.SWEEP do if n:find(pattern) then list[n] = d break end end
			end
		end end
		local names = {} for n in list do table.insert(names, n) end table.sort(names)
		-- (several copies of one body, clonelab COPIES: each takes its share of the clips)
		local copies = 0 for _, x in m.Parent:GetChildren() do if x.Name == m.Name then copies += 1 end end
		if copies > 1 then
			local mine = {} for i, n in names do if i % copies == (m:GetAttribute("LabCopy") or 1) - 1 then table.insert(mine, n) end end
			names = mine
		end
		local all, core = {}, m:FindFirstChild("Core_Root", true)
		for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 then table.insert(all, p) end end
		local bad = {}
		for _, n in names do
			local d = list[n]
			local hit = d.Duration * 0.45
			for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
			m:SetAttribute("ActionName", n) m:SetAttribute("ActionWindup", hit) m:SetAttribute("ActionDuration", d.Duration)
			m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
			local t0, deep, who, at, jump, last = os.clock(), 0, "", 0, 0, core.Position
			while os.clock() - t0 < d.Duration + 0.15 do
				RS.RenderStepped:Wait()
				jump = math.max(jump, (core.Position - last).Magnitude) last = core.Position
				for _, p in all do local y = low(p) if y < deep then deep, who, at = y, p.Name, os.clock() - t0 end end
			end
			if deep < -least or jump > (_G.SWEEP_JUMP or 0.8) then table.insert(bad, string.format("%s %s%.2f@%.2f%s", n, who, deep, at, jump > (_G.SWEEP_JUMP or 0.8) and string.format(" JUMP%.1f", jump) or "")) end
		end
		print("[SWEEP]", m.Name, #names, "clips,", #bad, "to look at")
		for i = 1, #bad, 5 do print("[SWEEP]", m.Name, "|", table.concat(bad, ", ", i, math.min(i + 4, #bad))) end
		left -= 1
		if left == 0 then print("[SWEEP] done") end
	end)
end
