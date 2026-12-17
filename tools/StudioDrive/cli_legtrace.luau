-- client: from the test body's next clip start, frame by frame between _G.LT_FROM and _G.LT_TO seconds:
-- leg _G.LT_LEG's foot (world x z, height over where it stood), its hip (x z), hip-to-foot flat
-- distance, and the root's x z. Prints [LT]
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot = m:GetAttribute("FootOffset")
local s = _G.LT_LEG or "L"
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
local function go()
	local t0, floorY, rows, lastF = os.clock(), nil, {}, nil
	RS:BindToRenderStep("LegTrace", Enum.RenderPriority.Last.Value + 53, function()
		local t = os.clock() - t0
		local j = mot["Sub_Legs_" .. s]
		local base = root.CFrame * fr(mot.Joint_Core) * fr(mot.Joint_Legs)
		local off = (s:sub(-1) == "L") and Vector3.new(-foot.X, foot.Y, foot.Z) or foot
		local hip = base * j.C0
		local f = (base * fr(j)):PointToWorldSpace(off)
		floorY = floorY or f.Y
		-- (_G.LT_MOVES: only frames where the foot moved, with its height over the lowest it went)
		local moved = not _G.LT_MOVES or not lastF or (f - lastF).Magnitude > 0.015
		if _G.LT_MOVES and moved then lastF = f end
		if moved and t >= (_G.LT_FROM or 0) and t <= (_G.LT_TO or 2) then
			local _, a = j.Transform:ToAxisAngle()
			local _, ry = root.CFrame:ToEulerAnglesYXZ(); local _, cy = mot.Joint_Core.Transform:ToEulerAnglesYXZ(); local _, ly = mot.Joint_Legs.Transform:ToEulerAnglesYXZ()
			table.insert(rows, string.format("%.2f f%.2f,%.2f h%.2f hip%.2f,%.2f d%.2f a%.0f r%.2f,%.2f ry%.0f cy%.0f ly%.0f", t, f.X, f.Z, f.Y - floorY, hip.Position.X, hip.Position.Z, Vector3.new(f.X - hip.Position.X, 0, f.Z - hip.Position.Z).Magnitude, math.deg(a), root.Position.X, root.Position.Z, math.deg(ry), math.deg(cy), math.deg(ly)))
		end
		if t > (_G.LT_TO or 2) then
			RS:UnbindFromRenderStep("LegTrace")
			for i = 1, #rows, 6 do print("[LT]", table.concat(rows, " | ", i, math.min(i + 5, #rows))) end
		end
	end)
end
if _G.LT_AFTER_UP then
	task.spawn(function()
		repeat task.wait() until m:GetAttribute("Ragdolled")
		repeat task.wait() until not m:GetAttribute("Ragdolled")
		go()
	end)
else
	local c; c = m:GetAttributeChangedSignal("ActionSeq"):Connect(function() c:Disconnect(); go() end)
end
print("[LT] armed")
