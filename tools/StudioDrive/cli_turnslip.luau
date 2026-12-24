-- client: through srv_turns.luau: footfalls and slides over 0.1 for each kind of turn, and for each slide the frame the foot
-- moved most in: how far, frames since it landed, the yaw the body turned in that frame and the one before, how far it
-- moved, and how much of the leg's length was used (1 = straight). [TURN]
local P, RS = game.Players.LocalPlayer, game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart; if not m or (r and r.Position.Y > 500) then m = x end end end
local root, mot = m.PrimaryPart, {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot, kneeAt, ankleAt = m:GetAttribute("FootOffset"), m:GetAttribute("KneeOffset"), m:GetAttribute("AnkleOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local length = kneeAt and ((ankleAt or foot) - kneeAt).Magnitude + kneeAt.Magnitude or foot.Magnitude
local function legOf(base, s)
	local function side(v) return s:sub(-1) == "L" and Vector3.new(-v.X, v.Y, v.Z) or v end
	local hip = base * fr(mot["Sub_Legs_" .. s])
	local f, from, ankle = hip, Vector3.zero, nil
	if mot["Knee_" .. s] then f *= fr(mot["Knee_" .. s]); from = side(kneeAt) end
	if mot["Ankle_" .. s] then ankle = f:PointToWorldSpace(side(ankleAt) - from) f *= fr(mot["Ankle_" .. s]); from = side(ankleAt) end
	local at = f:PointToWorldSpace(side(foot) - from)
	return at, ((ankle or at) - hip.Position).Magnitude / length
end
local stats, legs, prevYaw, prevAt, yaw1, shown = {}, {}, nil, nil, 0, 0
if _G.TS then RS:UnbindFromRenderStep("TurnSlip") end _G.TS = true
RS:BindToRenderStep("TurnSlip", Enum.RenderPriority.Last.Value + 50, function(dt)
	local mode = m:GetAttribute("TurnMode")
	if not mode or (mode == "done" and not next(stats)) then return end -- (done: the last run's)
	if mode == "done" then
		RS:UnbindFromRenderStep("TurnSlip") _G.TS = nil
		local all, bad = 0, 0
		for k, s in stats do all += s.n bad += s.bad print(string.format("[TURN] %s: %d of %d slid over 0.1 (%d%%), worst %.2f, mean slide %.3f", k, s.bad, s.n, 100 * s.bad / math.max(s.n, 1), s.worst, s.sum / math.max(s.n, 1))) end
		print(string.format("[TURN] all: %d of %d (%.1f%%)", bad, all, 100 * bad / math.max(all, 1))) print("[TURN] done")
		return
	end
	local st = stats[mode] or { n = 0, bad = 0, worst = 0, sum = 0 } stats[mode] = st
	local look = root.CFrame.LookVector
	local yaw = prevYaw and math.deg(math.atan2(prevYaw.Z * look.X - prevYaw.X * look.Z, prevYaw.X * look.X + prevYaw.Z * look.Z)) or 0
	local went = prevAt and flat(root.Position - prevAt).Magnitude or 0
	local base = root.CFrame * fr(mot.Joint_Core) * (mot.Joint_Legs and fr(mot.Joint_Legs) or CFrame.identity)
	for _, s in { "R", "L", "FR", "FL", "BR", "BL" } do if mot["Sub_Legs_" .. s] then
		local leg = legs[s] or {} legs[s] = leg
		local f, used = legOf(base, s)
		local up = f.Y - 601
		-- (_G.TURN_ROWS: the last frames of every slide too, and two after it: the foot's step across and along the body, its
		-- height, how far the body moved and turned, the other foot's height)
		leg.rows = leg.rows or {}
		if leg.was then
			local d = root.CFrame:VectorToObjectSpace(f - leg.was)
			table.insert(leg.rows, string.format("%.2f,%.2f^%.3f b%.2f y%.0f %.0fms", d.X, -d.Z, up, went, yaw, dt * 1000))
			if #leg.rows > 7 then table.remove(leg.rows, 1) end
		end
		leg.was = f
		if leg.tell then leg.tell -= 1 if leg.tell == 0 then leg.tell = nil print("[TURN]   " .. s .. " " .. table.concat(leg.rows, " | ")) end end
		if up < 0.02 then
			if not leg.at then leg.at, leg.st, leg.worst, leg.age, leg.step, leg.note, leg.last = f, st, 0, 0, 0, "", f end
			leg.age += 1
			local d, step = flat(f - leg.at).Magnitude, flat(f - leg.last).Magnitude
			leg.worst = math.max(leg.worst, d)
			if step > leg.step then
				leg.step = step
				leg.note = string.format("%.2f in one frame, %d frames down: yaw %.0f then %.0f deg, moved %.2f, dt %.0f ms, leg %.3f, up %.3f", step, leg.age, yaw1, yaw, went, dt * 1000, used, up)
			end
			leg.last = f
		elseif up > 0.04 and leg.at then
			local s0 = leg.st
			s0.n += 1 s0.sum += leg.worst s0.worst = math.max(s0.worst, leg.worst)
			if leg.worst > 0.1 then s0.bad += 1
				if shown < (_G.TURN_N or 16) then shown += 1 if _G.TURN_ROWS then leg.tell = 2 end print(string.format("[TURN] %s %s slid %.2f in %d frames; %s", mode, s, leg.worst, leg.age, leg.note)) end end
			leg.at = nil
		end
	end end
	prevYaw, prevAt, yaw1 = look, root.Position, yaw
end)
