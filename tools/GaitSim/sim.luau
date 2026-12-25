--[[
	GaitSim: runs the client Gait module OUTSIDE Studio on stand-in rigs and MEASURES the feet.
	(run.sh builds it; needs the official `luau` command-line tool.)

	Each scenario drives the root like the Humanoid would (speed, turn rate, strafe, a jump),
	runs Gait.Body + Gait.Legs every frame, and works out where each foot really ends up from
	the Motor6D maths (Part0 * C0 * Transform * C1:Inverse()), then reports:
	  slips>0.1  share of footfalls whose planted foot moved more than 0.1 studs
	  drift      the most any planted foot moved, in studs
	  sink       the deepest any foot went below the floor (0 = never)
	  hover      the highest a PLANTED foot floated above the floor
	  swingClear the lowest a swinging foot came mid-swing (must stay above 0)
	  jolt       the furthest the body rose or dropped in one frame
	  steps/s    footfalls per second;  heave  how far the body rose/sank

	The rigs are stand-ins with plausible hip positions and leg lengths, not the real part
	geometry (that comes from NightmareAssembler in a live game): this proves the maths, the
	game has to prove the look.
]]
local Gait = require("./Gait")

local ONLY = nil -- { "HeavyK" }: just these rigs
local FPS, JITTER = 60, false
local SNAPS = nil -- (a number: every foot that goes further than that in one frame is printed)
local NANS = 0

local function motor(name, c0)
	return { Name = name, C0 = c0, C1 = CFrame.identity, Transform = CFrame.identity }
end

local RIGS = {
	Biped = { "Biped", "Core=WoodenBody,Head=CrackedSkull,RightArm=ShadowTentacle,LeftArm=RustyClaw,Legs=JellyLegs,Tail=BentMetalTail,Back=PhoenixWings", Vector3.new(0, -2.9, -0.2), { R = Vector3.new(0.8, 0, 0), L = Vector3.new(-0.8, 0, 0) } },
	Heavy = { "Biped", "Core=ObsidianHeart,Head=DragonSkull,RightArm=TitanHammerArm,LeftArm=InfernoGauntlet,Legs=ScrapLegs", Vector3.new(0, -3.2, -0.1), { R = Vector3.new(0.85, 0, 0), L = Vector3.new(-0.85, 0, 0) } },
	Hound = { "Quadruped", "Core=WoodenBody,Head=CrackedSkull,Legs=MangyHoundLegs,Tail=ScorpionTail", Vector3.new(0, -1.75, -0.15), { FR = Vector3.new(1.1, 0, -1), FL = Vector3.new(-1.1, 0, -1), BR = Vector3.new(1.1, 0, 1), BL = Vector3.new(-1.1, 0, 1) } },
	Floater = { "Floating", "Core=WoodenBody,Head=PeeperOrb,RightArm=ShadowTentacle,LeftArm=ShadowTentacle,Legs=DriftingWisp,Back=TinyBatWings", Vector3.new(0, -1, 0), {} },
	Spider = { "Quadruped", "Core=CrystalShell,Head=ElectricJaw,Legs=VenomousSpiderLegs", Vector3.new(1.6, -2.5, 0), { FR = Vector3.new(1, 0, -0.8), FL = Vector3.new(-1, 0, -0.8), BR = Vector3.new(1, 0, 0.8), BL = Vector3.new(-1, 0, 0.8) } },
}

-- the sculpted legs, that bend: the same bodies with the real knee and ankle points
-- (PartDefinitions Limb) and the real soles
local function bends(from, foot, knee, ankle)
	local spec = table.clone(RIGS[from])
	spec[3], spec.Knee, spec.Ankle = foot, knee, ankle
	return spec
