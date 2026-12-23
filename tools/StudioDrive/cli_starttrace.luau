-- client: the test body (or _G.BODY): each time a planted foot moves over 0.1 in one frame, that frame and the 3 before it:
-- how far the root moved, its speed, what the drawing shift was, how far each foot moved. 34 s. [START]
local RS, P = game:GetService("RunService"), game.Players.LocalPlayer
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart; if not m or (r and r.Position.Y > 500) then m = x end end end
if _G.BODY then m = workspace:FindFirstChild(_G.BODY, true) end
local root, mot = m.PrimaryPart, {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local core0 = mot.Joint_Core.C0
RS.PreSimulation:Connect(function() core0 = mot.Joint_Core.C0 end)
local foot, kneeAt, ankleAt = m:GetAttribute("FootOffset"), m:GetAttribute("KneeOffset"), m:GetAttribute("AnkleOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
local function footOf(base, s)
	local function side(v) return s:sub(-1) == "L" and Vector3.new(-v.X, v.Y, v.Z) or v end
	local f, from = base * fr(mot["Sub_Legs_" .. s]), Vector3.zero
	if mot["Knee_" .. s] then f *= fr(mot["Knee_" .. s]); from = side(kneeAt) end
	if mot["Ankle_" .. s] then f *= fr(mot["Ankle_" .. s]); from = side(ankleAt) end
	return f:PointToWorldSpace(side(foot) - from)
end
local begun
local last, rows, lastRoot, t0, told = {}, {}, root.CFrame, os.clock(), 0
RS:BindToRenderStep("StartTrace", Enum.RenderPriority.Last.Value + 50, function(dt)
	local base = root.CFrame * fr(mot.Joint_Core) * (mot.Joint_Legs and fr(mot.Joint_Legs) or CFrame.identity)
	local feet, hit = {}, false
	for _, s in { "R", "L", "FR", "FL", "BR", "BL" } do if mot["Sub_Legs_" .. s] then
		local f = footOf(base, s)
		local was = last[s]
		local down = f.Y - 601 < 0.02 and was and was.Y - 601 < 0.02
		local d = was and ((f - was) * Vector3.new(1, 0, 1)).Magnitude or 0
		if down and d > 0.1 then hit = true end
		table.insert(feet, string.format("%s%s %.2f", s, down and "_" or "^", d))
		last[s] = f
	end end
	local shift = mot.Joint_Core.C0 * core0:Inverse()
	local turned = math.deg(select(2, (lastRoot.Rotation:Inverse() * root.CFrame.Rotation):ToAxisAngle()))
	table.insert(rows, string.format("dt%.3f root %.2f %.0fdeg v%.1f drawn %.2f %.1fdeg airborne %s | %s", dt, ((root.Position - lastRoot.Position) * Vector3.new(1, 0, 1)).Magnitude, turned, root.AssemblyLinearVelocity.Magnitude, shift.Position.Magnitude, math.deg(select(2, shift:ToAxisAngle())), tostring(root.AssemblyLinearVelocity.Y > 1), table.concat(feet, " ")))
	lastRoot = root.CFrame
	if #rows > 4 then table.remove(rows, 1) end
	if hit and told < 14 then told += 1; print(string.format("[START] at %.1f\n      ", os.clock() - t0) .. table.concat(rows, "\n      ")); table.clear(rows) end
	if not begun and root.AssemblyLinearVelocity.Magnitude > 2 then begun = os.clock() end
	if (begun and os.clock() - begun or 0) > 26 or os.clock() - t0 > 80 then RS:UnbindFromRenderStep("StartTrace"); print("[START] done") end
end)
