--[[
	Gait  (ModuleScript, client)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/Gait

	HOW A PLAYER'S NIGHTMARE STANDS, BREATHES AND MOVES ACROSS THE GROUND (bosses have their
	own: BossMotion). Driven by how the body is really moving and what it's built from
	(MotionProfiles: its bulk, its body plan's gaits).

	FEET THAT STAY PLANTED. Every leg is a rigid limb from the hip (NightmareAssembler records
	its length and where its foot sits). A foot on the ground is locked to its spot in the
	world until it lifts; the body rises over it and falls past it (the inverted pendulum of a
	real walk), and the leg is aimed at that spot every frame (Legs, after every other layer
	has moved the body). So feet never slide and never sink into the floor, whatever the
	clips, the stance or the hit reactions do to the body above them.

	  * The stride is driven by DISTANCE, not time: one cycle per stride length, so the
	    feet keep pace with the ground at every speed. Turning on the spot steps too.
	  * Gaits blend by speed (walk -> run -> sprint; four legs: walk -> trot -> gallop),
	    every number between them interpolated: no pops between cycles.
	  * Swinging feet travel to where the body will be half a stance later, and clear the
	    floor (a rigid leg swings out round the side if it can't clear it any other way).
	  * Standing still it settles: a foot left out of place takes a step back under it.
	  * A foot stretched past its reach comes up and steps (after a lunge, a shove).
	  * In the air the legs let go (tucked rising, reaching down falling); landing sinks
	    the body into the floor by how hard it came down.

	THE BODY ABOVE: leans into acceleration and rocks back braking, banks into turns, the
	shoulders counter the hips, the arms drive in time with the legs (elbows bending as it
	runs), the head stays level and leads turns; standing, it breathes and shifts its weight,
	and glances about (a light body twitchy and quick, a heavy one slow).

	FOLLOW-THROUGH: the tail lags turns and bounces with each step, wings beat by how it's
	moving, a tentacle arm curls on its own and whips behind its arm, a jaw hangs and pants.

	Body(state, root, dt, now, ctx) -> out   early in the frame: decides feet, body, arms
	Legs(state, skip, fade, now)             last in the frame: aims the legs at the feet
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MotionProfiles = require(Shared:WaitForChild("MotionProfiles"))

local Gait = {}

local sin, cos, abs, sqrt, min, max = math.sin, math.cos, math.abs, math.sqrt, math.min, math.max
local clamp, rad, pi, acos = math.clamp, math.rad, math.pi, math.acos
local TAU = 2 * pi

local LEG_NAMES = { Biped = { "R", "L" }, Quadruped = { "FR", "FL", "BR", "BL" } }
local STEP_MARKER = { R = "StepR", L = "StepL", FR = "StepR", BR = "StepR", FL = "StepL", BL = "StepL" }
local DEFAULT_LEG = { Biped = 3.0, Quadruped = 2.0 }

local function smooth(p: number): number
	p = clamp(p, 0, 1)
	return p * p * (3 - 2 * p)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- a damped spring step: returns the new value and velocity (in small steps, so a stiff spring
-- stays stable on a slow frame)
local SUBSTEP = 1 / 120
local function spring(x: number, v: number, target: number, k: number, damping: number, dt: number): (number, number)
	local steps = math.max(1, math.ceil(dt / SUBSTEP))
	local h = dt / steps
	for _ = 1, steps do
		v += ((target - x) * k - v * damping) * h
		x += v * h
	end
	return x, v
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

------------------------------------------------------------------------------------------
-- The body's profile (once per model)
------------------------------------------------------------------------------------------
local function profileOf(state)
	local g = state.gait
	if g then
		return g
	end
	local model = state.model
	local parts = MotionProfiles.ParseParts(model:GetAttribute("BodyParts"))
	local archetype = model:GetAttribute("Archetype") or "Biped"
	local bulk = MotionProfiles.BulkOf(parts)
	local wing = parts.Back and MotionProfiles.Wings[parts.Back]
	g = {
		archetype = archetype,
		floating = archetype == "Floating",
		bulk = bulk,
		parts = parts,
		rng = Random.new(),
		phase = 0,
		legs = nil, -- (built once the leg joints are there)
		prevVel = Vector3.zero,
		accel = Vector3.zero,
		lean = 0, leanV = 0,
		bank = 0, bankV = 0,
		heave = 0, heaveV = 0,
		dip = 0, dipV = 0,
		armR = 0, armRV = 0, armL = 0, armLV = 0,
		lastArmR = 0, lastArmL = 0,
		curlR = 0, curlRV = 0, curlL = 0, curlLV = 0,
		headYaw = 0, headYawV = 0,
		glance = 0, nextGlance = 0,
		tailYaw = 0, tailYawV = 0, tailPitch = 0, tailPitchV = 0,
		wispPitch = 0, wispPitchV = 0, wispRoll = 0, wispRollV = 0,
		jaw = 0, jawV = 0,
		airTime = 0,
		airborne = false,
		lastVy = 0,
		flightT = 0,
		flightHeave = 0,
		lastStep = 0,
		wingRate = wing and wing.Rate or 6,
		wingSpread = rad(wing and wing.Spread or 24),
		tentacleR = parts.RightArm == "ShadowTentacle",
		tentacleL = parts.LeftArm == "ShadowTentacle",
		seed = state.seed or 0,
	}
	-- heavier bodies are slower to move and slower to settle
	g.armK = lerp(170, 45, bulk)
	g.leanK = lerp(70, 28, bulk)
	state.gait = g
	return g
end

-- the frame of a Motor6D's Part1 in its Part0's frame
local function jointFrame(motor: Motor6D, transform: CFrame?): CFrame
	return motor.C0 * (transform or motor.Transform) * motor.C1:Inverse()
end

-- A leg's hip joint frame in the ROOT's frame, for a given core transform.
local function hipFrame(motors, sub: Motor6D, coreT: CFrame, legsT: CFrame?): CFrame
	local core = jointFrame(motors.Joint_Core, coreT)
	local legsJoint = motors.Joint_Legs
	local legs = legsJoint and core * jointFrame(legsJoint, legsT) or core
	return legs * sub.C0
end

local function buildLegs(state, g)
	local motors = state.motors
	if not motors.Joint_Core then
		return nil
	end
	local names = LEG_NAMES[g.archetype]
	if not names then
		return nil
	end
	local model = state.model
	local footRight = model:GetAttribute("FootOffset")
	local L = model:GetAttribute("LegLength") or DEFAULT_LEG[g.archetype] or 3
	if typeof(footRight) ~= "Vector3" or footRight.Magnitude < 0.3 then
		footRight = Vector3.new(0, -L, 0)
	end
	local legs = {}
	local radius = 0
	for _, side in names do
		local sub = motors["Sub_Legs_" .. side]
		if sub then
			local left = side:sub(-1) == "L"
			local rest = left and Vector3.new(-footRight.X, footRight.Y, footRight.Z) or footRight
			local hip = hipFrame(motors, sub, CFrame.identity, CFrame.identity)
			local foot = hip:PointToWorldSpace(rest) -- (root frame)
			table.insert(legs, {
				side = side,
				sub = sub,
				name = sub.Name,
				rest = rest, -- the foot in the hip joint's frame, standing
				restDir = rest.Unit,
				L = rest.Magnitude,
				neutral = Vector3.new(foot.X, 0, foot.Z), -- where the foot stands (root frame)
				floor = foot.Y, -- the floor under the feet (root frame)
				out = left and -1 or 1, -- which way is "outward" for this leg
				planted = true,
				world = nil, -- planted: the spot on the ground (world X/Z)
				liftWorld = nil,
				s = 0,
				swingTime = 0.3,
				forced = false,
				pos = Vector3.new(foot.X, foot.Y, foot.Z),
			})
			radius = max(radius, Vector3.new(foot.X, 0, foot.Z).Magnitude)
		end
	end
	if #legs == 0 then
		return nil
	end
	g.legs = legs
	g.hipRadius = max(radius, 0.5)
	g.L = legs[1].L
	return legs
end

-- the gait at this speed: every number blended between the two gaits around it
local blended = { Offsets = {} }
local function gaitAt(list, speed: number)
	local a, b, t = list[1], list[1], 0
	if speed > list[1].Speed then
		a, b, t = list[#list], list[#list], 0
		for i = 1, #list - 1 do
			if speed <= list[i + 1].Speed then
				a, b = list[i], list[i + 1]
				t = smooth((speed - a.Speed) / (b.Speed - a.Speed))
				break
			end
		end
	end
	for _, field in { "Swing", "Duty", "Lift", "Lean", "ArmSwing", "Elbow", "Twist", "Bank", "Spine" } do
		blended[field] = lerp(a[field] or 0, b[field] or 0, t)
	end
	for side, offset in a.Offsets do
		blended.Offsets[side] = lerp(offset, b.Offsets[side] or offset, t)
	end
	return blended
end

local function toRoot(rootCF: CFrame, world: Vector3, y: number): Vector3
	local p = rootCF:PointToObjectSpace(Vector3.new(world.X, rootCF.Position.Y, world.Z))
	return Vector3.new(p.X, y, p.Z)
end

local function toWorld(rootCF: CFrame, rootPoint: Vector3): Vector3
	local p = rootCF:PointToWorldSpace(rootPoint)
	return Vector3.new(p.X, 0, p.Z)
end

------------------------------------------------------------------------------------------
-- Body: decide the feet, move the body over them (called early each frame)
------------------------------------------------------------------------------------------
local out = {}

function Gait.Body(state, root: BasePart, dt: number, now: number, ctx, markerEvent)
	local g = profileOf(state)
	local model, motors = state.model, state.motors
	dt = min(dt, 1 / 20)
	local bulk = g.bulk
	local rootCF = root.CFrame

	-- how the body is really moving
	local velocity = root.AssemblyLinearVelocity
	local vLocal = rootCF:VectorToObjectSpace(velocity)
	local planar = flat(vLocal)
	local speed = planar.Magnitude
	local yawRate = root.AssemblyAngularVelocity.Y
	g.accel = g.accel:Lerp((vLocal - g.prevVel) / dt, min(1, dt * 8))
	g.prevVel = vLocal

	-- in the air? (a moment's grace, so a step down a kerb isn't a fall)
	local humanoid = g.humanoid
	if not humanoid or humanoid.Parent ~= model then
		humanoid = model:FindFirstChildOfClass("Humanoid")
		g.humanoid = humanoid
	end
	local offGround = not g.floating and humanoid ~= nil and humanoid.FloorMaterial == Enum.Material.Air
	g.airTime = offGround and g.airTime + dt or 0
	local airborne = g.airTime > 0.1
	local landed = g.airborne and not airborne
	g.airborne = airborne

	local legs = g.legs or (not g.floating and buildLegs(state, g)) or nil
	local idleW = 1 - clamp(speed / 3, 0, 1)
	local stance = ctx.stance or 0

	-- LANDING: the body drops into the floor by how hard it came down
	if landed then
		local impact = -g.lastVy
		if impact > 10 then
			g.dipV -= min(impact, 130) * lerp(0.012, 0.026, bulk)
			g.jawV -= min(impact, 130) * 0.02
			if impact > 45 and markerEvent then
				markerEvent:Fire(model, "Gait", "Land")
			end
		end
		for _, leg in legs or {} do
			leg.planted, leg.forced = true, false
			leg.world = toWorld(rootCF, leg.neutral)
		end
	end
	g.lastVy = velocity.Y

	------------------------------------------------------------------ the gait
	local list = MotionProfiles.Gaits[g.archetype]
	local p = list and gaitAt(list, speed) or nil
	local walkSpeed = list and list[1].Speed or 6
	local moveFrac = clamp(speed / walkSpeed, 0, 1)
	local runBlend = list and list[2] and smooth((speed - list[1].Speed) / (list[2].Speed - list[1].Speed)) or 0

	local swingDeg = p and p.Swing * (1 - 0.2 * bulk) or 0
	local duty = p and p.Duty or 0.6
	local L = g.L or DEFAULT_LEG[g.archetype] or 3
	local half = L * sin(rad(swingDeg)) * clamp(speed / walkSpeed, 0.35, 1) -- half a stance's travel
	local strideLen = max(2 * half / duty, 0.5)
	local effective = max(speed, abs(yawRate) * (g.hipRadius or 1))
	local moving = legs ~= nil and effective > MotionProfiles.MinSpeed and not airborne
	if moving then
		g.phase = (g.phase + dt * effective / strideLen) % 1
	end
	local stanceTime = duty * strideLen / max(effective, 0.1)
	local swingTime = (1 - duty) * strideLen / max(effective, 0.1)
	local lift = (p and p.Lift or 0.2) * (1 - 0.35 * bulk) * (0.4 + 0.6 * moveFrac)

	------------------------------------------------------------------ the feet
	local anySwinging = false
	if legs then
		for _, leg in legs do
			if not leg.planted then
				anySwinging = true
			end
		end
		for _, leg in legs do
			-- where this foot belongs under the body (a fighting stance staggers the feet:
			-- lead foot forward, rear foot back and out)
			local neutral = leg.neutral
			if stance > 0.01 and g.archetype == "Biped" then
				local lead = leg.side == "L" and -1 or 1
				neutral += Vector3.new(0.12 * leg.out * stance, 0, 0.45 * lead * stance)
			end
			-- the hip's own velocity (turning on the spot moves the hips round)
			local hipVel = planar + Vector3.new(yawRate * neutral.Z, 0, -yawRate * neutral.X)
			local target = neutral + hipVel * (stanceTime / 2)
			if target.Magnitude > neutral.Magnitude + L * MotionProfiles.MaxReach then
				target = neutral + (target - neutral).Unit * L * 0.8
			end

			local foot = leg.world and toRoot(rootCF, leg.world, leg.floor) or Vector3.new(neutral.X, leg.floor, neutral.Z)
			-- teleported, respawned, flung: start again standing
			if not leg.world or (flat(foot) - neutral).Magnitude > L * 3 then
				leg.world = toWorld(rootCF, neutral)
				leg.planted, leg.forced = true, false
				foot = Vector3.new(neutral.X, leg.floor, neutral.Z)
			end

			local function liftOff(time: number, forced: boolean)
				leg.planted = false
				leg.liftWorld = leg.world
				leg.s = 0
				leg.swingTime = max(time, 0.12)
				leg.forced = forced
				anySwinging = true
			end
			local function touchDown(at: Vector3)
				leg.planted = true
				leg.forced = false
				leg.world = toWorld(rootCF, Vector3.new(at.X, 0, at.Z))
				if markerEvent and stance < 0.5 and now - g.lastStep > 0.12 and ((bulk > 0.55 and speed > 4) or speed > 17) then
					g.lastStep = now
					markerEvent:Fire(model, "Gait", STEP_MARKER[leg.side])
				end
			end

			if airborne then
				leg.planted = false
				leg.forced = false
				-- rising: legs drawn up and back; falling: reaching down for the floor
				local rising = velocity.Y > 0
				local tuck = rising and Vector3.new(0, 0.28 * L, 0.18 * L) or Vector3.new(0, 0.05 * L, -0.12 * L)
				local want = Vector3.new(neutral.X, leg.floor, neutral.Z) + tuck
				leg.pos = leg.pos:Lerp(want, min(1, dt * 10))
				leg.world = toWorld(rootCF, Vector3.new(leg.pos.X, 0, leg.pos.Z))
				continue
			end

			if leg.planted then
				local reach = (flat(foot) - neutral).Magnitude
				if reach > L * MotionProfiles.MaxReach then
					liftOff(0.22 * (1 + 0.4 * bulk), true) -- stretched too far: step
				elseif moving and not leg.forced and p then
					local u = (g.phase + (p.Offsets[leg.side] or 0)) % 1
					if u >= duty then
						liftOff(swingTime, false)
						leg.s = (u - duty) / (1 - duty)
					end
				elseif not moving and not anySwinging and (flat(foot) - neutral).Magnitude > MotionProfiles.SettleStep then
					liftOff(0.26 * (1 + 0.5 * bulk), true) -- standing: put that foot back under it
				end
			end

			if leg.planted then
				leg.pos = foot
			else
				-- swinging: from where it lifted to where the body will be, clearing the floor
				if moving and not leg.forced and p then
					local u = (g.phase + (p.Offsets[leg.side] or 0)) % 1
					if u < duty then
						leg.s = 1
					else
						leg.s = max(leg.s, (u - duty) / (1 - duty))
					end
				else
					leg.s = min(1, leg.s + dt / leg.swingTime)
				end
				local goal = (moving and not leg.forced) and target or neutral
				local from = leg.liftWorld and toRoot(rootCF, leg.liftWorld, leg.floor) or foot
				local k = smooth(leg.s)
				local at = from:Lerp(Vector3.new(goal.X, leg.floor, goal.Z), k)
				leg.pos = at + Vector3.new(0, lift * sin(pi * leg.s) * (leg.forced and 1.2 or 1), 0)
				if leg.s >= 1 then
					touchDown(at)
					leg.pos = Vector3.new(at.X, leg.floor, at.Z)
				end
			end
		end
	end

	------------------------------------------------------------------ the body over them
	local idle = MotionProfiles.Idle
	local breathRate = MotionProfiles.Lerp(idle.BreathRate, bulk)
	local breath = sin(now * TAU * breathRate + g.seed)
	local sway = sin(now * TAU * MotionProfiles.Lerp(idle.SwayRate, bulk) + g.seed * 1.7) * MotionProfiles.Lerp(idle.Sway, bulk) * idleW * (1 - stance)

	-- lean into acceleration and the gait, rock back braking (+ forward)
	local leanTarget = rad(p and p.Lean or 0) * moveFrac * (1 - 0.3 * bulk) * (1 - 0.7 * stance) + clamp(-g.accel.Z * 0.01, -0.22, 0.22) * (1 - 0.4 * bulk)
	if g.floating then
		leanTarget = 0.28 * clamp(speed / 16, 0, 1) + clamp(-g.accel.Z * 0.012, -0.2, 0.2)
	end
	g.lean, g.leanV = spring(g.lean, g.leanV, leanTarget, g.leanK, 2 * sqrt(g.leanK) * 0.75, dt)
	-- bank into turns (turning left = +yawRate = lean left = +roll)
	local bankDeg = p and p.Bank or (g.floating and 18 or 8)
	local bankTarget = rad(bankDeg) * clamp(yawRate * speed / 40, -1, 1) * (1 - 0.3 * bulk)
	g.bank, g.bankV = spring(g.bank, g.bankV, bankTarget, g.leanK, 2 * sqrt(g.leanK) * 0.8, dt)

	-- how far forward each side's foot is (-1 back .. +1 forward), for the arms and the twist
	local fwdR, fwdL = 0, 0
	if legs and half > 0.05 then
		for _, leg in legs do
			local f = clamp(-(leg.pos.Z - leg.neutral.Z) / half, -1, 1)
			if leg.side == "R" or leg.side == "FR" then
				fwdR = f
			elseif leg.side == "L" or leg.side == "FL" then
				fwdL = f
			end
		end
	end

	local pitch = -g.lean + rad(MotionProfiles.Lerp(idle.BreathPitch, bulk)) * breath * 0.5 * idleW
	local yaw = 0
	local roll = g.bank
	if g.archetype == "Biped" and p then
		yaw = -rad(p.Twist) * (fwdR - fwdL) * 0.5 * moveFrac * (1 - 0.3 * bulk)
		-- the weight rolls over the planted foot
		roll += rad(2.5) * sin(g.phase * TAU) * moveFrac * (1 - stance)
	elseif g.archetype == "Quadruped" and p then
		pitch += rad(p.Spine) * sin(g.phase * TAU) * runBlend
	end

	local x, y = sway, 0
	if g.floating then
		y = sin(now * 2 + g.seed) * 0.35 * (1 - 0.6 * clamp(speed / 16, 0, 1))
	else
		y = breath * MotionProfiles.Lerp(idle.BreathDepth, bulk) * idleW
	end

	-- HEAVE: high enough that every planted foot is reachable (the body vaults over a planted
	-- leg), or a flight arc between steps; a four-legged body pitches to suit both ends
	local heaveTarget = 0
	if legs then
		local rotation = CFrame.Angles(pitch, yaw, roll)
		local base = CFrame.new(x, 0, 0) * rotation
		local needFront, needBack, need = -math.huge, -math.huge, -math.huge
		local planted = 0
		local frontZ, backZ = 0, 0
		for _, leg in legs do
			if leg.planted then
				local hip = hipFrame(motors, leg.sub, base, CFrame.identity).Position
				local d = flat(leg.pos - hip)
				local horiz2 = min(d:Dot(d), (L * 0.98) ^ 2)
				local want = (leg.floor + sqrt(L * L - horiz2)) - hip.Y
				planted += 1
				need = max(need, want)
				if leg.side:sub(1, 1) == "F" then
					needFront = max(needFront, want)
					frontZ = hip.Z
				elseif leg.side:sub(1, 1) == "B" then
					needBack = max(needBack, want)
					backZ = hip.Z
				end
			end
		end
		if planted > 0 then
			g.flightT = 0
			heaveTarget = need
			if needFront > -math.huge and needBack > -math.huge and abs(backZ - frontZ) > 0.5 then
				pitch += math.asin(clamp((needFront - needBack) / abs(backZ - frontZ), -0.45, 0.45))
				heaveTarget = (needFront + needBack) / 2
			end
			heaveTarget = clamp(heaveTarget, -L * 0.45, L * 0.12)
			g.flightHeave = heaveTarget
		elseif not airborne then
			-- every foot off the ground (running): a short ballistic arc
			local flight = max((0.5 - duty) * (strideLen / max(effective, 0.1)), 0.02)
			g.flightT += dt
			local gravity = Workspace.Gravity
			local t = min(g.flightT, flight)
			heaveTarget = g.flightHeave + gravity * flight / 2 * t - 0.5 * gravity * t * t
		end
	end
	if airborne then
		heaveTarget = 0
	end
	g.heave, g.heaveV = spring(g.heave, g.heaveV, heaveTarget, 900, 55, dt)
	-- the landing / footfall sink
	g.dip, g.dipV = spring(g.dip, g.dipV, 0, lerp(160, 80, bulk), lerp(16, 10, bulk), dt)
	y += g.heave + g.dip

	-- in the air: the body tips with the arc
	if airborne then
		pitch += clamp(-velocity.Y * 0.006, -0.25, 0.25)
	end

	out.core = CFrame.new(x, y, 0) * CFrame.Angles(pitch, yaw, roll)

	------------------------------------------------------------------ head
	local quad = g.archetype == "Quadruped"
	if now >= g.nextGlance then
		local range = idleW > 0.5 and stance < 0.5 and 1 or 0
		local every = idle.GlanceEvery
		local lo, hi = lerp(every[1][1], every[2][1], bulk), lerp(every[1][2], every[2][2], bulk)
		g.glance = rad(MotionProfiles.Lerp(idle.GlanceSize, bulk)) * g.rng:NextNumber(-1, 1) * range
		g.nextGlance = now + g.rng:NextNumber(lo, hi)
	end
	local headTarget = clamp(yawRate * 0.16, -0.6, 0.6) + g.glance - yaw
	local glanceK = MotionProfiles.Lerp(idle.GlanceSpeed, bulk) ^ 2
	g.headYaw, g.headYawV = spring(g.headYaw, g.headYawV, headTarget, glanceK, 2 * sqrt(glanceK) * 0.9, dt)
	out.headPitch = -pitch * (quad and -0.6 or 0.6)
	out.headYaw = g.headYaw
	out.headRoll = -roll * 0.6

	------------------------------------------------------------------ arms
	local armSwing = rad(p and p.ArmSwing or 0) * (1 - 0.4 * bulk) * moveFrac * (1 - 0.85 * stance)
	if quad then
		armSwing *= 0.4
	end
	local armRTarget = -armSwing * fwdR + 0.03 * breath * idleW
	local armLTarget = -armSwing * fwdL + 0.03 * breath * idleW
	if airborne then
		-- arms up and out for balance
		armRTarget, armLTarget = 0.5, 0.5
	end
	g.armR, g.armRV = spring(g.armR, g.armRV, armRTarget, g.armK, 2 * sqrt(g.armK) * 0.7, dt)
	g.armL, g.armLV = spring(g.armL, g.armLV, armLTarget, g.armK, 2 * sqrt(g.armK) * 0.7, dt)
	out.armR, out.armL = g.armR, g.armL
	local elbow = rad(p and p.Elbow or 0) * moveFrac * (1 - 0.85 * stance)
	out.foreR, out.foreL = elbow, elbow

	-- a tentacle arm has a life of its own: it curls, and whips behind its arm's swing
	local armRVel = (g.armR - g.lastArmR) / dt
	local armLVel = (g.armL - g.lastArmL) / dt
	g.lastArmR, g.lastArmL = g.armR, g.armL
	if g.tentacleR then
		g.curlR, g.curlRV = spring(g.curlR, g.curlRV, -armRVel * 0.12 + sin(now * 1.7 + g.seed) * 0.28, 60, 6, dt)
		out.foreR += g.curlR
	end
	if g.tentacleL then
		g.curlL, g.curlLV = spring(g.curlL, g.curlLV, -armLVel * 0.12 + sin(now * 1.5 + g.seed * 2) * 0.28, 60, 6, dt)
		out.foreL += g.curlL
	end

	------------------------------------------------------------------ follow-through
	-- tail: swings out of a turn, sways against the stride, bounces with the body
	local tailYawTarget = -yawRate * 0.22 + sin(now * 1.3 + g.seed) * 0.18 * idleW + sin(g.phase * TAU) * 0.2 * moveFrac
	g.tailYaw, g.tailYawV = spring(g.tailYaw, g.tailYawV, clamp(tailYawTarget, -0.9, 0.9), 40, 5, dt)
	g.tailPitch, g.tailPitchV = spring(g.tailPitch, g.tailPitchV, clamp(g.heaveV * 0.04 + g.dipV * 0.05, -0.5, 0.5), 50, 6, dt)
	out.tail = CFrame.Angles(g.tailPitch, g.tailYaw, 0)

	-- wings: folded and breathing standing, half-beating running, flying in the air
	local flying = airborne or g.floating
	local beat = flying and 1 or clamp((speed - 10) / 10, 0, 0.5)
	local rate = g.wingRate * (flying and 1 or 0.7)
	local flap = sin(now * rate + g.seed) * (g.wingSpread * beat + 0.04 * (1 - beat))
	out.wingR = CFrame.Angles(0, 0, flap)
	out.wingL = CFrame.Angles(0, 0, -flap)

	-- a floating body's trail lags behind it
	if g.floating then
		local trailPitch = -clamp(speed / 16, 0, 1) * 0.55 + sin(now * 3) * 0.08
		local trailRoll = -clamp(vLocal.X * 0.03, -0.4, 0.4) + sin(now * 2.3) * 0.08
		g.wispPitch, g.wispPitchV = spring(g.wispPitch, g.wispPitchV, trailPitch, 30, 4, dt)
		g.wispRoll, g.wispRollV = spring(g.wispRoll, g.wispRollV, trailRoll, 30, 4, dt)
		out.legsRoot = CFrame.Angles(g.wispPitch, 0, g.wispRoll)
	else
		out.legsRoot = CFrame.identity
	end

	-- jaw: hangs a touch with each breath, pants running, drops on a hard landing
	local jawTarget = -rad(2) - rad(3) * (breath * 0.5 + 0.5) * idleW - rad(10) * runBlend * (0.5 + 0.5 * sin(now * 9))
	g.jaw, g.jawV = spring(g.jaw, g.jawV, jawTarget, 90, 9, dt)
	out.jaw = CFrame.Angles(g.jaw, 0, 0)

	-- (RingCraft's footfalls follow the same stride)
	state.walkPhase = g.phase * TAU
	out.moveFrac = moveFrac
	out.airborne = airborne
	return out
end

------------------------------------------------------------------------------------------
-- Legs: aim every leg at its foot (called LAST each frame, after every layer has moved the
-- body). `skip`: joints a clip or a track is driving (left alone). `fade`: the animator's
-- cross-fade, so a clip's legs hand back to the feet smoothly.
------------------------------------------------------------------------------------------
function Gait.Legs(state, skip, fade, now: number)
	local g = state.gait
	local legs = g and g.legs
	if not legs or g.floating then
		return
	end
	local motors = state.motors
	local core, legsJoint = motors.Joint_Core, motors.Joint_Legs
	if not core then
		return
	end
	local fadeK = nil
	if fade then
		local k = (now - fade.Start) / fade.Time
		if k < 1 then
			fadeK = k * k * (3 - 2 * k)
		end
	end
	-- (the legs' own root stays square to the body: the feet do the work)
	if legsJoint and not (skip and skip.Joint_Legs) then
		legsJoint.Transform = CFrame.identity
	end
	for _, leg in legs do
		local sub = leg.sub
		if skip and skip[leg.name] then
			continue
		end
		local hip = hipFrame(motors, sub, core.Transform, legsJoint and legsJoint.Transform or nil)
		local d = leg.pos - hip.Position
		local L = leg.L
		-- a rigid leg: the foot is L from the hip. Too low to reach the floor where it should
		-- stand? swing it out to the side until it does (a wide, bow-legged plant)
		local horiz = flat(d)
		local below = -d.Y
		local h2 = horiz:Dot(horiz)
		local vec
		if below < L then
			local need = L * L - below * below
			if need > h2 then
				local outward = Vector3.new(leg.out, 0, 0)
				local extra = sqrt(need - h2)
				horiz += outward * extra
			end
			local h = horiz.Magnitude
			if h > L * 0.999 then
				horiz = horiz.Unit * L * 0.999
				h = L * 0.999
			end
			vec = Vector3.new(horiz.X, -sqrt(max(L * L - h * h, 0)), horiz.Z)
		else
			-- can't reach the floor at all (lifted): hang toward it
			vec = d.Unit * L
		end
		local want = hip:VectorToObjectSpace(vec).Unit
		local from = leg.restDir
		local axis = from:Cross(want)
		local transform
		if axis.Magnitude < 1e-5 then
			transform = CFrame.identity
		else
			transform = CFrame.fromAxisAngle(axis.Unit, acos(clamp(from:Dot(want), -1, 1)))
		end
		if fadeK and fade.From[leg.name] then
			transform = fade.From[leg.name]:Lerp(transform, fadeK)
		end
		sub.Transform = transform
	end
end

-- Does this model use the gait? (player-built Nightmares, not bosses)
function Gait.Applies(model: Model): boolean
	return model:GetAttribute("BossId") == nil and model:GetAttribute("BodyParts") ~= nil
end


return Gait