end
RIGS.BipedK = bends("Biped", Vector3.new(0, -2.9, -0.2), Vector3.new(0, -1.45, 0), Vector3.new(0, -2.42, 0))
RIGS.PhantomK = bends("Biped", Vector3.new(0, -3.56, -0.1), Vector3.new(0, -1.55, -0.05), Vector3.new(0, -3.06, 0.09))
RIGS.HeavyK = bends("Heavy", Vector3.new(0, -3.33, -0.27), Vector3.new(0, -1.65, 0), Vector3.new(0, -2.92, 0))
RIGS.HoundK = bends("Hound", Vector3.new(0, -1.75, -0.2), Vector3.new(0, -0.74, 0.06), Vector3.new(0, -1.4, -0.07))
RIGS.SpiderK = bends("Spider", Vector3.new(1.6, -2.31, 0), Vector3.new(1.2, 0.79, 0), nil)
-- (a boss on the gait: its own stride, MotionProfiles.Bosses; hips 4.2 under the core's centre)
RIGS.Titan = { "Biped", nil, Vector3.new(0, -5.9, 0), { R = Vector3.new(2.5, -2.7, 0), L = Vector3.new(-2.5, -2.7, 0) }, Knee = Vector3.new(0, -3.1, 0), Ankle = Vector3.new(0, -5.1, 0), Boss = "ScrapTitan" }
RIGS.Beast = { "Quadruped", nil, Vector3.new(0, -6.5, 0), { FR = Vector3.new(3.2, -0.5, -4.2), FL = Vector3.new(-3.2, -0.5, -4.2), BR = Vector3.new(3.2, -0.5, 4.4), BL = Vector3.new(-3.2, -0.5, 4.4) }, Knee = Vector3.new(0, -3, 0), Ankle = Vector3.new(0, -5.6, 0), Boss = "StormBeast" }

local function rig(kind)
	local spec = RIGS[kind]
	local attrs = { Archetype = spec[1], BodyParts = spec[2], FootOffset = spec[3], KneeOffset = spec.Knee, AnkleOffset = spec.Ankle, BossId = spec.Boss }
	local motors = {
		Joint_Core = motor("Joint_Core", CFrame.new(0, 0, 0)),
		Joint_Legs = motor("Joint_Legs", CFrame.new(0, -1.5, 0)),
	}
	for side, at in spec[4] do
		motors["Sub_Legs_" .. side] = motor("Sub_Legs_" .. side, CFrame.new(at))
		if spec.Knee then
			local function m(v)
				return side:sub(-1) == "L" and Vector3.new(-v.X, v.Y, v.Z) or v
			end
			motors["Knee_" .. side] = motor("Knee_" .. side, CFrame.new(m(spec.Knee)))
			if spec.Ankle then
				motors["Ankle_" .. side] = motor("Ankle_" .. side, CFrame.new(m(spec.Ankle) - m(spec.Knee)))
			end
		end
	end
	local humanoid = { FloorMaterial = Enum.Material.Plastic, Health = 100 }
	local model = {
		GetAttribute = function(_, name)
			return attrs[name]
		end,
		FindFirstChildOfClass = function()
			return humanoid
		end,
	}
	humanoid.Parent = model
	local state = { model = model, motors = motors, seed = 1.3, walkPhase = 0 }
	local root = { CFrame = CFrame.new(0, 5, 0), Position = Vector3.new(0, 5, 0), Anchored = false, AssemblyLinearVelocity = Vector3.zero, AssemblyAngularVelocity = Vector3.zero }
	return state, root, humanoid
end

local function footWorld(state, root, leg)
	local m = state.motors
	local core = m.Joint_Core.C0 * m.Joint_Core.Transform * m.Joint_Core.C1:Inverse()
	local legs = core * (m.Joint_Legs.C0 * m.Joint_Legs.Transform * m.Joint_Legs.C1:Inverse())
	local hip = root.CFrame * legs * leg.sub.C0 * leg.sub.Transform
	local k = leg.knee
	if k and k.ankle and leg.sole then -- (and the ankle, to the middle of the sole: as high as the ankle is off its place)
		local at = hip * k.motor.C0 * k.motor.Transform * k.ankle.C0 * k.ankle.Transform * leg.square:Inverse() * leg.sole
		return at - Vector3.new(0, leg.sole.Y, 0)
	end
	if k then -- (through the bent knee, to the claw or the ankle)
		return hip * k.motor.C0 * k.motor.Transform * k.shin
	end
	return hip * leg.rest
end

local function isNaN(cf)
	local p = cf.Position
	return p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z or cf.r[1][1] ~= cf.r[1][1]
end

-- drive(t) -> forward speed (studs/s), yaw rate (rad/s), strafe speed, vertical speed, airborne
local function run(kind, label, duration, drive)
	local state, root, humanoid = rig(kind)
	local dt, t = 1 / FPS, 0
	local seed = 7
	local yaw = 0
	local pos = Vector3.new(0, 5, 0)
	local s = { drift = 0, sink = 0, hover = 0, clear = math.huge, steps = 0, slips = 0, low = math.huge, high = -math.huge, touches = 0, skims = 0 }
	local plantedAt, wasPlanted, slipped, byHeight = {}, {}, {}, {}
	local lastY, jolt = nil, 0 -- (the furthest the body rises or drops in one frame)
	local lastFoot, snap = {}, 0 -- (the furthest a foot goes in one frame over what the body and a brisk swing carry it)
	for _ = 1, 30 do -- (stand a moment first)
		Gait.Body(state, root, dt, t, { stance = 0 }, nil)
		t += dt
	end
	while t < duration + 0.5 do
		local speed, yawRate, strafe, vy, air = drive(t - 0.5)
		local rot = CFrame.Angles(0, yaw, 0)
		local worldVel = rot:VectorToWorldSpace(Vector3.new(strafe or 0, 0, -speed)) + Vector3.new(0, vy or 0, 0)
		-- (as live: the gait runs first, then physics moves the body on before the frame is drawn
		-- and the feet are seen)
		root.CFrame, root.Position = CFrame.new(pos) * rot, pos
		-- (a replicated body: the client sees its velocity off by up to a quarter, frame to frame)
		root.AssemblyLinearVelocity = VNOISE and worldVel * ({ 0.75, 1, 1.25, 1, 1 })[1 + math.floor(t * 997) % 5] or worldVel
		root.AssemblyAngularVelocity = Vector3.new(0, yawRate or 0, 0)
		humanoid.FloorMaterial = air and Enum.Material.Air or Enum.Material.Plastic

		-- (a boss is moved by the server and drawn where its gait has it: NightmareAnimator settleRoot)
		local boss = state.model:GetAttribute("BossId") ~= nil
		local out = Gait.Body(state, root, dt, t, { stance = 0, follow = boss }, nil)
		-- (LEAN: what the animator layers on after the gait, e.g. the fight stance's crouch and lean)
		state.motors.Joint_Core.Transform = LEAN and CFrame.new(0, -0.25, 0) * out.core * CFrame.Angles(-0.033, 0, -0.06) or out.core
		-- (the Storm Beast is laid low over its feet: BossMotion, which tells the gait by how much)
		if state.model:GetAttribute("BossId") == "StormBeast" then
			local low = 0.35 + 0.35 * out.moveFrac
			state.gait.stoop = low
			state.motors.Joint_Core.Transform *= CFrame.new(0, -low, 0)
		end
		state.motors.Joint_Legs.Transform = out.legsRoot
		Gait.Legs(state, nil, nil, t)
		yaw += (yawRate or 0) * dt
		rot = CFrame.Angles(0, yaw, 0)
		pos += Vector3.new(worldVel.X, air and worldVel.Y or 0, worldVel.Z) * dt
		root.CFrame = CFrame.new(pos) * rot
		local drawn = root
		if boss and state.gait.rootCF then
			local at = state.gait.rootCF
			drawn = { CFrame = CFrame.new(at.Position.X, pos.Y, at.Position.Z) * at.Rotation }
		end
		for key, v in out do -- (every value the animator is handed, not just the legs)
			if (type(v) == "number" and v ~= v) or (type(v) == "table" and v.r and isNaN(v)) then
				NANS += 1
				print("NaN in out." .. key)
			end
		end
		for _, m in state.motors do
			if isNaN(m.Transform) then
				NANS += 1
			end
		end

		local bodyY = state.motors.Joint_Core.Transform.Y
		if lastY and dt < 0.03 and t > 0.6 and not air then
			jolt = math.max(jolt, math.abs(bodyY - lastY))
		end
		lastY = bodyY
		local g = state.gait
		s.low, s.high = math.min(s.low, g.heave + g.dip), math.max(s.high, g.heave + g.dip)
		if air then
			wasPlanted, byHeight = {}, {}
		elseif t > 0.6 then
			for _, leg in g.legs or {} do
				local f = footWorld(state, drawn, leg)
				local h = f.Y - (root.CFrame.Y + leg.floor)
				if lastFoot[leg] and dt < 0.03 then
					local jump = Vector3.new(f.X - lastFoot[leg].X, 0, f.Z - lastFoot[leg].Z).Magnitude
					if SNAPS and jump > SNAPS then
						print(string.format("   snap %s %.2f at %.2f s: planted %s s %.2f forced %s waitBeat %s u %.2f", leg.side, jump, t - 0.5, tostring(leg.planted), leg.s or -1, tostring(leg.forced), tostring(leg.waitBeat), g.phase))
					end
					snap = math.max(snap, jump)
				end
				lastFoot[leg] = f
				s.sink = math.min(s.sink, h)
				-- as the game test sees it: a foot touching the floor (within 0.02) counts as down, however
				-- the gait labels it (catches a foot skimming the floor at the end of a swing)
				local e = byHeight[leg]
				if h < 0.02 then
					if not e then
						byHeight[leg] = { at = f, worst = 0 }
						s.touches += 1
					else
						local d = Vector3.new(f.X - e.at.X, 0, f.Z - e.at.Z).Magnitude
						if e.worst <= 0.1 and d > 0.1 then
							s.skims += 1
						end
						e.worst = math.max(e.worst, d)
					end
				elseif h > 0.04 then
					byHeight[leg] = nil
				end
				if leg.planted then
					s.hover = math.max(s.hover, h)
					if not wasPlanted[leg] then
						plantedAt[leg], slipped[leg] = f, false
						s.steps += 1
					else
						local d = Vector3.new(f.X - plantedAt[leg].X, 0, f.Z - plantedAt[leg].Z).Magnitude
						s.drift = math.max(s.drift, d)
						if d > 0.1 and not slipped[leg] then
							slipped[leg] = true
							s.slips += 1
						end
					end
				elseif leg.s > 0.3 and leg.s < 0.7 then
					s.clear = math.min(s.clear, h)
				end
				wasPlanted[leg] = leg.planted
			end
		end
		t += dt
		if JITTER then -- uneven frames, with the odd 0.1 s hitch
			seed = (seed * 1103515245 + 12345) % 2147483648
			dt = (seed % 100 < 5) and 0.1 or (1 / 60 + (seed % 7) / 1000)
		end
	end
	print(string.format("%-7s %-28s slips>0.1 %3d%%  by-height %3d%%  drift %.3f  sink %.3f  hover %.3f  swingClear %s  steps/s %5.2f  heave %.2f..%.2f  quickest %.2f  jolt %.2f",
		kind, label, math.floor(100 * s.slips / math.max(s.steps, 1) + 0.5), math.floor(100 * s.skims / math.max(s.touches, 1) + 0.5), s.drift, s.sink, s.hover,
		s.clear == math.huge and "  -  " or string.format("%.3f", s.clear), s.steps / duration, s.low, s.high, snap, jolt))
end

local function const(speed, yawRate, strafe)
	return function()
		return speed, yawRate or 0, strafe or 0, 0, false
	end
end
local function jump(t)
	if t > 0.3 and t < 1.0 then
		return 6, 0, 0, 60 - (t - 0.3) * 171, true
	end
	return 6, 0, 0, 0, false
end
local function startStop(t)
	if t < 1.5 then
		return 16 * math.clamp(t / 1.5, 0, 1), 0, 0, 0, false
	elseif t < 2.5 then
		return 16, 0, 0, 0, false
	end
	return math.max(0, 16 - (t - 2.5) * 40), 0, 0, 0, false
end

print("== 60 fps (studs)")
for _, kind in ONLY or { "Biped", "Heavy", "Hound", "Spider", "Floater", "BipedK", "PhantomK", "HeavyK", "HoundK", "SpiderK" } do
	run(kind, "stand", 3, const(0))
	run(kind, "walk 6", 3, const(6))
	run(kind, "run 15", 3, const(15))
	run(kind, "sprint 22", 2, const(22))
	run(kind, "speed up to 16, then stop", 4, startStop)
	run(kind, "turn on the spot 3 rad/s", 2, const(0, 3))
	run(kind, "turn on the spot 5 rad/s", 2, const(0, 5))
	run(kind, "turn on the spot 12 rad/s", 1, const(0, 12))
	run(kind, "circle 8 studs/s 1.2 rad/s", 3, const(8, 1.2))
	run(kind, "backpedal 5", 2, const(-5))
	run(kind, "strafe right 6", 2, const(0, 0, 6))
	run(kind, "jump, land at -60", 2, jump)
end
-- a boss hunting round a square: every 1.8 s where it is going swings 90 degrees; it walks that way at once and comes
-- round to face it as Bosses/Turning brings it (rate in deg/s), slowed while it is still turned away
local function corners(speed, rate)
	local yaw, spin, goal, nextAt, last = 0, 0, 0, 1, nil
	rate = math.rad(rate)
	return function(t)
		local dt = last and math.max(t - last, 0) or 0
		last = t
		yaw += spin * dt
		if t >= nextAt then
			goal += math.pi / 2
			nextAt += 1.8
		end
		local off = goal - yaw
		local gather = rate / 0.22
		local want = math.sign(off) * math.min(rate, math.sqrt(2 * gather * math.abs(off)) * 0.9)
		spin += math.clamp(want - spin, -gather / FPS, gather / FPS)
		local pace = speed * (0.35 + 0.65 * math.max(math.cos(off), 0))
		-- (its way in the world, in its own frame)
		return pace * math.cos(off), spin, -pace * math.sin(off), 0, false
	end
end
if not ONLY or table.find(ONLY, "Titan") then
	run("Titan", "corners at 9, 150 deg/s", 9, corners(9, 150))
	run("Titan", "corners at 12, 188 deg/s", 9, corners(12.15, 188))
	run("Titan", "stand", 3, const(0))
	run("Titan", "walk 9", 6, const(9))
	run("Titan", "overdrive 12", 6, const(12.15))
	run("Titan", "speed up to 12, then stop", 4, function(t)
		return t < 2.5 and 12 * math.clamp(t, 0, 1) or math.max(0, 12 - (t - 2.5) * 40), 0, 0, 0, false
	end)
	run("Titan", "turn on the spot 1.5 rad/s", 4, const(0, 1.5))
	run("Titan", "turn on the spot 3 rad/s", 3, const(0, 3))
	run("Titan", "circle 9 studs/s 0.6 rad/s", 5, const(9, 0.6))
	run("Titan", "backpedal 5", 4, const(-5))
	run("Titan", "strafe right 6", 4, const(0, 0, 6))
	run("Titan", "leap", 2, jump)
end
if not ONLY or table.find(ONLY, "Beast") then
	run("Beast", "corners at 15, 230 deg/s", 9, corners(15, 230))
	run("Beast", "corners at 20, 288 deg/s", 9, corners(20, 288))
	run("Beast", "stalk 7", 5, const(7))
	run("Beast", "lope 15", 5, const(15))
	run("Beast", "bound 19.5", 5, const(19.5))
	run("Beast", "speed up to 19, then stop", 4, function(t)
		return t < 2.5 and 19 * math.clamp(t, 0, 1) or math.max(0, 19 - (t - 2.5) * 40), 0, 0, 0, false
	end)
	run("Beast", "turn on the spot 1.5 rad/s", 4, const(0, 1.5))
	run("Beast", "turn on the spot 4 rad/s", 3, const(0, 4))
	run("Beast", "circle 15 studs/s 0.8 rad/s", 5, const(15, 0.8))
	run("Beast", "backpedal 5", 4, const(-5))
	run("Beast", "strafe right 6", 4, const(0, 0, 6))
end
for _, mode in { { "30 fps", 30, false }, { "144 fps", 144, false }, { "uneven frames + hitches", 60, true }, { "replicated (noisy velocity)", 60, false, true }, { "fight-stance lean layered on top", 60, false, false, true } } do
	FPS, JITTER, VNOISE, LEAN = mode[2], mode[3], mode[4], mode[5]
	print("== " .. mode[1])
	for _, kind in ONLY or { "Biped", "Heavy", "Hound", "Spider", "Floater", "BipedK", "PhantomK", "HeavyK", "HoundK", "SpiderK" } do
		run(kind, "walk 6", 2, const(6))
		run(kind, "sprint 22", 2, const(22))
		run(kind, "circle", 2, const(8, 1.2))
		run(kind, "jump", 2, jump)
	end
end
print("frames with NaN:", NANS)
