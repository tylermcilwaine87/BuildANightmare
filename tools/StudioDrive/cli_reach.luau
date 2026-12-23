-- client: how near the floor the lowest point of each arm (and of the body) comes in each of _G.CLIPS, and when:
-- a slam should land ON it. Prints [REACH]
local P = game.Players.LocalPlayer
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart; if not m or (r and r.Position.Y > 500) then m = x end end end
local function low(p)
	local c, s = p.CFrame, p.Size
	return c.Position.Y - (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2 - 601
end
local groups = { RightArm = {}, LeftArm = {}, Legs = {}, Core = {} }
for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 then for g, list in groups do if p.Name:sub(1, #g) == g then table.insert(list, p) end end end end
task.spawn(function()
	for _, c in _G.CLIPS do
		m:SetAttribute("ActionName", c[1]); m:SetAttribute("ActionWindup", c[2]); m:SetAttribute("ActionDuration", c[3])
		m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		local t0, best = os.clock(), {}
		while os.clock() - t0 < c[3] + 0.2 do
			game:GetService("RunService").RenderStepped:Wait()
			for g, list in groups do for _, p in list do local y = low(p) if not best[g] or y < best[g][1] then best[g] = { y, os.clock() - t0, p.Name } end end end
		end
		local o = {}
		for g, b in best do table.insert(o, string.format("%s %.2f@%.2f", b[1] < -0.15 and b[3] or g, b[1], b[2])) end
		table.sort(o)
		print(string.format("[REACH] %-24s hit %.2f  %s", c[1], c[2], table.concat(o, "  ")))
	end
end)
