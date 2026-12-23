-- client: a body going round a square (_G.BODY, "LabBoss"), 18 s: ways of guessing at PreSimulation where the root will be
-- when the frame is drawn, scored in and out of corners: the mean and the 95th percentile of the error, in studs and in degrees. [GUESS]
local RS = game:GetService("RunService")
local m = workspace:FindFirstChild(_G.BODY or "LabBoss", true)
local root = m.PrimaryPart
local FLAT = Vector3.new(1, 0, 1)
local function yaw(cf) local l = cf.LookVector return math.atan2(-l.X, -l.Z) end
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local H, cur, score = {}, nil, {} -- H: { pre pos, pre yaw, dt, drawn pos, drawn yaw, v }
local function note(kind, name, e) local k = kind .. " " .. name; score[k] = score[k] or {}; table.insert(score[k], e) end
local aheadV
local c1 = RS.PreSimulation:Connect(function(dt)
	local v = root.AssemblyLinearVelocity * FLAT
	aheadV = aheadV and aheadV:Lerp(v, math.min(1, dt * 30)) or v
	cur = { P = root.Position * FLAT, Y = yaw(root.CFrame), Dt = dt, V = v, AV = aheadV, W = root.AssemblyAngularVelocity.Y }
end)
local t0, busy = os.clock(), 0
local c2; c2 = RS.PreRender:Connect(function()
	if not cur then return end
	cur.DP, cur.DY = root.Position * FLAT, yaw(root.CFrame)
	local a, b, c = H[#H], H[#H - 1], H[#H - 2]
	if c then
		local rate = math.abs(wrap(cur.DY - a.DY)) / cur.Dt
		if rate > 0.4 then busy = 12 else busy = math.max(busy - 1, 0) end
		local kind = busy > 0 and "corner" or "straight"
		local dt = cur.Dt
		-- (since last drawn, did it move before PreSimulation?)
		note(kind, "moved between drawn and pre, pos", (cur.P - a.DP).Magnitude); note(kind, "moved between drawn and pre, yaw", math.deg(math.abs(wrap(cur.Y - a.DY))))
		local function pos(n, p) note(kind, "pos " .. n, (p - cur.DP).Magnitude) end
		local function ang(n, y) note(kind, "yaw " .. n, math.deg(math.abs(wrap(y - cur.DY)))) end
		pos("now: smoothed v", cur.P + cur.AV * dt); pos("raw v", cur.P + cur.V * dt)
		pos("last drawn step", cur.P + (a.DP - b.DP) / a.Dt * dt)
		pos("two drawn steps", cur.P + (a.DP - c.DP) / (a.Dt + b.Dt) * dt)
		pos("half raw v half last", cur.P + ((a.DP - b.DP) / a.Dt * 0.5 + cur.V * 0.5) * dt)
		pos("last drawn step + its change", cur.P + ((a.DP - b.DP) / a.Dt * 1.5 - (b.DP - c.DP) / b.Dt * 0.5) * dt)
		ang("now: last pre step", cur.Y + wrap(cur.Y - a.Y) / a.Dt * dt); ang("reported w", cur.Y + cur.W * dt)
		ang("two drawn steps", cur.Y + wrap(a.DY - c.DY) / (a.Dt + b.Dt) * dt)
		ang("none", cur.Y)
		ang("half w half last", cur.Y + (wrap(a.DY - b.DY) / a.Dt * 0.5 + cur.W * 0.5) * dt)
	end
	table.insert(H, cur); if #H > 4 then table.remove(H, 1) end
	cur = nil
	if os.clock() - t0 > 18 then
		c1:Disconnect(); c2:Disconnect()
		local names = {} for k in score do table.insert(names, k) end table.sort(names)
		for _, k in names do local l = score[k]; table.sort(l); local s = 0 for _, e in l do s += e end print(string.format("[GUESS] %-46s mean %.4f  95%% %.4f  most %.4f  (%d)", k, s / #l, l[math.ceil(#l * 0.95)], l[#l], #l)) end
		print("[GUESS] done")
	end
end)
