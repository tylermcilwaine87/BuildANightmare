-- client: plays _G.CLIPS { { name, windup, duration }, ... } ("Idle": just stands) on the test body and prints, for
-- each, how what trails from it moved (Chains): every link's furthest bend from straight, its biggest turn in
-- one frame, how far behind the joint it follows it peaks, and its lowest point over the floor (601). [CHAIN]
local P = game.Players.LocalPlayer
local m = _G.BODY and workspace:FindFirstChild(_G.BODY, true)
if not m then
	for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart; if not m or (r and r.Position.Y > 500) then m = x end end end
end
local links = {}
for _, d in m:GetDescendants() do if d:IsA("Motor6D") and d.Name:find("^Chain_") and d.Part1 then
	local hung = {}
	for _, p in m:GetDescendants() do if p:IsA("MeshPart") then for _, w in p:GetJoints() do if w.Part0 == d.Part1 or w.Part1 == d.Part1 then hung[p] = true end end end end
	table.insert(links, { m = d, hung = hung })
end end
table.sort(links, function(a, b) return a.m.Name < b.m.Name end)
print("[CHAIN] links", #links, m:GetAttribute("BodyParts"))
local function angle(a, b) local _, r = (a:Inverse() * b):ToAxisAngle() return math.deg(math.abs(r)) end
task.spawn(function()
	for _, c in _G.CLIPS do
		if c[1] ~= "Idle" then
			m:SetAttribute("ActionName", c[1]); m:SetAttribute("ActionWindup", c[2]); m:SetAttribute("ActionDuration", c[3])
			m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		end
		for _, l in links do l.top, l.step, l.at, l.low, l.last = 0, 0, 0, 99, l.m.Transform end
		local t0, frames = os.clock(), 0
		while os.clock() - t0 < c[3] + 0.3 do
			game:GetService("RunService").RenderStepped:Wait(); frames += 1
			for _, l in links do
				local t = l.m.Transform
				local a = angle(CFrame.identity, t)
				if a > l.top then l.top, l.at = a, os.clock() - t0 end
				l.step = math.max(l.step, angle(l.last, t)); l.last = t
				for p in l.hung do local cf, s = p.CFrame, p.Size
					l.low = math.min(l.low, cf.Position.Y - (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2 - 601)
				end
			end
		end
		local o = {}
		for _, l in links do table.insert(o, string.format("%s %.0f@%.2f/%.0f low %.1f", l.m.Name:sub(7):gsub("Arm", ""), l.top, l.at, l.step, l.low)) end
		print(string.format("[CHAIN] %-12s %dfps %s", c[1]:gsub("Ability_", ""), frames / (c[3] + 0.3), table.concat(o, ", ")))
	end
	print("[CHAIN] done")
end)
