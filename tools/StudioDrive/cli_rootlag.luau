local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local pre, t0, rows, n, mx, mn, sum = nil, os.clock(), {}, 0, 0, math.huge, 0
local c1 = RS.PreSimulation:Connect(function() pre = root.Position end)
local c2 = RS.PostSimulation:Connect(function() end)
RS:BindToRenderStep("RootLag", Enum.RenderPriority.Last.Value + 60, function()
	if not pre then return end
	local v = root.AssemblyLinearVelocity
	local sp = Vector3.new(v.X, 0, v.Z).Magnitude
	local d = (root.Position - pre); d = Vector3.new(d.X, 0, d.Z).Magnitude
	if os.clock() - t0 > 0.5 and sp > 3 then
		n += 1; sum += d; mx = math.max(mx, d); mn = math.min(mn, d)
		if #rows < 40 then table.insert(rows, string.format("%.2f", d)) end
	end
	if os.clock() - t0 > 8 then
		RS:UnbindFromRenderStep("RootLag"); c1:Disconnect(); c2:Disconnect()
		print(string.format("[ROOTL] render-vs-presim root move: frames %d mean %.3f min %.3f max %.3f", n, sum / math.max(n, 1), mn, mx))
		print("[ROOTL]", table.concat(rows, " "))
	end
end)
