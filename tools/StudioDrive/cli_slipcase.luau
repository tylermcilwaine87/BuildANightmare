-- client: when a foot on the floor jumps more than _G.SC_JUMP in one drawn frame, prints the frames
-- around it: dt, root move, root yaw, foot move, core/legs/leg transforms (prints [SC])
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot = m:GetAttribute("FootOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
local hist, t0, shown, last, lastRoot, preCount = {}, os.clock(), 0, {}, nil, 0
local c1 = RS.PreSimulation:Connect(function() preCount += 1 end)
RS:BindToRenderStep("SlipCase", Enum.RenderPriority.Last.Value + 55, function(dt)
	local base = root.CFrame * fr(mot.Joint_Core) * fr(mot.Joint_Legs)
	local rows = {}
	local rp = root.Position
	local rm = lastRoot and (Vector3.new(rp.X, 0, rp.Z) - Vector3.new(lastRoot.Position.X, 0, lastRoot.Position.Z)).Magnitude or 0
	local yaw = 0
	if lastRoot then local a, b = lastRoot.LookVector, root.CFrame.LookVector; yaw = math.deg(math.atan2(a.X * b.Z - a.Z * b.X, a.X * b.X + a.Z * b.Z)) end
	local v = root.AssemblyLinearVelocity
	local line = string.format("dt%.3f pre%d root%.3f v*dt%.3f yaw%.1f core(%.2f,%.2f,%.2f)", dt, preCount, rm, Vector3.new(v.X, 0, v.Z).Magnitude * dt, yaw, mot.Joint_Core.Transform.X, mot.Joint_Core.Transform.Y, mot.Joint_Core.Transform.Z)
	preCount = 0
	local jump = nil
	for _, s in { "L", "R" } do
		local off = s == "L" and Vector3.new(-foot.X, foot.Y, foot.Z) or foot
		local f = (base * fr(mot["Sub_Legs_" .. s])):PointToWorldSpace(off)
		local d = last[s] and (Vector3.new(f.X, 0, f.Z) - Vector3.new(last[s].X, 0, last[s].Z)).Magnitude or 0
		local onFloor = last[s] and math.abs(f.Y - last[s].Y) < 0.02 and f.Y < root.Position.Y - 2.9
		line ..= string.format(" %s d%.3f y%.2f", s, d, f.Y - (root.Position.Y - 3))
		if onFloor and d > (_G.SC_JUMP or 0.3) then jump = s end
		last[s] = f
	end
	lastRoot = root.CFrame
	table.insert(hist, line)
	if #hist > 5 then table.remove(hist, 1) end
	if jump and shown < (_G.SC_MAX or 4) and os.clock() - t0 > 1 then
		shown += 1
		print("[SC] ---- jump on", jump)
		for _, h in hist do print("[SC]", h) end
	end
	if os.clock() - t0 > (_G.SC_SECONDS or 14) then RS:UnbindFromRenderStep("SlipCase"); c1:Disconnect(); print("[SC] done", shown) end
end)
print("[SC] armed")
