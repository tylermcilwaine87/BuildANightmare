-- client: for a walking body (_G.BODY, "LabBoss"), 8 s: how far off the gait's guess of where the root will be drawn is
-- (PreSimulation: root + v*dt; against RenderStepped), and whether a Motor6D.Transform written in RenderStepped, just before
-- the frame is drawn, moves the part in that same frame. Prints [LATE]
local RS = game:GetService("RunService")
local m = workspace:FindFirstChild(_G.BODY or "LabBoss", true)
local root, head = m.PrimaryPart, m:FindFirstChild("Joint_Head", true)
local FLAT = Vector3.new(1, 0, 1)
local guess, pre, errs, n, t0, moved = nil, nil, {}, 0, os.clock(), {}
local c1 = RS.PreSimulation:Connect(function(dt)
	pre = root.Position
	guess = root.Position + root.AssemblyLinearVelocity * dt
end)
local c2; c2 = RS.PreRender:Connect(function(dt)
	if not guess then return end
	local v = (root.AssemblyLinearVelocity * FLAT).Magnitude
	if v > 2 then table.insert(errs, { ((root.Position - guess) * FLAT).Magnitude, ((root.Position - pre) * FLAT).Magnitude / math.max(v * dt, 1e-3) }) end
	n += 1
	if head and n % 60 == 0 then
		local was, a = head.Transform, head.Part1.CFrame
		head.Transform = was * CFrame.Angles(0.5, 0, 0)
		local b = head.Part1.CFrame
		table.insert(moved, string.format("%.0f", math.deg(select(2, (a.Rotation:Inverse() * b.Rotation):ToAxisAngle()))))
		head.Transform = was
		local c0, a2 = head.C0, head.Part1.CFrame
		head.C0 = c0 * CFrame.Angles(0.5, 0, 0)
		table.insert(moved, "C0:" .. string.format("%.0f", math.deg(select(2, (a2.Rotation:Inverse() * head.Part1.CFrame.Rotation):ToAxisAngle()))))
		head.C0 = c0
	end
	if os.clock() - t0 > 8 then
		c1:Disconnect(); c2:Disconnect()
		table.sort(errs, function(a, b) return a[1] < b[1] end)
		local k = #errs
		local still, double = 0, 0
		for _, e in errs do if e[2] < 0.3 then still += 1 elseif e[2] > 1.7 then double += 1 end end
		print(string.format("[LATE] %d frames, guess off by: middle %.3f, 90%% %.3f, 98%% %.3f, most %.3f | the root hardly moved in %d frames, moved near double in %d | a joint turned 29 deg in PreRender moved its part by: %s", k, errs[k // 2][1], errs[math.floor(k * 0.9)][1], errs[math.floor(k * 0.98)][1], errs[k][1], still, double, table.concat(moved, " ")))
	end
end)
