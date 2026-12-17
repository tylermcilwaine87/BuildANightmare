-- client: from when the test body gets up, every 0.1 s for 2 s: root x z y, yaw. Prints [RW]
local P = game.Players.LocalPlayer
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m.PrimaryPart
task.spawn(function()
	repeat task.wait() until m:GetAttribute("Ragdolled")
	repeat task.wait() until not m:GetAttribute("Ragdolled")
	local rows, t0 = {}, os.clock()
	while os.clock() - t0 < 2 do
		local _, ry = root.CFrame:ToEulerAnglesYXZ()
		table.insert(rows, string.format("%.1f %.2f,%.2f,%.2f y%.0f", os.clock() - t0, root.Position.X, root.Position.Z, root.Position.Y, math.deg(ry)))
		task.wait(0.1)
	end
	print("[RW]", table.concat(rows, " | "))
end)
