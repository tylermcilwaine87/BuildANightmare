-- client: the test body's next clip, foot _G.FF_FOOT ("R"), every frame from _G.FF_FROM to _G.FF_TO s:
-- time, foot x / height / z in the root's frame at the clip's start, and the hip motor's angle. [FF]
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart")
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot = m:GetAttribute("FootOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
m:GetAttributeChangedSignal("ActionSeq"):Once(function()
	local s = _G.FF_FOOT or "R"
	local t0, home, rows, floorY = os.clock(), root.CFrame, {}, nil
	local off = s:sub(-1) == "L" and Vector3.new(-foot.X, foot.Y, foot.Z) or foot
	RS:BindToRenderStep("FootFrames", Enum.RenderPriority.Last.Value + 55, function()
		local t = os.clock() - t0
		local j = mot["Sub_Legs_" .. s]
		local f = home:PointToObjectSpace((root.CFrame * fr(mot.Joint_Core) * fr(mot.Joint_Legs) * fr(j)):PointToWorldSpace(off))
		floorY = floorY or f.Y
		if t >= (_G.FF_FROM or 0) then
			local _, a = j.Transform:ToAxisAngle()
			table.insert(rows, string.format("%.2f:%.2f/%.2f/%.2f@%.0f", t, f.X, f.Y - floorY, f.Z, math.deg(math.abs(a))))
		end
		if t > (_G.FF_TO or 0.6) then RS:UnbindFromRenderStep("FootFrames"); for i = 1, #rows, 30 do print("[FF]", m:GetAttribute("ActionName"), s, table.concat(rows, " ", i, math.min(#rows, i + 29))) end end
	end)
end)
