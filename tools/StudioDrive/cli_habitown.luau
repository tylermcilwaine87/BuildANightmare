-- client: leaves every Lab_ body alone for 45 s (nothing is started by hand) and prints how often one of its
-- upper-body joints left its resting pose by 12 degrees or more, when, and how far a foot moved meanwhile. [HOWN]
local RS = game:GetService("RunService")
for _, m in workspace:GetDescendants() do
	if m:IsA("Model") and m.Name:find("^Lab_") then task.spawn(function()
		local joints, feet, rest, from = {}, {}, {}, {}
		for _, d in m:GetDescendants() do
			if d:IsA("Motor6D") then
				if d.Name:find("Ankle") and d.Part1 then table.insert(feet, d.Part1) end
				if not (d.Name:find("Legs") or d.Name:find("Knee") or d.Name:find("Ankle") or d.Name:find("Chain")) then table.insert(joints, d) end
			end
		end
		-- (not while it is in one already: its pose then would pass for the resting one. Still for a second first)
		local still, was = 0, {}
		while still < 1 do
			still += RS.RenderStepped:Wait()
			for _, j in joints do
				if was[j] then local _, a = (was[j].Rotation:Inverse() * j.Transform.Rotation):ToAxisAngle() if math.deg(math.abs(a)) > 0.25 then still = 0 end end
				was[j] = j.Transform
			end
		end
		for _, j in joints do rest[j] = j.Transform end
		for _, f in feet do from[f] = f.Position end
		local t0, busy, starts, slide, quiet = os.clock(), false, {}, 0, 0
		while os.clock() - t0 < 45 do
			local dt = RS.RenderStepped:Wait()
			local most, who = 0, ""
			for _, j in joints do
				local _, a = (rest[j].Rotation:Inverse() * j.Transform.Rotation):ToAxisAngle()
				if math.deg(math.abs(a)) > most then most, who = math.deg(math.abs(a)), j.Name end
			end
			for _, f in feet do local d = f.Position - from[f] slide = math.max(slide, Vector3.new(d.X, 0, d.Z).Magnitude) end
			if most > 12 then quiet = 0 if not busy then busy = true table.insert(starts, string.format("%.1f:%s", os.clock() - t0, who)) end
			else quiet += dt if quiet > 0.6 then busy = false end end
		end
		print("[HOWN]", m.Name, #starts, "habits", table.concat(starts, " "), "| feet", #feet, "furthest a foot moved", string.format("%.2f", slide))
	end) end
end
