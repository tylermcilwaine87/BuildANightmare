-- client: through the next grab by the test body: how near the floor (601) the enemy in its grip and each of its own arms
-- come while it is held, and which clip it was. A slam should put the body it holds ON the floor. Prints [SLAM]
local P, RS = game.Players.LocalPlayer, game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart; if not m or (r and r.Position.Y > 500) then m = x end end end
local function low(list)
	local best, name = math.huge, "?"
	for _, p in list do
		local c, s = p.CFrame, p.Size
		local y = c.Position.Y - (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2 - 601
		if y < best then best, name = y, p.Name end
	end
	return best, name
end
local function of(model, start) local o = {} for _, p in model:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 and p.Name:sub(1, #start) == start then table.insert(o, p) end end return o end
task.spawn(function()
	local e
	repeat RS.PreAnimation:Wait() for _, x in game.CollectionService:GetTagged("Enemy") do if x:GetAttribute("Gripped") then e = x end end until e
	local t0, body, right, left = os.clock(), of(e, ""), of(m, "RightArm"), of(m, "LeftArm")
	local best = { E = { math.huge }, R = { math.huge }, L = { math.huge } }
	local rows = {}
	while e.Parent and e:GetAttribute("Gripped") and os.clock() - t0 < 4 do
		RS.PreAnimation:Wait()
		local t = os.clock() - t0
		for k, list in { E = body, R = right, L = left } do local y, n = low(list) if y < best[k][1] then best[k] = { y, t, n } end end
		if #rows < math.floor(t / 0.1) then table.insert(rows, string.format("%.1f", (low(body)))) end
	end
	print(string.format("[SLAM] %s held %.2f s; the enemy's lowest %.2f@%.2f (%s), right arm %.2f@%.2f, left arm %.2f@%.2f | enemy every 0.1 s: %s", tostring(m:GetAttribute("ActionName")), os.clock() - t0, best.E[1], best.E[2] or 0, best.E[3] or "?", best.R[1], best.R[2] or 0, best.L[1], best.L[2] or 0, table.concat(rows, " ")))
end)
