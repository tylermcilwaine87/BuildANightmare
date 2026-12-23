-- client: starts an idle habit on the Lab_ body, cuts it off part way with an attack, then with a hit, and prints
-- the biggest turn of any upper-body joint in one frame, against the same attack from standing still. [HCUT]
local m; for _, x in workspace:GetDescendants() do if x:IsA("Model") and x.Name:find("^Lab_") then m = x end end
local RS = game:GetService("RunService")
local joints = {}
for _, d in m:GetDescendants() do if d:IsA("Motor6D") and not d.Name:find("Legs") and not d.Name:find("Knee") and not d.Name:find("Ankle") and not d.Name:find("Chain") then table.insert(joints, d) end end
local function watch(seconds)
	local last, most, who, t0, longest = {}, 0, "", os.clock(), 0
	for _, j in joints do last[j] = j.Transform end
	while os.clock() - t0 < seconds do
		local dt = RS.RenderStepped:Wait()
		longest = math.max(longest, dt)
		for _, j in joints do
			local _, a = (last[j].Rotation:Inverse() * j.Transform.Rotation):ToAxisAngle()
			if math.deg(math.abs(a)) > most then most, who = math.deg(math.abs(a)), string.format("%s@%.2f", j.Name, os.clock() - t0) end
			last[j] = j.Transform
		end
	end
	return string.format("%.0f deg %s (longest frame %.0f ms)", most, who, longest * 1000)
end
local function act() m:SetAttribute("ActionName", "UG_Cross") m:SetAttribute("ActionWindup", 0.3) m:SetAttribute("ActionDuration", 0.72) m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1) end
task.spawn(function()
	act() print("[HCUT] cross from standing:", watch(0.8))
	for _, h in { "Idle_ShadowTentacle", "Idle_ObsidianHeart", "Idle_FrostHorns" } do
		task.wait(1.2)
		m:SetAttribute("PlayHabit", h) print("[HCUT]", h, "alone:", watch(1.7))
		act() print("[HCUT]", h, "cut by a cross:", watch(0.8))
	end
	print("[HCUT] done")
end)
