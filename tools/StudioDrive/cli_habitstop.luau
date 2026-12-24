-- client: see srv_habitstop.luau. For each cut: the biggest turn of an upper-body joint in one frame in the 1.2 s after it. [HSTOP]
local m; for _, x in workspace:GetDescendants() do if x:IsA("Model") and x.Name:find("^Lab_") then m = x break end end
local RS = game:GetService("RunService")
local joints = {}
for _, d in m:GetDescendants() do if d:IsA("Motor6D") and not d.Name:find("Legs") and not d.Name:find("Knee") and not d.Name:find("Ankle") and not d.Name:find("Chain") then table.insert(joints, d) end end
if _G.HS then _G.HS:Disconnect() end
local last, now, t0, most, who, long = {}, nil, 0, 0, "", 0
_G.HS = RS.RenderStepped:Connect(function(dt)
	local tag = m:GetAttribute("HabitStop")
	if tag ~= now then
		if now and now ~= "done" then print(string.format("[HSTOP] %s: most in a frame %.0f deg %s (longest frame %.0f ms)", now, most, who, long * 1000)) end
		now, t0, most, who, long = tag, os.clock(), 0, "", 0
		if tag == "done" then print("[HSTOP] done") _G.HS:Disconnect() return end
	end
	for _, j in joints do
		if last[j] and now and os.clock() - t0 < 1.2 then
			local _, a = (last[j].Rotation:Inverse() * j.Transform.Rotation):ToAxisAngle()
			a = math.deg(math.abs(a))
			if a > most then most, who = a, string.format("%s@%.2f", j.Name, os.clock() - t0) end
		end
		last[j] = j.Transform
	end
	if now then long = math.max(long, dt) end
end)
