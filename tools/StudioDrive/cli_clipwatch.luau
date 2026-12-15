-- client: when the test body's next clip starts, records a joint's angle each frame (prints [CW])
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local joint
for _, j in m:GetDescendants() do if j:IsA("Motor6D") and j.Name == (_G.CW_JOINT or "Sub_Legs_R") then joint = j end end
local c; c = m:GetAttributeChangedSignal("ActionSeq"):Connect(function()
	c:Disconnect()
	local t0, rows = os.clock(), {}
	RS:BindToRenderStep("ClipWatch", Enum.RenderPriority.Last.Value + 50, function()
		local t = os.clock() - t0
		local x, y, z = joint.Transform:ToEulerAnglesXYZ()
		table.insert(rows, string.format("%.2f:%d/%d/%d", t, math.deg(x), math.deg(y), math.deg(z)))
		if t > (_G.CW_SECONDS or 1.6) then
			RS:UnbindFromRenderStep("ClipWatch")
			print("[CW]", m:GetAttribute("ActionName"), joint.Name)
			for i = 1, #rows, 12 do print("[CW]", table.concat(rows, " ", i, math.min(i + 11, #rows))) end
		end
	end)
end)
print("[CW] armed")
