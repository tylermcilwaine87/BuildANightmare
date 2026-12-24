-- client: _G.BODY ("LabBoss") walking a square: for each corner, how fast and how long it turns (deg/s, s), and for each foot
-- how far it slid while on the floor, from the start of the turn till 1 s after it. Then the same for the straights. [CORNER]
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
local sides = {} for _, s in { "R", "L", "FR", "FL", "BR", "BL" } do if mot["Sub_Legs_" .. s] then table.insert(sides, s) end end
local FLAT = Vector3.new(1, 0, 1)
local legs, t0, last, turning, corners, straight = {}, os.clock(), nil, nil, 0, { steps = 0, slips = 0, worst = 0 }
local all = { steps = 0, slips = 0, worst = 0 }
local flush
local low, high, jolt, lastY = math.huge, -math.huge, 0, nil
RS:BindToRenderStep("Corner", Enum.RenderPriority.Last.Value + 50, function(dt)
	local now = os.clock() - t0
	local look = root.CFrame.LookVector
	local rate = last and math.deg(math.atan2(last.Z * look.X - last.X * look.Z, last.X * look.X + last.Z * look.Z)) / dt or 0
	last = look
	if math.abs(rate) > 25 then
		if not turning then turning = { at = now, peak = 0, deg = 0, steps = 0, slips = 0, worst = 0, log = {} } corners += 1 end
		turning.stop = now; turning.peak = math.max(turning.peak, math.abs(rate)); turning.deg += rate * dt
	end
	local into = turning or straight
	local base = root.CFrame * fr(mot.Joint_Core) * (mot.Joint_Legs and fr(mot.Joint_Legs) or CFrame.identity)
	-- (and how low the body goes, and the furthest it drops or rises in a frame)
	local y = (root.CFrame * fr(mot.Joint_Core)).Y - 601
	low, high = math.min(low, y), math.max(high, y)
	jolt = math.max(jolt, lastY and dt < 0.03 and math.abs(y - lastY) or 0); lastY = y
	for _, s in sides do
		local f, leg = footOf(base, s), legs[s] or {}
		legs[s] = leg
		if f.Y - 601 < 0.02 then
			if not leg.down then leg.down, leg.at, leg.worst = true, f, 0; into.steps += 1 end
			local d = ((f - leg.at) * FLAT).Magnitude
			if d > leg.worst then
				if leg.worst <= 0.1 and d > 0.1 then into.slips += 1 end
				if d > 0.05 and turning and d - (leg.told or 0) > 0.08 then leg.told = d; table.insert(turning.log, string.format("%s %.2f@%.2f", s, d, now - turning.at)) end
				leg.worst = d; into.worst = math.max(into.worst, d)
			end
		elseif f.Y - 601 > 0.04 then leg.down, leg.told = false, nil end
	end
	if turning and now - turning.stop > 1 then
		print(string.format("[CORNER] %d: %.0f deg in %.2f s, peak %.0f deg/s | %d steps, %d slipped, worst %.2f | %s", corners, turning.deg, turning.stop - turning.at, turning.peak, turning.steps, turning.slips, turning.worst, table.concat(turning.log, " ")))
		all.steps += turning.steps; all.slips += turning.slips; all.worst = math.max(all.worst, turning.worst); turning = nil
	end
	if now > (_G.CORNER_FOR or 36) then
		RS:UnbindFromRenderStep("Corner")
		print(string.format("[CORNER] body: %.2f to %.2f over the floor, at most %.2f in a frame", low, high, jolt))
		print(string.format("[CORNER] done %s: corners %d steps, %d slipped, worst %.2f | straights %d steps, %d slipped, worst %.2f", tostring(m:GetAttribute("BossId")), all.steps, all.slips, all.worst, straight.steps, straight.slips, straight.worst))
	end
end)
