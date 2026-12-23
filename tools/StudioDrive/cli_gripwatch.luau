-- client: while the test body holds something (its Grip): each arm's nearest point to the held body
-- (studs, 0 = touching), and the held body's biggest move in one frame (a teleport shows). [GW]
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local arms = {}
for _, s in { "Left", "Right" } do
	local j = m:FindFirstChild("Sub_" .. s .. "Arm_Fore", true)
	if j then
		local parts, seen, stack = {}, { [j.Part0] = true }, { j.Part1 }
		while #stack > 0 do
			local p = table.remove(stack)
			if not seen[p] then
				seen[p] = true; table.insert(parts, p)
				for _, d in m:GetDescendants() do if d:IsA("JointInstance") or d:IsA("WeldConstraint") then if d.Part0 == p and d.Part1 then table.insert(stack, d.Part1) elseif d.Part1 == p and d.Part0 then table.insert(stack, d.Part0) end end end
			end
		end
		arms[s] = parts
	end
end
local function gap(parts, r)
	local best = math.huge
	local h = r.Size / 2
	for _, p in parts do
		local s = p.Size / 2
		for _, c in { Vector3.zero, Vector3.new(0, -s.Y, 0), Vector3.new(s.X, -s.Y, 0), Vector3.new(-s.X, -s.Y, 0), Vector3.new(0, -s.Y, s.Z), Vector3.new(0, -s.Y, -s.Z), Vector3.new(0, 0, s.Z), Vector3.new(0, 0, -s.Z), Vector3.new(s.X, 0, 0), Vector3.new(-s.X, 0, 0) } do
			local q = r.CFrame:PointToObjectSpace(p.CFrame:PointToWorldSpace(c))
			local near = Vector3.new(math.clamp(q.X, -h.X, h.X), math.clamp(q.Y, -h.Y, h.Y), math.clamp(q.Z, -h.Z, h.Z))
			best = math.min(best, (q - near).Magnitude)
		end
	end
	return best
end
local id = (_G.GW_ID or 0) + 1; _G.GW_ID = id
local rows, last, step, stepAt, t0, start = {}, nil, 0, 0, nil, os.clock()
local lastT, stepDt = 0, 0
local held
local moves = {}
RS:BindToRenderStep("GripWatch", Enum.RenderPriority.Last.Value + 56, function()
	if _G.GW_ID ~= id then return end
	local g = m:FindFirstChild("Grip")
	if g and g.Value then held = g.Value.PrimaryPart; t0 = t0 or os.clock() end
	if held and held.Parent and g then
		local t = os.clock() - t0
		if last then local d = (held.Position - last).Magnitude; if d > 0.02 then table.insert(moves, string.format("%.3f:%.2f", t, d)) end; if d > step then step, stepAt, stepDt = d, t, t - lastT end end; lastT = t
		last = held.Position
		if #rows == 0 or t - rows[#rows][1] > 0.08 then
			table.insert(rows, { t, arms.Left and gap(arms.Left, held) or -1, arms.Right and gap(arms.Right, held) or -1 })
		end
	end
	if (t0 and not g) or os.clock() - start > (_G.GW_SECONDS or 20) then
		RS:UnbindFromRenderStep("GripWatch")
		local o = {}
		for _, r in rows do table.insert(o, string.format("%.2f:%.1f/%.1f", r[1], r[2], r[3])) end
		print("[GW]", m:GetAttribute("ActionName"), string.format("biggest move %.2f at %.2f (a %.0f ms frame) |", step, stepAt, stepDt * 1000), "gap L/R", table.concat(o, " "))
		print("[GWM]", table.concat(moves, " "))
	end
end)
print("[GW] armed")
