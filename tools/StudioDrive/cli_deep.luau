-- client: plays _G.CLIPS { { name, windup, duration }, ... } on _G.BODY one after another and prints, for each,
-- what went furthest under the gait floor (601), how far the body's middle moved in its worst frame, and
-- the lowest the hands' ends came at each Hit / Strike. Prints [DEEP]
local m = workspace:FindFirstChild(_G.BODY or "LabBoss", true)
local all, core = {}, m:FindFirstChild("Core_Root", true)
for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 then table.insert(all, p) end end
local function low(p)
	if p:IsA("Part") and p.Shape == Enum.PartType.Ball then return p.Position.Y - p.Size.X / 2 - 601 end
	local c, s = p.CFrame, p.Size
	return c.Position.Y - (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2 - 601
end
task.spawn(function()
	for _, c in _G.CLIPS do
		m:SetAttribute("ActionName", c[1]); m:SetAttribute("ActionWindup", c[2]); m:SetAttribute("ActionDuration", c[3])
		m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		local t0, deep, jump, last = os.clock(), {}, 0, core.CFrame
		while os.clock() - t0 < c[3] + 0.2 do
			game:GetService("RunService").RenderStepped:Wait()
			jump = math.max(jump, (core.Position - last.Position).Magnitude); last = core.CFrame
			for _, p in all do local y = low(p) if y < math.min(-0.15, deep[p.Name] and deep[p.Name][1] or 0) then deep[p.Name] = { y, os.clock() - t0 } end end
		end
		local o = {}
		for n, d in deep do table.insert(o, string.format("%s %.1f@%.2f", n, d[1], d[2])) end
		print(string.format("[DEEP] %-15s jump %.2f under: %s", c[1], jump, #o > 0 and table.concat(o, ", ") or "nothing"))
	end
	print("[DEEP] done")
end)
