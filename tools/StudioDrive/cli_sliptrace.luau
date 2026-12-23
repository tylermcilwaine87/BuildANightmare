-- client: a walking body (_G.BODY, "LabBoss"): the first _G.TRACE_N (5) times a foot on the floor slides over 0.1, frame by frame
-- from when it came down: how far it is from there (across, along), its height, the body's yaw rate and speed. [TRACE]
local RS = game:GetService("RunService")
local m = workspace:FindFirstChild(_G.BODY or "LabBoss", true)
local root, mot = m.PrimaryPart, {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot, kneeAt, ankleAt = m:GetAttribute("FootOffset"), m:GetAttribute("KneeOffset"), m:GetAttribute("AnkleOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
local function footOf(base, s)
	local function side(v) return s:sub(-1) == "L" and Vector3.new(-v.X, v.Y, v.Z) or v end
	local f, from = base * fr(mot["Sub_Legs_" .. s]), Vector3.zero
	if mot["Knee_" .. s] then f *= fr(mot["Knee_" .. s]); from = side(kneeAt) end
	if mot["Ankle_" .. s] then f *= fr(mot["Ankle_" .. s]); from = side(ankleAt) end
	return f:PointToWorldSpace(side(foot) - from)
end
local legs, told, last, t0 = {}, 0, nil, os.clock()
RS:BindToRenderStep("SlipTrace", Enum.RenderPriority.Last.Value + 50, function(dt)
	local look = root.CFrame.LookVector
	local rate = last and math.deg(math.atan2(last.Z * look.X - last.X * look.Z, last.X * look.X + last.Z * look.Z)) / dt or 0
	last = look
	local base = root.CFrame * fr(mot.Joint_Core) * (mot.Joint_Legs and fr(mot.Joint_Legs) or CFrame.identity)
	for _, s in { "R", "L", "FR", "FL", "BR", "BL" } do if mot["Sub_Legs_" .. s] then
		local f, leg = footOf(base, s), legs[s] or {}
		legs[s] = leg
		if f.Y - 601 < 0.02 then
			if not leg.at then leg.at, leg.rows, leg.worst = f, {}, 0 end
			local d = root.CFrame:VectorToObjectSpace(f - leg.at)
			leg.worst = math.max(leg.worst, Vector3.new(d.X, 0, d.Z).Magnitude)
			table.insert(leg.rows, string.format("%.2f,%.2f/%.2f y%.0f v%.0f", d.X, -d.Z, f.Y - 601, rate, (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude))
		elseif f.Y - 601 > 0.04 then
			if leg.at and leg.worst > (_G.TRACE_OVER or 0.1) and told < (_G.TRACE_N or 5) and (not _G.TRACE_STRAIGHT or math.abs(rate) < 25) then
				told += 1
				print(string.format("[TRACE] %s slid %.2f over %d frames: %s", s, leg.worst, #leg.rows, table.concat(leg.rows, " | ")))
			end
			leg.at = nil
		end
	end end
	if told >= (_G.TRACE_N or 5) or os.clock() - t0 > 20 then RS:UnbindFromRenderStep("SlipTrace"); print("[TRACE] done") end
end)
