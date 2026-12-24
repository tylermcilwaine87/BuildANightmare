local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
if _G.BODY then m = workspace:FindFirstChild(_G.BODY, true) end -- (some other body: a boss)
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot = m:GetAttribute("FootOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
-- where a leg's foot is, from its hip's parent frame (through the knee and ankle, when it has them)
local kneeAt, ankleAt = m:GetAttribute("KneeOffset"), m:GetAttribute("AnkleOffset")
local function footOf(base, s)
	local function side(v) return s:sub(-1) == "L" and Vector3.new(-v.X, v.Y, v.Z) or v end
	local f, from = base * fr(mot["Sub_Legs_" .. s]), Vector3.zero
	if mot["Knee_" .. s] then f *= fr(mot["Knee_" .. s]); from = side(kneeAt) end
	if mot["Ankle_" .. s] then f *= fr(mot["Ankle_" .. s]); from = side(ankleAt) end
	return f:PointToWorldSpace(side(foot) - from)
end
local sides = {}
for _, s in { "R", "L", "FR", "FL", "BR", "BL" } do if mot["Sub_Legs_" .. s] then table.insert(sides, s) end end
local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = { m, P.Character }
local legs, stats, phase = {}, {}, "warm"
for _, s in sides do legs[s] = {} end
local t0 = os.clock()
local DUR = _G.MEASURE_SECONDS or 30
local done = false
RS:BindToRenderStep("GaitMeasure", Enum.RenderPriority.Last.Value + 50, function(dt)
	if done then return end
	local v = root.AssemblyLinearVelocity
	local sp = Vector3.new(v.X, 0, v.Z).Magnitude
	local air = math.abs(v.Y) > 3
	phase = air and "air" or (sp < 0.8 and "stand") or (sp < 10 and "walk") or (sp < 18 and "run") or "sprint"
	if math.abs(root.AssemblyAngularVelocity.Y) > 0.6 and sp > 0.8 and not air then phase = "turning" end
	local st = stats[phase]
	if not st then st = { frames = 0, sink = 0, maxDrift = 0, steps = 0, slips = 0, drifts = {} }; stats[phase] = st end
	st.frames += 1; st.time = (st.time or 0) + dt
	local base = root.CFrame * fr(mot.Joint_Core) * (mot.Joint_Legs and fr(mot.Joint_Legs) or CFrame.identity)
	for _, s in sides do
		local leg = legs[s]
		local f = footOf(base, s)
		local hit = workspace:Raycast(f + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), params)
		local h = hit and (f.Y - hit.Position.Y) or 99
		if not air then st.sink = math.min(st.sink, h) end
		if h < 0.02 and not air then
			leg.age = (leg.age or 0) + 1
			if not leg.down then leg.down, leg.at, leg.worst, leg.age = true, f, 0, 0; st.steps += 1
			else
				local d = Vector3.new(f.X - leg.at.X, 0, f.Z - leg.at.Z).Magnitude
				if d > leg.worst then
					if leg.worst <= 0.1 and d > 0.1 then st.slips += 1; if (_G.SLIPLOG or 0) > 0 then _G.SLIPLOG -= 1; local hip = (base * mot["Sub_Legs_" .. s].C0).Position; print(string.format("[GAITS] %s %s sp %.1f dt %.3f d %.2f hipToFoot %.2f give %.2f age %d", s, phase, sp, dt, d, (f - hip).Magnitude, mot["Sub_Legs_" .. s].Transform.Y, leg.age or -1)) end end
					leg.worst = d
				end
				st.maxDrift = math.max(st.maxDrift, d)
				-- (a foot gliding: its legs have stopped being animated. What the body was in then)
				if d > 2 and not leg.told then
					leg.told = true
					local hum = m:FindFirstChildOfClass("Humanoid")
					print(string.format("[GAITS] GLIDE %s %s sp %.1f at %.1f s: camera %.0f away, floor %s, state %s, action %s, ragdolled %s, anchored %s, body at %.0f %.1f %.0f", s, phase, sp, os.clock() - t0,
						(workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude, hum and hum.FloorMaterial.Name or "-", hum and hum:GetState().Name or "-", tostring(m:GetAttribute("ActionName")), tostring(m:GetAttribute("Ragdolled")), tostring(root.Anchored), root.Position.X, root.Position.Y, root.Position.Z))
				end
			end
		elseif h > 0.04 or air then
			leg.down, leg.told = false, nil
		end
	end
	if os.clock() - t0 > DUR then
		done = true
		RS:UnbindFromRenderStep("GaitMeasure")
		for name, s in stats do
			print(string.format("[GAITM2] %-8s fps %3d frames %4d  footfalls %3d  slips>0.1 %3d%%  maxDrift %.3f  deepest %.3f", name, math.floor(s.frames / math.max(s.time or 1, 0.01)), s.frames, s.steps, math.floor(100 * s.slips / math.max(s.steps, 1) + 0.5), s.maxDrift, s.sink))
		end
		print("[GAITM2] done", m:GetAttribute("BodyParts"))
	end
end)
print("[GAITM2] measuring", table.concat(sides, ","), foot)
