-- client: how far the test body's root moves between PreSimulation and the drawn frame, against v*dt
-- (this frame's dt and the last one's), and its yaw against w*dt (prints [RP])
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local pre, preDt, lastDt, preV, preW, preLook
local e1, e2, e0, ey0, ey1, n, t0 = 0, 0, 0, 0, 0, 0, os.clock()
local c1 = RS.PreSimulation:Connect(function(dt) lastDt = preDt; pre, preDt, preV, preW, preLook = root.Position, dt, root.AssemblyLinearVelocity, root.AssemblyAngularVelocity.Y, root.CFrame.LookVector end)
RS:BindToRenderStep("RootPred", Enum.RenderPriority.Last.Value + 60, function()
	if not pre or not lastDt then return end
	local d = root.Position - pre; d = Vector3.new(d.X, 0, d.Z)
	local v = Vector3.new(preV.X, 0, preV.Z)
	if v.Magnitude > 3 then
		n += 1
		e0 += d.Magnitude; e1 += (d - v * preDt).Magnitude; e2 += (d - v * lastDt).Magnitude
		local l = root.CFrame.LookVector
		local yaw = math.atan2(-(l.X * preLook.Z - l.Z * preLook.X), l.X * preLook.X + l.Z * preLook.Z)
		ey0 += math.abs(yaw); ey1 += math.abs(yaw - preW * preDt)
	end
	if os.clock() - t0 > (_G.RP_SECONDS or 10) then
		RS:UnbindFromRenderStep("RootPred"); c1:Disconnect()
		print(string.format("[RP] frames %d | mean move %.3f | err vs v*dt %.3f | err vs v*lastDt %.3f | yaw %.4f err vs w*dt %.4f", n, e0 / math.max(n, 1), e1 / math.max(n, 1), e2 / math.max(n, 1), ey0 / math.max(n, 1), ey1 / math.max(n, 1)))
	end
end)
print("[RP] armed")
