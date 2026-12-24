-- client: plays each of _G.CLIPS on _G.BODY and prints how near the floor (601) its lowest arm piece came round the hit
-- (0.15 s before to 0.35 after), how far nose down the body was then, and the deepest any leg piece went. [ARM]
local P = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.NightmarePoses)
local m = workspace:FindFirstChild(_G.BODY, true)
local mot, arms, legs = {}, {}, {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local function low(p)
	local c, s = p.CFrame, p.Size
	local x, y, z = c.RightVector.Y * s.X, c.UpVector.Y * s.Y, c.LookVector.Y * s.Z
	local box, round = math.abs(x) + math.abs(y) + math.abs(z), math.sqrt(x * x + y * y + z * z)
	return c.Position.Y - (p:IsA("MeshPart") and (box + round) / 4 or box / 2) - 601
end
for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 then
	if p.Name:find("Arm") then table.insert(arms, p) elseif p.Name:find("^Legs") then table.insert(legs, p) end
end end
local tag = _G.ARM_TAG or ""
task.spawn(function()
	print("[ARM]", tag, #arms, "arm pieces", #legs, "leg pieces")
	for _, n in _G.CLIPS do
		local d = (P[m:GetAttribute("Archetype") or "Biped"] or {})[n] or P.Common[n]
		if not d then print("[ARM]", tag, n, "no such clip") continue end
		local hit = d.Duration * 0.45
		for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
		m:SetAttribute("ActionName", n) m:SetAttribute("ActionWindup", hit) m:SetAttribute("ActionDuration", d.Duration)
		m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		local t0, a, lean, l = os.clock(), math.huge, 0, math.huge
		while os.clock() - t0 < d.Duration + 0.3 do
			game:GetService("RunService").RenderStepped:Wait()
			local t = os.clock() - t0
			for _, p in legs do l = math.min(l, low(p)) end
			if t > hit - 0.15 and t < hit + 0.35 then
				for _, p in arms do a = math.min(a, low(p)) end
				lean = math.min(lean, math.deg(math.asin(mot.Joint_Core.Part1.CFrame.LookVector.Y)))
			end
		end
		print(string.format("[ARM] %s %s arm %.2f lean %.0f leg %.2f", tag, n, a, lean, l))
	end
	print("[ARM] done", tag)
end)
