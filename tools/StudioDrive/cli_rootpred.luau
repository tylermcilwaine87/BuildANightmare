-- client: how far the test body's root moves between PreSimulation and the drawn frame, against v*dt
-- (this frame's dt and the last one's), and its yaw against w*dt (prints [RP])
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local pre, preDt, lastDt, preV, preW, preLook, prevPreLook, prevPreDt, ey2 = nil, nil, nil, nil, nil, nil, nil, nil, 0
local function yawBetween(a, b) return math.atan2(-(b.X * a.Z - b.Z * a.X), b.X * a.X + b.Z * a.Z) end
local e1, e2, e0, ey0, ey1, n, t0 = 0, 0, 0, 0, 0, 0, os.clock()
local c1 = RS.PreSimulation:Connect(function(dt) prevPreLook = root.CFrame.LookVector; prevPreDt = preDt; if preLook then preW = yawBetween(preLook, prevPreLook) / math.max(preDt, 1e-3) end; lastDt = preDt; pre, preDt, preV, preLook = root.Position, dt, root.AssemblyLinearVelocity, root.CFrame.LookVector; _G.RP_W = root.AssemblyAngularVelocity.Y end)
RS:BindToRenderStep("RootPred", Enum.RenderPriority.Last.Value + 60, function()
	if not pre or not lastDt then return end
	local d = root.Position - pre; d = Vector3.new(d.X, 0, d.Z)
	local v = Vector3.new(preV.X, 0, preV.Z)
	if v.Magnitude > 3 then
		n += 1
		e0 += d.Magnitude; e1 += (d - v * preDt).Magnitude; e2 += (d - v * lastDt).Magnitude
		local err = (d - v * preDt).Magnitude
		if err > 0.15 and (_G.RP_BIG or 0) < 12 then _G.RP_BIG = (_G.RP_BIG or 0) + 1; print(string.format("[RP] big: move %.3f v*dt %.3f err %.3f dt %.4f sp %.1f", d.Magnitude, (v * preDt).Magnitude, err, preDt, v.Magnitude)) end
		local l = root.CFrame.LookVector
		local yaw = math.atan2(-(l.X * preLook.Z - l.Z * preLook.X), l.X * preLook.X + l.Z * preLook.Z)
		ey0 += math.abs(yaw); ey1 += math.abs(yaw - (preW or 0) * preDt); ey2 += math.abs(yaw - (_G.RP_W or 0) * preDt)
	end
	if os.clock() - t0 > (_G.RP_SECONDS or 10) then
		RS:UnbindFromRenderStep("RootPred"); c1:Disconnect()
		print(string.format("[RP] frames %d | mean move %.3f | err vs v*dt %.3f | err vs v*lastDt %.3f | yaw %.4f err vs finite-diff %.4f vs reported w %.4f", n, e0 / math.max(n, 1), e1 / math.max(n, 1), e2 / math.max(n, 1), ey0 / math.max(n, 1), ey1 / math.max(n, 1), ey2 / math.max(n, 1)))
	end
end)
print("[RP] armed")
