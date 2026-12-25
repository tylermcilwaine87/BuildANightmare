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
	  * The sculpted legs BEND (buildKnee): the two bones are solved for wherever the ankle has
	    to be, the body rides level on them, and the foot stays flat on the floor. The block
	    legs are rigid, so there the HIP GIVES: a leg rides up into the body by up to MaxGive of
	    its length, as a knee would bend. Each end of the body is held in
	    the window where every planted foot is reached and no hip is squashed past its give
	    (four legs: by tilting as well as rising/sinking); a foot comes down where the leg
	    can reach; a foot the body can't follow any further steps at once.
	  * Measured outside Studio by tools/GaitSim (docs/animation/GAIT_RESULTS.txt).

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
local Outline = require(script.Parent:WaitForChild("Outline"))

local Gait = {}

local sin, abs, sqrt, min, max = math.sin, math.abs, math.sqrt, math.min, math.max
local clamp, rad, pi, acos = math.clamp, math.rad, math.pi, math.acos
local TAU = 2 * pi

local LEG_NAMES = { Biped = { "R", "L" }, Quadruped = { "FR", "FL", "BR", "BL" } }
local STEP_MARKER = { R = "StepR", L = "StepL", FR = "StepR", BR = "StepR", FL = "StepL", BL = "StepL" }
local DEFAULT_LEG = { Biped = 3.0, Quadruped = 2.0 }
local GIVE_ON_LANDING = false
local LAND_LOCK = 0.75 -- (how far through a swing its landing spot is fixed in the world)
-- (a body drawn catching up with where the server has it: how fast, a second; how far behind at most; further than this it was
-- put there; how fast it is drawn turning, rad/s)
local FOLLOW_RATE, FOLLOW_FAR, FOLLOW_JUMP, FOLLOW_TURN = 12, 1.2, 4, 10
local SWING_RUSH = 2.5 -- (how much faster than its usual time a swing can be hurried to its end)
local BOSS_RUSH = 2 -- (a boss's: a long stride, so less of it at once)
local AIM_SPEED = 5 -- (how fast that spot can be brought round before then, leg lengths a second)
local DEBUG_ON = game:GetService("RunService"):IsStudio() -- (the GaitDebug attribute: see Gait.Legs)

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
	local boss = MotionProfiles.Bosses[model:GetAttribute("BossId") or ""]
	local archetype = boss and boss.Archetype or model:GetAttribute("Archetype") or "Biped"
	local bulk = boss and boss.Bulk or MotionProfiles.BulkOf(parts)
	local wing = parts.Back and MotionProfiles.Wings[parts.Back]
	g = {
		archetype = archetype,
		floating = archetype == "Floating",
		bulk = bulk,
		boss = boss, -- (a boss walking on the gait: its own stride, MotionProfiles.Bosses)
		maxStride = boss and boss.MaxStride or MotionProfiles.MaxStride,
		settleStep = boss and boss.SettleStep or MotionProfiles.SettleStep,
		parts = parts,
		rng = Random.new(),
		phase = 0,
		legs = nil, -- (built once the leg joints are there)
		prevVel = Vector3.zero,
		accel = Vector3.zero,
		lean = 0, leanV = 0,
		bank = 0, bankV = 0,
		heave = 0, heaveV = 0,
		fitPitch = 0, fitPitchV = 0,
		sinkRoom = { A = 0, F = 0, B = 0 },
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

-- A leg that bends (NightmareAssembler: Knee_<leg>, Ankle_<leg>). Everything above plans with the
-- ANKLE (or a spider's claw) as "the foot" and any length of leg between minL and maxL; this solves
-- the two bones for the length that turns out. Worked out once, in the leg's own rest plane:
-- unit `e1` runs hip to ankle, `e2` is the way the knee points, `n` the hinge.
local function buildKnee(motors, side: string, left: boolean, kneeAt: Vector3, rest: Vector3, sole: Vector3?, quad: boolean)
	local knee = motors["Knee_" .. side]
	if not knee then
		return nil
	end
	local e1 = rest.Unit
	local off = kneeAt - e1 * kneeAt:Dot(e1)
	-- (a knee well off the line already points its way, a spider's up; else knees point forward, a
	-- hound's elbows, its front legs', back)
	local points = off.Magnitude > 0.2 * rest.Magnitude and off or Vector3.new(0, 0, (quad and side:sub(1, 1) == "F") and 1 or -1)
	points -= e1 * points:Dot(e1)
	local e2 = points.Unit
	local shin = rest - kneeAt
	local a, b = kneeAt.Magnitude, shin.Magnitude
	return {
		motor = knee, ankle = motors["Ankle_" .. side], at = kneeAt, shin = shin, a = a, b = b, n = e1:Cross(e2), e2 = e2, sole = sole,
		thighRest = math.atan2(kneeAt:Dot(e2), kneeAt:Dot(e1)), shinRest = math.atan2(shin:Dot(e2), shin:Dot(e1)),
		-- (never locked straight: the last hundredth of reach would snap the knee through 15 degrees)
		maxL = 0.985 * (a + b), minL = max(abs(a - b) * 1.15, 0.42 * (a + b)),
	}
end

-- The thigh's turn from the line hip to ankle, and the knee's bend, for an ankle `r` from the hip.
local function bendFor(k, r: number): (CFrame, CFrame)
	local thigh = acos(clamp((k.a * k.a + r * r - k.b * k.b) / (2 * k.a * r), -1, 1)) - k.thighRest
	local shin = -acos(clamp((k.b * k.b + r * r - k.a * k.a) / (2 * k.b * r), -1, 1)) - k.shinRest
	return CFrame.fromAxisAngle(k.n, thigh), CFrame.fromAxisAngle(k.n, shin - thigh)
end

-- The ankle's turn that lays the foot flat, for a shin turned `shin` in the root's frame: `turn`
-- about the upright, `pitch` toes up. (An ankle only turns so far: 0.9 left the toes 0.35 in the floor in the
-- deep fold of a ground slam.)
local ANKLE = 1.2
-- (a foot the gait has: as a front paw lands with its elbow back the shin lies nearly along the floor. Stopped at 1.2 the paw
-- stood on its toes, through the floor, and as the body came up over it and it lay down it slid: live, the Storm Beast's 0.1 to 0.23.
-- 1.5 still tipped it in the deepest folds of a corner)
local ANKLE_DOWN = 1.8
-- (`spin`: how far a clip has turned the whole body round. The foot faces the way that body does: without it, half
-- way round, the ankle was asked for 180 degrees, stopped at its limit and stood the Storm Beast's paw on edge)
local function footFlat(leg, shin: CFrame, turn: number, pitch: number, spin: CFrame?, most: number?): CFrame
	most = most or ANKLE
	local flatFoot = shin:Inverse() * (CFrame.Angles(0, turn, 0) * CFrame.Angles(pitch, 0, 0) * leg.square)
	if spin then
		flatFoot = shin:Inverse() * spin.Rotation * CFrame.Angles(0, turn, 0) * CFrame.Angles(pitch, 0, 0) * leg.square
	end
	local axis, angle = flatFoot:ToAxisAngle()
	if angle == angle and abs(angle) > most then
		flatFoot = CFrame.fromAxisAngle(axis, angle > 0 and most or -most)
	end
	return flatFoot
end

-- THE FOOT: flat on the floor, facing the way it was set down; swinging, the toes trail as it leaves the floor and come
-- up to land on the heel. Returns how far it is turned and pitched off the body, and how far its ankle moves over for it:
-- a foot rolls and pivots on the part of it that is down, and it is the ankle that goes round. (Turned about the ankle
-- instead, live, the sole swept 0.04 a frame round a tight turn and the toes scraped 0.1 to 0.4 pushing off.)
local function footTurn(g, leg): (number, number, Vector3)
	local knee, look = leg.knee, g.rootCF.LookVector
	local facing = math.atan2(-look.X, -look.Z)
	local function off(way: number)
		return (way - facing + pi) % (2 * pi) - pi
	end
	if leg.planted then
		leg.facing = leg.facing or facing
		leg.liftFacing = leg.facing
		local round = off(leg.facing)
		local turn = clamp(round, -0.7, 0.7)
		leg.pivot = leg.sole and round ~= turn and flat(CFrame.Angles(0, round, 0) * leg.sole - CFrame.Angles(0, turn, 0) * leg.sole) or Vector3.zero
		return turn, 0, leg.pivot
	end
	-- (it lifts still turned as it stood, and comes round on its way to where the body will be facing half way through
	-- the step it is setting out on. Square to the body the moment it lifted, and the moment it landed: live, turning,
	-- its sole jumped 0.18 as it left the floor, and dragged once the body had turned further over it than an ankle goes)
	local k = g.airborne and 1 or smooth((leg.s - 0.1) / 0.75)
	local turn = clamp(off(leg.liftFacing or facing), -0.7, 0.7) * (1 - k) + (g.airborne and 0 or g.stepTurn or 0) * k
	leg.facing = facing + turn
	if g.airborne then
		return turn, -0.35, Vector3.zero
	end
	local rise = max(leg.pos.Y - leg.floor, 0)
	local go, pitch = g.footAhead or 0, 0
	local early, late = 1 - smooth((leg.s - 0.35) / 0.35), smooth((leg.s - 0.6) / 0.3)
	local down = math.asin(clamp(0.9 * rise / knee.toe, 0, 0.6))
	local up = min(0.25, math.asin(clamp(0.9 * rise / knee.heel, 0, 1)))
	-- (neither the toes nor the heel go lower than the floor)
	if go >= 0 then
		pitch = (up * late - down * early) * go
	else -- (backing up it leaves by the heel and lands on the toes)
		pitch = (up * early - min(down, 0.3) * late) * -go
	end
	local over = (leg.pivot or Vector3.zero) * (1 - k)
	if leg.sole then
		local tip = Vector3.new(0, leg.sole.Y, pitch < 0 and -knee.toe or knee.heel)
		over += flat(CFrame.Angles(0, turn, 0) * (tip - CFrame.Angles(pitch, 0, 0) * tip))
	end
	return turn, pitch, over
end

-- How far below its ankle a foot's toes or heel come (and its side, rolled), for a shin turned `shin` and an ankle
-- turned `held`.
local function dips(leg, shin: CFrame, held: CFrame): number
	local at = shin.Rotation * held.Rotation * leg.square:Inverse()
	local tip = at.LookVector.Y
	return (tip < 0 and -tip * leg.knee.toe or tip * leg.knee.heel) + abs(at.RightVector.Y) * leg.knee.side
end
-- How much higher a foot rides for what its ankle can't make up (knee.tuck): eased toward `need`, for the next frame. A boss's leads it:
-- folding fast it was two frames behind, the Titan's toes 0.5 to 0.6 through the floor each time a foot came down out of a clip.
local function tuckFor(g, knee, need: number, now: number): number
	local before = knee.need
	knee.need = need
	local rising = g.boss and not g.inGetUp and before and now - (knee.needAt or 0) < 0.1 and max(need - before, 0) or 0
	knee.needAt = now
	return (knee.tuck or 0) * 0.4 + 0.6 * need + min(1.67 * rising, 0.6)
end
-- `held`, turned toward flat as far as it takes to keep the toes and heel out of a floor `up` below the ankle.
local function offFloor(leg, shin: CFrame, held: CFrame, flatFoot: CFrame, up: number): CFrame
	for _ = 1, 3 do -- (a dip is a sine: one step stops short of clear)
		local drop = dips(leg, shin, held)
		if drop <= max(up, 0) + 0.02 then
			break
		end
		held = held:Lerp(flatFoot, 1 - 0.95 * max(up, 0) / drop)
	end
	return held
end

-- The real outline of all a joint of a leg carries, in that joint's frame (Outline): what must not go through the floor. (Guessed
-- from how thick the shin is, the hound's was still a third of a stud in on the hit of its biggest slams.)
local PRESS = 0.08 -- (how far it may press in)
local function carried(model: Model, joint: Motor6D): { Vector3 }?
	local start = joint.Part1
	if not start then
		return nil
	end
	local points = {}
	local home = joint.C1:Inverse()
	local function add(piece: BasePart)
		if piece.Transparency < 1 then
			local at = home * start.CFrame:ToObjectSpace(piece.CFrame)
			for _, p in Outline.Of(model, piece) do
				table.insert(points, at * p)
			end
		end
	end
	add(start)
	for _, d in model:GetDescendants() do
		if (d:IsA("Weld") or d:IsA("WeldConstraint")) and d.Part0 and d.Part1 and (d.Part0 == start or d.Part1 == start) then
			add(d.Part0 == start and d.Part1 or d.Part0)
		end
	end
	return #points > 0 and Outline.Prune(points) or nil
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
	local kneeRight, ankleRight = model:GetAttribute("KneeOffset"), model:GetAttribute("AnkleOffset")
	for _, side in names do
		local sub = motors["Sub_Legs_" .. side]
		if sub then
			local left = side:sub(-1) == "L"
			local function mirrored(v: Vector3): Vector3
				return left and Vector3.new(-v.X, v.Y, v.Z) or v
			end
			local rest = mirrored(footRight)
			local knee, sole = nil, nil
			if typeof(kneeRight) == "Vector3" then
				local ankle = typeof(ankleRight) == "Vector3" and mirrored(ankleRight) or nil
				knee = buildKnee(motors, side, left, mirrored(kneeRight), ankle or rest, ankle and rest - ankle, g.archetype == "Quadruped")
				if knee then
					knee.toe = max(model:GetAttribute("ToeLength") or 1, 0.1)
					knee.heel = max(model:GetAttribute("HeelLength") or 0.5, 0.1)
					knee.side = model:GetAttribute("FootSide") or 0.35 * knee.toe -- (half its width)
					knee.thighTips, knee.shinTips = carried(model, sub), carried(model, knee.motor)
				end
				sole = knee and ankle and rest - ankle
				rest = knee and ankle or rest
			end
			local hip = hipFrame(motors, sub, CFrame.identity, CFrame.identity)
			local foot = hip:PointToWorldSpace(rest) -- (root frame)
			-- how far out from the hip this foot can stand before the body would have to sink
			-- more than the hips can give to keep it planted (past that it steps)
			local legLength = rest.Magnitude
			local standOut = Vector3.new(foot.X - hip.X, 0, foot.Z - hip.Z).Magnitude
			local standDown = sqrt(max(legLength ^ 2 - standOut ^ 2, 0))
			local lowest = max(standDown - 0.8 * MotionProfiles.MaxGive * legLength, 0.1 * legLength)
			local maxL = knee and knee.maxL or legLength
			table.insert(legs, {
				hipXZ = Vector3.new(hip.X, 0, hip.Z), -- the hip, standing (root frame)
				reach = sqrt(max(maxL ^ 2 - lowest ^ 2, 0)),
				knee = knee,
				maxL = maxL, -- (the furthest its foot can be from its hip, and how much nearer it can come)
				give = knee and knee.maxL - knee.minL or legLength * MotionProfiles.MaxGive,
				side = side,
				sub = sub,
				name = sub.Name,
				rest = rest, -- the foot in the hip joint's frame, standing
				restDir = rest.Unit,
				sole = sole and hip:VectorToWorldSpace(sole) or nil, -- (from the ankle to the middle of its sole, standing: root frame)
				square = hip.Rotation, -- (which way the hip, and so the foot, sits standing: root frame)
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
	-- a leg splayed out to the side (a spider's, most of its length sideways) has little room fore and
	-- aft of where it stands: its strides are kept inside it (faster steps, not longer ones). Live, a
	-- spider's sprinting feet came down already at full stretch and slid.
	local room = math.huge
	for _, leg in legs do
		local out = (leg.neutral - leg.hipXZ).Magnitude
		if out > 0.4 * leg.L then
			room = min(room, sqrt(max(leg.reach * leg.reach - out * out, 0)))
		end
	end
	g.foreAft = room
	g.L = legs[1].L
	g.maxL, g.giveRoom, g.kneed = legs[1].maxL, legs[1].give, legs[1].knee ~= nil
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

-- p brought back within R of center along the line from base (where the foot stands) to it: a
-- stride too long is shortened, keeping the leg's splay. (Brought back along the line from the
-- hip instead, a splayed leg's foot came down in under it, too near to reach once the body sank:
-- in the sim a spider's front feet landed 1.2 out against a 1.6 splay and slid up to 1.2.) A
-- base outside R itself: straight back toward center.
local function withinFrom(base: Vector3, p: Vector3, center: Vector3, R: number): Vector3
	local off = p - center
	if off:Dot(off) <= R * R then
		return p
	end
	local b = base - center
	if b:Dot(b) >= R * R then
		return center + off.Unit * R
	end
	-- |b + t(p - base)| = R, t in (0, 1)
	local v = p - base
	local qa, qb, qc = v:Dot(v), 2 * b:Dot(v), b:Dot(b) - R * R
	local t = (-qb + math.sqrt(math.max(qb * qb - 4 * qa * qc, 0))) / (2 * qa)
	return base + v * math.clamp(t, 0, 1)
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
-- the height window of each end of the body (F/B: four legs, A: two), filled each frame
local windows = { F = {}, B = {}, A = {} }

function Gait.Body(state, root: BasePart, dt: number, now: number, ctx, markerEvent)
	local g = profileOf(state)
	local model, motors = state.model, state.motors
	local frameDt = dt
	dt = min(dt, 1 / 20)
	local bulk = g.bulk
	-- (not run for a while, further from the camera than anything is animated, or thrown about loose: it has gone on, and its feet
	-- have not. Live, coming back into range, a boss was hauled down 3 studs toward feet left 14 behind it)
	local rested = g.ranAt ~= nil and now - g.ranAt > 0.25
	g.ranAt = now
	if rested then
		g.drawn, g.aheadV, g.lastLook, g.lastAt = nil, nil, nil, nil
	end

	-- how the body is really moving
	local velocity = root.AssemblyLinearVelocity
	-- (a boss leaping or charging is carried there anchored, frame by frame: no velocity to read, so
	-- it is measured, and it is in the air when it is up off the height it stands at)
	local carriedUp = false
	if g.boss then
		local at = root.Position
		if root.Anchored and g.lastAt and frameDt > 1e-3 then
			velocity = (at - g.lastAt) / frameDt
			velocity = velocity.Magnitude < 200 and velocity or Vector3.zero
			carriedUp = at.Y > (g.standY or at.Y) + 0.35
		elseif not root.Anchored then
			g.standY = g.standY and g.standY + (at.Y - g.standY) * min(1, frameDt * 6) or at.Y
		end
		g.lastAt = at
	end
	-- This runs before the physics step, and the body moves on by about v*dt before the frame is
	-- drawn: feet fixed against where the root is NOW are drawn that far along, so as the frame
	-- time wobbles a planted foot jumps. The legs are fitted to where the root will be drawn.
	-- Its turn too, from how far it really turned last step (measured live on a companion
	-- swinging round at up to 450 deg/s: 0.015 rad a step unpredicted, 0.004 off this guess;
	-- the turn rate a replicated body reports was further off than no guess at all).
	-- (Measured live: the root moved 0.25 a frame, 0.026 off v*dt. A replicated body's reported
	-- velocity jitters frame to frame: smoothed a touch.)
	g.aheadV = g.aheadV and g.aheadV:Lerp(velocity, min(1, frameDt * 30)) or velocity
	local ahead = min(frameDt, 0.1)
	local nowCF = root.CFrame
	if state.easeYaw and state.easeYaw ~= 0 then -- (a boss drawn still coming round: NightmareAnimator easeFacing)
		nowCF = CFrame.new(nowCF.Position) * CFrame.Angles(0, state.easeYaw, 0) * nowCF.Rotation
	end
	local look = nowCF.LookVector
	local turn = 0
	-- (no reading off a body that isn't upright, or that jumped round in one step: stood back up
	-- after a ragdoll it went from lying at any angle to standing in a frame, read as a fast spin,
	-- and the feet it got up on were set down turned, one ahead and one behind: live, a foot
	-- slid 0.5 as the body came up over them. Getting up the body stays put: no guessing ahead)
	local upright = nowCF.UpVector.Y > 0.95
	if not upright or ctx.getUp then
		g.turnRate, g.lastLook = 0, nil
	end
	if g.lastLook and g.lastStep and g.lastStep > 0 then
		local a = g.lastLook
		local step = math.atan2(a.Z * look.X - a.X * look.Z, a.X * look.X + a.Z * look.Z)
		if math.abs(step) > 1.2 then
			step, g.turnRate = 0, 0
		end
		local rate = clamp(step / g.lastStep, -15, 15)
		turn = state.easeYaw and state.easeYaw ~= 0 and 0 or clamp(rate * ahead, -0.5, 0.5) -- (that one is told as it will be drawn)
		-- (and that measured turn is the body's turn rate everywhere below)
		g.turnRate = (g.turnRate or rate) + (rate - (g.turnRate or rate)) * min(1, frameDt * 20)
	end
	g.lastLook, g.lastStep = upright and look or nil, frameDt
	local rootCF = ctx.getUp and nowCF
		or CFrame.new(nowCF.Position + Vector3.new(g.aheadV.X, 0, g.aheadV.Z) * ahead) * CFrame.Angles(0, turn, 0) * nowCF.Rotation
	-- A body the server moves comes over the network unevenly: it stands a few frames and then makes up a stud, or 25
	-- degrees, in one, and its planted feet went with it. It is drawn going on as it was going, and brought to where it
	-- really is within a few frames (NightmareAnimator settleRoot draws it here). Its turn too, and that no faster than feet
	-- can step round: the server swings a body about in a tenth of a second. (Not a body simulated here.)
	local drawn = g.drawn
	g.drawn = nil
	if ctx.follow and upright and not ctx.getUp and not root.Anchored then
		-- (going on only as fast as it has really been getting on: pressed up against an enemy it reports a speed and goes
		-- nowhere, and was drawn 0.3 into it)
		local onward = Vector3.new(g.aheadV.X, 0, g.aheadV.Z)
		if drawn and frameDt < 0.2 then
			local keep = math.exp(-FOLLOW_RATE * frameDt)
			local gone = flat(nowCF.Position - drawn.From) / max(frameDt, 1e-3)
			-- (a lunge is believed at once, a standstill only once it has lasted: updates come up to 8 frames apart)
			drawn.Gone = drawn.Gone:Lerp(gone, min(1, frameDt * (gone.Magnitude > drawn.Gone.Magnitude and 40 or 8)))
			if onward.Magnitude > 0.1 then
				onward = onward.Unit * clamp(drawn.Gone:Dot(onward.Unit), 0, onward.Magnitude)
			end
			local late = (drawn.At + onward * frameDt - rootCF.Position) * Vector3.new(1, 0, 1)
			local far = late.Magnitude
			if far > FOLLOW_JUMP then -- (put somewhere else)
				drawn = nil
			else
				late *= keep * min(1, FOLLOW_FAR / max(far * keep, 1e-3))
				local way = rootCF.LookVector
				local yaw = math.atan2(-way.X, -way.Z)
				local round = 0
				if not g.boss then -- (a boss has a turning speed of its own, and easeFacing)
					local gap = (drawn.Yaw + (g.turnRate or 0) * frameDt - yaw + pi) % TAU - pi
					local step = (yaw + gap * keep - drawn.Yaw + pi) % TAU - pi
					local most = FOLLOW_TURN * frameDt
					round = (drawn.Yaw + clamp(step, -most, most) - yaw + pi) % TAU - pi
				end
				rootCF = CFrame.new(rootCF.Position + late) * CFrame.Angles(0, round, 0) * rootCF.Rotation
			end
		end
		local way = rootCF.LookVector
		local yaw = math.atan2(-way.X, -way.Z)
		local went = drawn and clamp(((yaw - drawn.Yaw + pi) % TAU - pi) / max(frameDt, 1e-3), -15, 15) or g.turnRate or 0
		g.drawn = { At = rootCF.Position, From = nowCF.Position, Gone = drawn and drawn.Gone or onward, Yaw = yaw, Turning = drawn and drawn.Turning + (went - drawn.Turning) * min(1, frameDt * 20) or went }
	end
	g.rootCF, g.fresh = rootCF, true -- (fresh: this frame's, NightmareAnimator settleRoot)
	-- A SPIN (a clip turning the whole body round on its feet: a tail whip, a sweep) is the body
	-- turning, to the feet: they step round with it, as they do turning on the spot, instead of
	-- standing where they were while the hips swing round over them. The feet are planned in the
	-- spun body's frame (last frame's turn: the clip is laid on after this), and Gait.Legs takes
	-- them back by the same turn, so a planted foot stays exactly put. (Not a Pivot clip: that
	-- turns on one planted foot.)
	g.clipD = nil
	if ctx.spin and g.outCore and motors.Joint_Core then
		local core = motors.Joint_Core
		local raw = (core.C0 * core.Transform * core.C1:Inverse()) * (core.C0 * g.outCore * core.C1:Inverse()):Inverse()
		local _, spinYaw = raw:ToEulerAnglesYXZ()
		if g.spinYaw then
			local rate = clamp(((spinYaw - g.spinYaw + pi) % (2 * pi) - pi) / max(frameDt, 1e-3), -20, 20)
			g.spinRate = (g.spinRate or rate) + (rate - (g.spinRate or rate)) * min(1, frameDt * 20)
		end
		g.spinYaw = spinYaw
		g.clipD = CFrame.new(raw.X, 0, raw.Z) * CFrame.Angles(0, spinYaw, 0)
		rootCF = rootCF * g.clipD
	else
		g.spinYaw, g.spinRate = nil, nil
	end
	local vLocal = rootCF:VectorToObjectSpace(velocity)
	local planar = flat(vLocal)
	local speed = planar.Magnitude
	local yawRate = (g.drawn and g.drawn.Turning or g.turnRate or root.AssemblyAngularVelocity.Y) + (g.spinRate or 0) -- (as it is drawn turning)
	g.accel = g.accel:Lerp((vLocal - g.prevVel) / dt, min(1, dt * 8))
	g.prevVel = vLocal

	-- in the air? (a moment's grace, so a step down a kerb isn't a fall)
	local humanoid = g.humanoid
	if not humanoid or humanoid.Parent ~= model then
		humanoid = model:FindFirstChildOfClass("Humanoid")
		g.humanoid = humanoid
	end
	local offGround = not g.floating and humanoid ~= nil and humanoid.FloorMaterial == Enum.Material.Air
	if g.boss and (root.Anchored or humanoid == nil or humanoid.Health <= 0) then
		offGround = carriedUp
	end
	-- (a body the server moves can come to rest here with its FloorMaterial left at Air, for good: live, now and then a
	-- hound, and thought to be in the air its arms and tail went through the floor. Neither rising nor falling,
	-- the floor is looked for)
	if offGround and not g.boss and abs(velocity.Y) < 0.5 then
		g.hangTime = (g.hangTime or 0) + dt
		if g.hangTime > 0.12 then
			if not g.floorLook or now - g.floorLook.At > 0.25 then
				local params = RaycastParams.new()
				params.FilterDescendantsInstances = { model }
				params.FilterType = Enum.RaycastFilterType.Exclude
				local down = root.Size.Y / 2 + humanoid.HipHeight + 0.4
				g.floorLook = { At = now, On = Workspace:Raycast(root.Position, Vector3.new(0, -down, 0), params) ~= nil }
			end
			offGround = not g.floorLook.On
		end
	else
		g.hangTime, g.floorLook = 0, nil
	end
	g.airTime = offGround and g.airTime + dt or 0
	local airborne = g.airTime > 0.1
	local landed = g.airborne and not airborne
	g.airborne = airborne

	local legs = g.legs or (not g.floating and buildLegs(state, g)) or nil
	g.footAhead = clamp(-vLocal.Z / 6, -1, 1) -- (which way the feet roll: 1 forwards, -1 backing up)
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
	local list = g.boss and g.boss.Gaits or MotionProfiles.Gaits[g.archetype == "Quadruped" and (g.foreAft or math.huge) < math.huge and "Splayed" or g.archetype]
	local p = list and gaitAt(list, speed) or nil
	local walkSpeed = list and list[1].Speed or 6
	local moveFrac = clamp(speed / walkSpeed, 0, 1)
	local runBlend = list and list[2] and smooth((speed - list[1].Speed) / (list[2].Speed - list[1].Speed)) or 0

	local swingDeg = p and p.Swing * (1 - 0.2 * bulk) or 0
	local duty = p and p.Duty or 0.6
	local L = g.L or DEFAULT_LEG[g.archetype] or 3
	-- (how fast the hips really travel: turning on the spot moves them too)
	local effective = max(speed, abs(yawRate) * (g.hipRadius or 1))
	-- (splayed legs stand far out: round a turn the outside ones cover well more ground than the body,
	-- and the steps come fast enough for the furthest of them)
	if legs and (g.foreAft or math.huge) < math.huge then
		for _, leg in legs do
			effective = max(effective, (planar + Vector3.new(yawRate * leg.neutral.Z, 0, -yawRate * leg.neutral.X)).Magnitude)
		end
	end
	-- half a stance's travel (capped: a rigid leg reaching further would drop the body too far;
	-- past that it goes faster by quicker steps, not longer ones)
	local half = min(L * sin(rad(swingDeg)), L * g.maxStride, 0.4 * (g.foreAft or math.huge)) * clamp(effective / walkSpeed, 0.35, 1)
	local strideLen = max(2 * half / duty, 0.5)
	local moving = legs ~= nil and effective > MotionProfiles.MinSpeed and not airborne
	g.setOff = moving and g.setOff or now -- (when it last stood still)
	if moving then
		g.phase = (g.phase + dt * effective / strideLen) % 1
	end
	local stanceTime = duty * strideLen / max(effective, 0.1)
	local swingTime = (1 - duty) * strideLen / max(effective, 0.1)
	g.stepTurn = moving and not g.boss and clamp(yawRate * stanceTime / 2, -0.5, 0.5) or 0 -- (a boss: the Storm Beast slid more for it)
	local lift = (p and p.Lift or 0.2) * (1 - 0.35 * bulk) * (0.6 + 0.4 * max(moveFrac, clamp(abs(yawRate) / 4, 0, 1))) -- (a step on the spot still clears the floor, not a shuffle)

	-- (spun round too fast to step, it goes up on its toes: past 10 rad/s, down again under 6;
	-- stepping keeps up to about that)
	local spinNow = abs(g.spinRate or 0)
	if spinNow > 10 then
		g.spinHop = true
	elseif spinNow < 6 then
		g.spinHop = false
	end
	------------------------------------------------------------------ the feet
	g.inGetUp = ctx.getUp ~= nil
	local freshGetUp = ctx.getUp ~= nil and g.getUpPose ~= ctx.getUp
	g.getUpPose = ctx.getUp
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
			if (neutral - leg.hipXZ).Magnitude > 0.3 * leg.L then
				target = withinFrom(neutral, target, leg.hipXZ, leg.reach * 0.9) -- (no further than it can stand)
			else
				local fromHip = target - leg.hipXZ
				if fromHip.Magnitude > leg.reach * 0.9 then
					target = leg.hipXZ + fromHip.Unit * leg.reach * 0.9
				end
			end

			local foot = leg.world and toRoot(rootCF, leg.world, leg.floor) or Vector3.new(neutral.X, leg.floor, neutral.Z)
			-- teleported, respawned, flung: start again standing
			if not leg.world or (flat(foot) - neutral).Magnitude > (rested and leg.reach or L * 3) then
				leg.world = toWorld(rootCF, neutral)
				leg.planted, leg.forced = true, false
				foot = Vector3.new(neutral.X, leg.floor, neutral.Z)
			end
			-- a clip has this leg (a kick, a knee): its spot is the floor under the clip's foot, so
			-- when the clip lets go the foot comes straight down there instead of being dragged back
			-- along the floor to where it stood (live: a kicking foot scraped up to 1 stud)
			if leg.clipWorld then
				leg.world, leg.clipWorld = leg.clipWorld, nil
				leg.planted, leg.forced, leg.plantedAt, leg.waitBeat = true, false, now, true
				leg.pos = toRoot(rootCF, leg.world, leg.floor)
				continue
			end
			-- getting up off the floor (a GetUp clip): the feet stay where they lay while the body comes
			-- up over them (NightmareAnimator places it); no stepping till it's up
			if ctx.getUp then
				if freshGetUp then
					leg.world = toWorld(rootCF, leg.neutral)
				end
				leg.planted, leg.forced, leg.carried, leg.plantedAt = true, false, nil, now
				leg.pos = toRoot(rootCF, leg.world, leg.floor)
				continue
			end
			-- spinning faster than feet can step round (the tail sweep turns twice in 0.4 s): up on its
			-- toes and hopping round with the body, set down again under it as the spin slows
			local c = leg.carried
			if g.spinHop or c then
				if not c then
					c = { from = toWorld(rootCF, Vector3.new(leg.pos.X, 0, leg.pos.Z)), lift = max(leg.pos.Y - leg.floor, 0) }
					leg.carried = c
				end
				local top = g.spinHop and 0.15 * L or 0
				c.lift += (top - c.lift) * min(1, dt * (g.spinHop and 30 or 18))
				if not g.spinHop and c.lift < 0.03 then
					-- (down: it stands where it came down)
					leg.carried = nil
					leg.planted, leg.forced, leg.plantedAt = true, false, now
					leg.pos = Vector3.new(leg.pos.X, leg.floor, leg.pos.Z)
				else
					-- (it comes up off its spot before it goes round: no sweeping the floor)
					local k = g.spinHop and clamp(c.lift / (0.6 * top), 0, 1) or 1
					local spot = flat(toRoot(rootCF, c.from, 0)):Lerp(Vector3.new(neutral.X, 0, neutral.Z), k)
					if k >= 1 then
						c.from = toWorld(rootCF, spot)
					end
					leg.world = toWorld(rootCF, spot)
					leg.planted, leg.forced, leg.s = false, false, 0.5
					leg.pos = Vector3.new(spot.X, leg.floor + c.lift, spot.Z)
				end
				continue
			end

			local function liftOff(time: number, forced: boolean)
				leg.planted = false
				leg.liftWorld = leg.world
				leg.landWorld = nil
				leg.aimWorld = nil
				leg.s = 0
				leg.swingTime = max(time, 0.12)
				leg.forced = forced
				anySwinging = true
			end
			local function touchDown(at: Vector3)
				leg.planted = true
				leg.forced = false
				leg.plantedAt = now
				leg.world = toWorld(rootCF, Vector3.new(at.X, 0, at.Z))
				if g.boss then
					-- (tons coming down on that foot: the body drops onto it, and every step is heard)
					g.dipV -= (g.boss.Impact or 0) * (0.5 + 0.5 * moveFrac)
					g.footfall = now
					if markerEvent and now - g.lastStep > 0.12 then
						g.lastStep = now
						markerEvent:Fire(model, "Gait", STEP_MARKER[leg.side])
					end
				elseif markerEvent and stance < 0.5 and now - g.lastStep > 0.12 and ((bulk > 0.55 and speed > 4) or speed > 17) then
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
				if (flat(foot) - leg.hipXZ).Magnitude > leg.reach or ((g.mustStep == leg or g.overStretched == leg) and now - (leg.plantedAt or 0) > 0.08) then
					-- stretched further than the body can follow it down: step now
					liftOff(moving and max(swingTime, 0.16) or 0.22 * (1 + 0.4 * bulk), true)
				elseif moving and not leg.forced and p then
					local u = (g.phase + (p.Offsets[leg.side] or 0)) % 1
					if u < duty then
						leg.waitBeat = false
					elseif not leg.waitBeat then
						liftOff(swingTime, false)
						-- (setting off, the beat may be nearly through this foot's swing already: it goes through the step and
						-- catches up, not there in a frame. Live, a spider's foot hopped 0.4 along the floor)
						leg.s = (u - duty) / (1 - duty)
						if now - g.setOff < 0.5 and not g.boss then
							leg.s = min(leg.s, SWING_RUSH * dt / max(swingTime, 0.1))
						end
					end
				elseif not moving and not anySwinging and (flat(foot) - neutral).Magnitude > g.settleStep then
					liftOff(0.26 * (1 + 0.5 * bulk), true) -- standing: put that foot back under it
				end
			end

			if leg.planted then
				leg.pos = foot
			else
				-- swinging: from where it lifted to where the body will be, clearing the floor
				if moving and not leg.forced and p then
					local u = (g.phase + (p.Offsets[leg.side] or 0)) % 1
					-- (never all at once: the beat shifts as the body changes speed, and in an about-turn a foot just off
					-- the floor was told it had landed, and went a stud along it in a frame)
					leg.s = min(max(leg.s, u < duty and 1 or (u - duty) / (1 - duty)), leg.s + (g.boss and BOSS_RUSH or SWING_RUSH) * dt / max(swingTime, 0.1))
				else
					leg.s = min(1, leg.s + dt / leg.swingTime)
				end
				local goal = moving and target or neutral
				-- a rigid leg comes down where it can reach from how high the hip is now (allowing
				-- for what the planted hips can still give as it sinks onto it), not out of reach
				local hipNow = hipFrame(motors, leg.sub, motors.Joint_Core.Transform, motors.Joint_Legs and motors.Joint_Legs.Transform or nil).Position
				local sinkRoom = g.sinkRoom[g.archetype == "Quadruped" and leg.side:sub(1, 1) or "A"] or 0
				local hipUp = max(hipNow.Y - leg.floor - (GIVE_ON_LANDING and min(sinkRoom, 0.5 * L * MotionProfiles.MaxGive) or 0), 0.1 * L)
				local canReach = sqrt(max(leg.maxL * leg.maxL - hipUp * hipUp, 0)) * 0.97
				if (leg.neutral - leg.hipXZ).Magnitude > 0.3 * L then
					goal = withinFrom(flat(neutral) + (flat(hipNow) - leg.hipXZ), flat(goal), flat(hipNow), canReach)
				else
					local out2 = flat(goal) - flat(hipNow)
					if out2.Magnitude > canReach then
						goal = flat(hipNow) + out2.Unit * canReach
					end
				end
				-- `goal` is where the foot lands relative to the body WHEN it lands; the body is
				-- still travelling till then, so aim that much further on. The landing spot then
				-- stands still in the world and the foot eases onto it, instead of skimming the
				-- floor at the body's speed for the last few frames of the swing.
				local remaining = (1 - leg.s) * ((moving and not leg.forced and p) and swingTime or leg.swingTime)
				local ahead = min(remaining, 0.5)
				-- (turning: by then the body has turned as well as moved on)
				goal = planar * ahead + CFrame.Angles(0, yawRate * ahead, 0) * Vector3.new(goal.X, 0, goal.Z)
				-- (walking on, that spot hardly moves in the world. The body turning off another way moves it at once,
				-- by studs, and a foot half way there went with it in one frame: in the sim 4.5 studs. It is brought
				-- round to the new one instead)
				local aim = toWorld(rootCF, goal)
				local gap = leg.aimWorld and (aim - leg.aimWorld).Magnitude or 0
				local most = AIM_SPEED * L * frameDt
				if g.boss and gap > most then -- (short quick legs keep up better chasing it: in the sim a hound held to this slid 0.6 circling)
					aim = leg.aimWorld:Lerp(aim, most / gap)
				end
				leg.aimWorld = aim
				goal = toRoot(rootCF, aim, 0)
				-- past the middle of the swing the spot is chosen: it stays put in the world
				-- (a foot committed to a step doesn't chase the body), and the foot eases onto it
				-- (the body turned off another way: a paw brought down where it had been going stood 5 to 8 studs from its hip on a
				-- leg 5.5 long, and the body was hauled 5 studs down to it. If its leg won't reach there as it lands, it stays up,
				-- coming round, till it will)
				local landing = leg.landWorld and leg.s >= LAND_LOCK and toRoot(rootCF, leg.landWorld, 0) or goal
				if g.boss and leg.s >= LAND_LOCK and (flat(landing) - planar * ahead - flat(hipNow)).Magnitude > leg.maxL * 0.75 then
					leg.landWorld = nil
					leg.s = min(leg.s, 0.85)
					leg.world = toWorld(rootCF, flat(leg.pos)) -- (or, held for long, it counts as left behind: see "teleported")
				elseif leg.landWorld and leg.s >= LAND_LOCK then
					goal = toRoot(rootCF, leg.landWorld, 0)
				elseif leg.s >= LAND_LOCK then
					leg.landWorld = toWorld(rootCF, Vector3.new(goal.X, 0, goal.Z))
				end
				local from = leg.liftWorld and toRoot(rootCF, leg.liftWorld, leg.floor) or foot
				-- (the foot peels straight up before it travels, and sets straight down after: no
				-- scuffing along the floor at either end of the swing)
				local k = smooth((leg.s - 0.1) / 0.8)
				local at = from:Lerp(Vector3.new(goal.X, leg.floor, goal.Z), k)
				-- (a catch-up step, forced or standing, lifts for how far it goes: a long one at a step on
				-- the spot's height skimmed the floor at both ends. Live: 0.9 stud out of the spinning
				-- back kick, it slid 0.15 on the floor)
				local height = lift * (leg.forced and 1.2 or 1)
				if leg.forced or not moving then
					height = max(height, min(0.2 * flat(Vector3.new(goal.X, 0, goal.Z) - from).Magnitude, 0.15 * L))
				end
				leg.pos = at + Vector3.new(0, height * sin(pi * leg.s), 0)
				-- (its leg can't reach the floor there yet: the body was brought down to it in one frame, live 0.7 to 1.5 studs each time
				-- the Storm Beast came down on one paw. It waits just over the floor while the body sinks to it)
				if leg.s >= 1 and g.boss and (leg.held or 0) < 0.2 then
					local aside = flat(at - hipNow)
					if hipNow.Y - leg.floor - sqrt(max(leg.maxL * leg.maxL - aside:Dot(aside), 0)) > 0.1 then
						leg.s, leg.held = 0.97, (leg.held or 0) + dt
						leg.world = toWorld(rootCF, flat(leg.pos))
					end
				end
				if leg.s >= 1 then
					leg.held = nil
					-- (landed off its beat, a forced step: it waits for its beat to come round
					-- before stepping again, instead of springing straight back up)
					if moving and p then
						local u = (g.phase + (p.Offsets[leg.side] or 0)) % 1
						leg.waitBeat = u >= duty
					end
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
	local anyPlanted = false
	-- (how far four legs tip the body to suit both ends. The Storm Beast, turning, went 35 degrees nose down over its shorter end,
	-- its hind hips up out of reach of the next paw)
	local mostTilt = g.boss and 0.2 or 0.4
	if legs then
		local rotation = CFrame.Angles(pitch, yaw, roll)
		-- (g.stoop: how much lower the body is laid after this, BossMotion. Not told, the Storm Beast's hips were taken for 0.7 higher
		-- than they were, and it was pulled down to paws it could reach)
		local base = CFrame.new(x, 0, 0) * rotation * CFrame.new(0, -(g.stoop or 0), 0)
		-- A rigid leg can't stretch, so the body goes no higher than its most stretched planted
		-- leg allows; a leg with height to spare takes it up at the hip (Legs: the hip gives,
		-- as a knee would bend), up to MaxGive of its length.
		local giveRoom, maxL = g.giveRoom, g.maxL
		local low, lowF, lowB = math.huge, math.huge, math.huge
		local high, highF, highB = -math.huge, -math.huge, -math.huge
		local planted = 0
		local frontZ, backZ = 0, 0
		for _, leg in legs do
			-- a foot about to come down counts too, more as it nears the ground: the body is
			-- already sinking to meet it (a walk's low point is the heel strike), so it never
			-- lands out of reach and drags
			local coming = 0
			if not leg.planted and not airborne then
				coming = smooth((leg.s - 0.45) / 0.5)
			end
			if leg.planted or coming > 0 then
				local hip = hipFrame(motors, leg.sub, base, CFrame.identity).Position
				local d = flat(leg.pos - hip)
				local horiz2 = min(d:Dot(d), (maxL * 0.98) ^ 2)
				local want = (leg.floor + sqrt(maxL * maxL - horiz2)) - hip.Y
				if leg.planted then
					planted += 1
					high = max(high, want)
				else
					want += (1 - coming) * L * 0.3 -- (not yet a hard limit)
				end
				low = min(low, want)
				if leg.side:sub(1, 1) == "F" then
					lowF = min(lowF, want)
					highF = leg.planted and max(highF, want) or highF
					frontZ = hip.Z
				elseif leg.side:sub(1, 1) == "B" then
					lowB = min(lowB, want)
					highB = leg.planted and max(highB, want) or highB
					backZ = hip.Z
				end
			end
		end
		-- (legs that bend carry the body level, a little below their full reach, deeper the faster it
		-- goes, with a trace of the rise and fall of a walk; stiff ones ride up over every step)
		local ride = g.kneed and -L * ((g.boss and g.boss.Ride or 0.015) + 0.045 * clamp(speed / 14, 0, 1)) or nil
		local function fit(lo: number, hi: number): number
			if ride then
				lo = min(lo, ride + 0.2 * clamp(lo - ride, 0, 0.15 * L))
			end
			return hi > -math.huge and max(lo, hi - giveRoom) or lo
		end
		if planted > 0 then
			g.flightT = 0
			heaveTarget = fit(low, high)
			local fitPitch = 0
			if g.archetype == "Quadruped" and lowF < math.huge and lowB < math.huge and abs(backZ - frontZ) > 0.5 then
				local front, back = fit(lowF, highF), fit(lowB, highB)
				fitPitch = math.asin(clamp((front - back) / abs(backZ - frontZ), -mostTilt, mostTilt))
				heaveTarget = (front + back) / 2
			end
			-- (a four-legged body tilts to suit both ends smoothly, not snapping at each footfall)
			g.fitPitch, g.fitPitchV = spring(g.fitPitch, g.fitPitchV, fitPitch, 400, 40, dt)
			pitch += g.fitPitch
			heaveTarget = clamp(heaveTarget, -L * 0.45, L * 0.12)
			g.flightHeave = heaveTarget
			anyPlanted = true
		elseif not airborne then
			-- every foot off the ground (running): a short ballistic arc
			local flight = max((0.5 - duty) * (strideLen / max(effective, 0.1)), 0.02)
			g.flightT += dt
			local gravity = Workspace.Gravity
			local t = min(g.flightT, flight)
			heaveTarget = g.flightHeave + gravity * flight / 2 * t - 0.5 * gravity * t * t
			-- (and down to meet the foot about to land, not hanging there till it has)
			-- (Not a player's: in the sim a hound and a sprinting pair of legs slid and bobbed more for it)
			heaveTarget = g.boss and max(min(heaveTarget, low), -L * 0.45) or heaveTarget
		end
	end
	if airborne then
		heaveTarget = 0
	end
	g.heave, g.heaveV = spring(g.heave, g.heaveV, heaveTarget, 900, 55, dt)
	-- the landing / footfall sink
	g.dip, g.dipV = spring(g.dip, g.dipV, 0, lerp(160, 80, bulk), lerp(16, 10, bulk), dt)
	-- KEPT INSIDE ITS WINDOW: each end of the body no higher than every planted foot there can
	-- be reached, no lower than every planted hip there can give (if a window closes up,
	-- being reached wins: a squashed hip shows less than a floating foot). Four legs: each end
	-- is put right by raising/lowering and tilting the body together. Twice: a tilt also
	-- slides the hips a little, which moves the window.
	if anyPlanted and not airborne then
		local giveRoom, maxL = g.giveRoom, g.maxL
		local quadEnds = g.archetype == "Quadruped"
		for pass = 1, 2 do
			for _, w in windows do
				w.lo, w.hi, w.n, w.stretched, w.z, w.soft = -math.huge, math.huge, 0, nil, 0, false
			end
			local tilted = CFrame.new(x, 0, 0) * CFrame.Angles(pitch, yaw, roll) * CFrame.new(0, -(g.stoop or 0), 0)
			for _, leg in legs do
				if leg.planted then
					local hip = hipFrame(motors, leg.sub, tilted, CFrame.identity).Position
					local d = flat(leg.pos - hip)
					local horiz2 = min(d:Dot(d), (maxL * 0.995) ^ 2)
					local want = (leg.floor + sqrt(maxL * maxL - horiz2)) - hip.Y
					local w = windows[quadEnds and leg.side:sub(1, 1) or "A"]
					w.z = hip.Z
					if want < w.hi then
						w.hi, w.stretched = want, leg
					end
					w.lo = max(w.lo, want - 0.97 * giveRoom)
					w.n += 1
				elseif leg.s < 0.35 then
					-- a foot just lifted still holds the body down a moment: a rigid leg can't
					-- rise off the ground faster than the body lets it, so the body mustn't spring
					-- up and drag the foot after it (the hold fades through the first third of
					-- the swing)
					local hip = hipFrame(motors, leg.sub, tilted, CFrame.identity).Position
					local d = flat(leg.pos - hip)
					local horiz2 = min(d:Dot(d), (maxL * 0.995) ^ 2)
					local want = (leg.pos.Y + sqrt(maxL * maxL - horiz2)) - hip.Y + smooth(leg.s / 0.35) * L * 0.3
					-- (it holds the body down, it doesn't pull it down: let go at full stretch it had the Storm Beast's front down 0.5 in a
					-- frame as soon as the other paw landed)
					want = g.boss and max(want, g.level or want) or want
					local w = windows[quadEnds and leg.side:sub(1, 1) or "A"]
					w.hi = min(w.hi, want)
					w.soft = true
				end
			end
			if pass == 1 then
				-- (nearly) no height works for every planted foot at one end (the outside legs of a
				-- turn, a long stride): its most stretched one steps next frame
				g.mustStep = nil
				for _, w in windows do
					if w.n > 1 and w.lo > w.hi - 0.25 * giveRoom then
						g.mustStep = w.stretched
					end
				end
			end
			local level = y + g.heave + g.dip
			local function correction(w): number
				if w.n == 0 and not w.soft then
					return 0
				elseif w.lo > w.hi or level > w.hi then
					return w.hi - level
				elseif level < w.lo then
					return w.lo - level
				end
				return 0
			end
			local front, back = windows.F, windows.B
			local raise, tilt = 0, 0
			if front.n > 0 and back.n > 0 and back.z - front.z > 0.5 then
				local cf, cb = correction(front), correction(back)
				-- front hips at -a, back at +b: a tilt t raises the front a*t, lowers the back b*t
				local a, b = -front.z, back.z
				tilt = clamp((cf - cb) / (a + b), -0.3, 0.3)
				raise = (cf + cb) / 2 - (a - b) / 2 * tilt
				pitch += tilt
				g.fitPitch = clamp(g.fitPitch + tilt, -mostTilt, mostTilt)
			elseif front.n > 0 or back.n > 0 then
				raise = correction(front.n > 0 and front or back)
			else
				raise = correction(windows.A)
			end
			if raise ~= 0 then
				g.heave += raise
				g.heaveV = raise > 0 and max(g.heaveV, 0) or min(g.heaveV, 0)
			end
			if pass == 2 then
				-- how much further each end could still sink onto its planted hips (a foot about
				-- to land comes down where the body can follow it)
				local room = g.sinkRoom
				room.A = windows.A.n > 0 and max(level + raise - windows.A.lo, 0) or giveRoom
				room.F = front.n > 0 and max(level + raise - front.z * tilt - front.lo, 0) or giveRoom
				room.B = back.n > 0 and max(level + raise - back.z * tilt - back.lo, 0) or giveRoom
			end
		end
	else
		local room = g.giveRoom or L * MotionProfiles.MaxGive
		g.sinkRoom.A, g.sinkRoom.F, g.sinkRoom.B = room, room, room
	end
	y += g.heave + g.dip
	g.level = y

	-- in the air: the body tips with the arc
	if airborne then
		pitch += clamp(-velocity.Y * 0.006, -0.25, 0.25)
	end

	out.core = CFrame.new(x, y, 0) * CFrame.Angles(pitch, yaw, roll)
	g.outCore = out.core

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
	out.headPitch = -pitch * 0.6 -- (it stays level as the body leans, on four legs as on two)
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
-- (a leg out of reach of its spot getting up: straight down when far, toward the spot as it nears)
local function hangToward(d: Vector3, L: number): Vector3
	local k = clamp((2 * L - d.Magnitude) / L, 0, 1)
	local dir = Vector3.new(0, -1, 0):Lerp(d.Unit, k * k * (3 - 2 * k))
	return (dir.Magnitude > 1e-4 and dir.Unit or d.Unit) * L
end

-- THE STRUT: the hip's turn and the knee's bend that put the foot (`d` from the hip, root frame) where it is asked to be. Also
-- where it really comes, how far the hip gives for it, and the length of leg used.
local function strut(g, leg, hip: CFrame, d: Vector3): (CFrame, CFrame?, Vector3, number, number)
	local knee, L = leg.knee, leg.L
	-- (a knee makes the leg whatever length this takes, within what the two bones can do)
	if knee then
		L = clamp(d.Magnitude, knee.minL, knee.maxL)
	end
	-- a rigid leg: if the foot is nearer the hip than the leg is long, the hip gives (the
	-- leg rides up into the body, as a knee would bend) so the foot stays exactly put
	local give = 0
	local dist2 = d:Dot(d)
	if dist2 < L * L then
		local b = -d.Y -- (how far the foot is below the hip)
		give = clamp(-b + sqrt(b * b + L * L - dist2), 0, L * MotionProfiles.MaxGive)
		d -= Vector3.new(0, give, 0)
	end
	-- still too near (past the give): the foot swings out to the side to make up the
	-- length at the same height (a wide, bow-legged plant, never through the floor)
	local below = -d.Y
	local horiz = flat(d)
	local vec
	if below < L then
		local reach = sqrt(L * L - below * below)
		local h = horiz.Magnitude
		if h < reach then
			local outward = Vector3.new(leg.out, 0, 0)
			local dir = horiz + outward * (reach - h)
			horiz = (dir.Magnitude > 1e-4 and dir.Unit or outward) * reach
			vec = Vector3.new(horiz.X, -below, horiz.Z)
		elseif g.inGetUp or leg == g.liftStretched then
			-- (getting up, a hip up out of reach of its spot lifts its foot off the floor rather than
			-- drag it, and the leg hangs, swinging toward the spot as the body comes over it, to set
			-- down there: live, rolling off its side, a top foot dragged 0.47 along the floor, and
			-- reaching straight for its spot the hound's top legs swung 155 degrees through its body)
			vec = hangToward(d, L)
		else
			-- (a boss's too: leant at its spot instead, one waiting to come down skimmed 0.4 to 1.3 along the floor)
			-- (further off than the leg goes: coming down, it is on its way there till the body has come up behind it; left
			-- behind, it comes up off the floor. Either way it is not dragged along it)
			vec = d.Unit * L
		end
	else
		-- can't reach the floor at all (lifted): hang toward it
		vec = g.inGetUp and hangToward(d, L) or d.Unit * L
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
	local bend = nil
	if knee then
		local thigh
		thigh, bend = bendFor(knee, L)
		transform *= thigh
	end
	return transform, bend, vec, give, L
end

-- How far the thigh or the shin of a leg turned like that is under the floor (below zero: how far over it).
local function sunk(leg, hip: CFrame, transform: CFrame, bend: CFrame, give: number): number
	local knee, low = leg.knee, math.huge
	local up = hip.Position.Y + give
	local thigh = hip.Rotation * transform
	for _, p in knee.thighTips or {} do
		low = min(low, up + (thigh * p).Y)
	end
	local shin = thigh * CFrame.new(knee.at) * bend
	for _, p in knee.shinTips or {} do
		low = min(low, up + (shin * p).Y)
	end
	return leg.floor + (leg.sole and leg.sole.Y or 0) - low -- (its `floor` is where its ankle stands)
end

-- how far the body can still come down over its planted feet before its legs are folded right up, or a
-- knee is on the floor. Below zero: it is already that much too low.
-- (Four legs, second: how far its front must tip up as well, radians. Pitched nose down over a crouch its front legs
-- were folded flat while its back ones stood at full stretch: lifted off its elbows, the back feet pulled it
-- straight down again. Live, a hound's front shins 0.3 to 0.5 through the floor in 30 clips. Not the bosses, whose
-- clips were fitted to their own legs: tipped, the Storm Beast's claws went 0.7 in)
local ends = { F = { room = 0, slack = 0, z = 0 }, B = { room = 0, slack = 0, z = 0 } }
-- `level`: lifted only. A blow into the floor needs its lean: tipped, the hammer slam's fist stopped 0.3 to 0.6 over it.
-- `shins`: only as far as it takes to have them out of the floor, however far the legs are folded (Gait.KneeLift).
function Gait.Room(state, level: boolean?, again: boolean?, shins: boolean?): (number, number)
	local g, motors = state.gait, state.motors
	local core, legsJoint = motors.Joint_Core, motors.Joint_Legs
	if not g or not g.legs or g.floating or not core then
		return 0, 0
	end
	local least = math.huge
	for _, e in ends do
		e.room, e.slack, e.z = math.huge, math.huge, 0
	end
	for _, leg in g.legs do
		local room = math.huge
		local hip = hipFrame(motors, leg.sub, core.Transform, legsJoint and legsJoint.Transform or nil).Position
		local d = (g.clipD and g.clipD * leg.pos or leg.pos) - hip
		-- (four legs hang thick from a low body: folded as far as two can, a hound's thighs were 0.5 through
		-- the floor. Not a spider's: its knees arch up over its hips. Held to that, its fists stopped a stud over the
		-- floor in every ground slam)
		local arched = leg.knee and (leg.square * leg.knee.at).Y > 0
		local short = max(leg.maxL - leg.give, g.archetype == "Quadruped" and not arched and 0.62 * leg.maxL or 0)
		-- (a leg in the air, or that the clip has: as if it stood where it does at rest. Only just off the floor, where it is)
		local out = flat((leg.planted or (not g.boss and leg.pos.Y - leg.floor < 0.3 and not leg.clipWorld)) and d or leg.neutral - hip)
		local aside = out:Dot(out)
		room = min(room, hip.Y - leg.pos.Y - sqrt(max(0, short * short - aside)))
		if shins then
			room, out = 0, flat(d)
		end
		local k = leg.knee
		if k and k.shinTips then
			-- (its real shape, in the pose the leg is about to be put in: the highest the body can be let down to that keeps it out)
			local turned = hipFrame(motors, leg.sub, core.Transform, legsJoint and legsJoint.Transform or nil).Rotation
			local function deep(by: number): number
				local at = Vector3.new(hip.X, hip.Y - by, hip.Z)
				local transform, bend, _, give = strut(g, leg, turned + at, out + (leg.over or Vector3.zero) + Vector3.new(0, d.Y + by + (k.tuck or 0), 0))
				return sunk(leg, turned + at, transform, bend, give) - PRESS
			end
			room = clamp(room, -1.2, 1.2)
			if deep(room) > 0 then
				local under, over = room, room
				while over > -1.2 and deep(over) > 0 do
					under, over = over, over - 0.15
				end
				for _ = 1, 4 do
					local mid = (under + over) / 2
					if deep(mid) > 0 then
						under = mid
					else
						over = mid
					end
				end
				room = over
			end
		elseif k then
			local points = leg.square * k.e2
			while room > -1.2 do
				local to = out + Vector3.new(0, d.Y + room, 0)
				local r = max(to.Magnitude, 0.01)
				local along = to / r
				local side = points - along * points:Dot(along)
				local turn = acos(clamp((k.a * k.a + r * r - k.b * k.b) / (2 * k.a * r), -1, 1))
				local kneeY = along.Y * k.a * math.cos(turn) + (side.Magnitude > 0.01 and side.Unit.Y or 0) * k.a * math.sin(turn)
				if kneeY >= to.Y then -- (a knee is about as thick as an ankle is high)
					break
				end
				room -= 0.06
			end
		end
		least = min(least, room)
		local e = ends[leg.side:sub(1, 1)]
		if e and g.archetype == "Quadruped" and not g.boss and not leg.lastShare then -- (one the clip has goes where the clip says)
			e.room, e.z = min(e.room, room), hip.Z
			if leg.planted then -- (how far this end can rise before a foot of its leaves the floor)
				e.slack = min(e.slack, sqrt(max(leg.maxL * leg.maxL - aside, 0)) - (hip.Y - leg.pos.Y))
			end
		end
	end
	if least == math.huge then
		return 0, 0
	end
	local front, back = ends.F, ends.B
	local span = back.z - front.z
	-- How far each end is to come down. The front: no further than it has room. The back: as far as its feet are out of reach (the
	-- body is pulled down for them, Gait.Legs, and the front's shins went in with it: live, a hound's stood 0.2 deep through half its
	-- clips); or up by no more than they reach. Where the two don't agree, the body tips. (`again`: that pull is taken once)
	if not level and span > 0.5 and back.slack < math.huge then
		local pull = back.slack < 0 and (again and 0 or min(-back.slack, 0.5)) or -back.slack
		local f = max(min(front.room, max(pull, 0)), -1.2)
		local t = min((max(pull, f) - f) / span, 0.6)
		if t > 0.01 then -- (the front hips, a ahead, go up by r + a t, the back ones by r - b t)
			return f - front.z * t, t
		end
	end
	return max(-1.2, least), 0
end

function Gait.Legs(state, skip, fade, now: number)
	local g = state.gait
	-- (feet planned in a spinning body's frame: back into the body's, see Gait.Body)
	local spinD = g and g.clipD
	local function posOf(leg)
		return spinD and spinD * leg.pos or leg.pos
	end
	local legs = g and g.legs
	if not legs or g.floating then
		return
	end
	local motors = state.motors
	local core, legsJoint = motors.Joint_Core, motors.Joint_Legs
	if not core then
		return
	end
	-- (a kick spun on the foot it stands on, Pivot: that foot turns round with the body, on its sole. Told to face the way it
	-- had stood while the body went 180 degrees over it, its ankle went from one end of its turn to the other: live, the
	-- spinning back kick's standing foot jumped 140 degrees round in a frame, twice)
	local pivotOn, pivotYaw = state.pose and state.pose.Def.Pivot, 0
	if pivotOn and g.outCore then
		local raw = (core.C0 * core.Transform * core.C1:Inverse()) * (core.C0 * g.outCore * core.C1:Inverse()):Inverse()
		local _, turned = raw:ToEulerAnglesYXZ()
		pivotYaw = turned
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
		-- (out of a clip that turned it, it eases square: snapped, it popped a foot up 0.2)
		local from = fadeK and fade.From.Joint_Legs
		legsJoint.Transform = from and from:Lerp(CFrame.identity, fadeK) or CFrame.identity
	end
	-- Everything layered on the body after the gait fitted it over the feet (the fight stance's
	-- lean and crouch, a guard, a hit reaction) can lift a hip out of reach of its planted foot,
	-- or push it down past what the leg can give, and either way the foot slides. The feet win:
	-- each planted leg allows the body a band of heights (low enough to reach, high enough to
	-- give), and the body moves to the nearest height inside them all. Measured live: the
	-- stance's roll lifted a biped's hip 0.05 at a walk; its crouch maxed a hound's give.
	g.overStretched, g.liftStretched = nil, nil
	local clipDeep = -math.huge
	-- (also while a clip blends out: planted feet aren't blended now, and without it the body rose
	-- off a standing foot 0.2 as the one-two-low ended)
	if not (skip and skip.Joint_Core) and not g.inGetUp then
		local lo, hi, landing, stretched = -math.huge, math.huge, 0, nil
		local nextLo = -math.huge -- (the highest need but the stretched leg's)
		for _, leg in legs do
			-- (on two legs the foot coming down counts too, one landing leg being half its
			-- support, but only inside the planted legs' band)
			local coming = not leg.planted and g.archetype ~= "Quadruped" and (leg.s or 0) >= 0.75
			if (leg.planted or coming) and not (skip and skip[leg.name]) then
				local hip = hipFrame(motors, leg.sub, core.Transform, legsJoint and legsJoint.Transform or nil).Position
				local d = posOf(leg) - hip
				local horiz2 = flat(d):Dot(flat(d))
				if horiz2 < leg.maxL * leg.maxL then
					-- how far the body must come down for the leg to reach (below zero: how much
					-- of its give it is using)
					local need = (hip.Y - leg.pos.Y) - sqrt(leg.maxL * leg.maxL - horiz2)
					if leg.planted then
						if need > lo then
							nextLo, lo, stretched = lo, need, leg
						elseif need > nextLo then
							nextLo = need
						end
						hi = min(hi, leg.give + need)
					else
						landing = max(landing, need)
					end
				end
			end
		end
		-- (nor lower than its shins have room for: Gait.Room, this frame)
		hi = min(hi, g.shinRoom or math.huge)
		local drop
		if lo <= hi then
			drop = clamp(max(0, landing), lo, hi)
		else
			-- no height suits them all: the stretched leg, about to step anyway, lifts off now (it steps
			-- next frame) and the body suits the rest. (Left on the floor it slid, and the jump in height
			-- as the band gave way slid the fresh foot too: in the sim a spider's diagonal pair slid 0.3)
			drop = nextLo <= hi and clamp(max(0, landing), nextLo, hi) or hi
			g.overStretched = stretched
			g.liftStretched = stretched
		end
		if drop == drop and math.abs(drop) > 1e-4 and math.abs(drop) < math.huge then
			drop = clamp(drop, -0.5, 0.5)
			core.Transform = CFrame.new(core.C0.Rotation:VectorToObjectSpace(Vector3.new(0, -drop, 0))) * core.Transform
		end
	end
	for _, leg in legs do
		local sub = leg.sub
		-- (a clip that has a leg only partly, for a moment, gets that share of it: blended below)
		local clipShare = skip and skip[leg.name]
		-- (is the clip giving the leg back, its share falling, or taking it, rising?)
		local prevShare = leg.lastShare
		leg.lastShare = clipShare
		leg.fromClip = clipShare ~= nil or leg.fromClip
		if type(clipShare) == "number" then
			if prevShare == true or (type(prevShare) == "number" and clipShare < prevShare - 1e-5) then
				leg.handBack = true
			elseif prevShare == nil or (type(prevShare) == "number" and clipShare > prevShare + 1e-5) then
				leg.handBack = false
			end
		end
		-- (where the clip has the ankle: its own knee, if it keys one, else the leg as it stands)
		local knee = leg.knee
		local clipKnee = knee and skip and skip[knee.motor.Name] and knee.motor.Transform or CFrame.identity
		local clipRest = knee and knee.at + clipKnee:VectorToWorldSpace(knee.shin) or leg.restDir * leg.L
		local raised = nil
		if clipShare == true then
			if knee then
				knee.motor.Transform = clipKnee
			end
			-- (where the clip has the foot: the gait plants it below there when it takes it back)
			if g.rootCF and leg.restDir then
				local hip = hipFrame(motors, sub, core.Transform, legsJoint and legsJoint.Transform or nil)
				local footAt = hip.Position + hip:VectorToWorldSpace(sub.Transform:VectorToWorldSpace(clipRest))
				leg.clipWorld = toWorld(g.rootCF, Vector3.new(footAt.X, 0, footAt.Z))
				-- a straight leg swung through under its hip (a knee drawn back, then driven up)
				-- brushes the floor at the bottom of the arc: moving fast, it gives at the hip, as a
				-- knee would bend, and clears it. (Live: the knee clinch's foot scraped 1 stud along
				-- the floor at game speed.)
				local prev, prevAt = leg.clipFootPrev, leg.clipFootAt
				leg.clipFootPrev, leg.clipFootAt = footAt, now
				-- (and on the very frame the clip takes it, with nothing to go by yet: out of a deep crouch a
				-- boss's straight leg went 3 studs through the floor for that one frame)
				local fresh = not (prev and prevAt and now - prevAt < 0.1)
				if fresh or now - prevAt > 1e-3 then
					local speed = fresh and 0 or flat(footAt - prev).Magnitude / (now - prevAt)
					-- (and a kneeling foot, its shin too flat for the ankle to lay it down, is up on its toes: knee.tuck)
					local clear = min(speed * 0.04, 0.12 * leg.L)
					if knee and knee.ankle then
						local shin = hip.Rotation * sub.Transform.Rotation * clipKnee
						clear = max(clear, knee.tuck or 0, dips(leg, shin, footFlat(leg, shin, 0, 0, spinD)) - 0.04)
						leg.clear = clear
					end
					local under = leg.pos.Y + clear - footAt.Y
					if under > 1e-3 and knee then
						raised = footAt + Vector3.new(0, under, 0) -- (the knee bends for it)
					elseif under > 1e-3 then
						local give = min(under, leg.L * MotionProfiles.MaxGive)
						sub.Transform = CFrame.new(hip:VectorToObjectSpace(Vector3.new(0, give, 0))) * sub.Transform
					end
				end
			end
			if not raised then
				if knee and knee.ankle then
					-- (the clip's, or square to the shin, in the air; near the floor it lies flat on it, and the
					-- toes and heel never point through it)
					local hip = hipFrame(motors, sub, core.Transform, legsJoint and legsJoint.Transform or nil)
					local up = (hip.Position + hip:VectorToWorldSpace(sub.Transform:VectorToWorldSpace(clipRest))).Y - leg.pos.Y
					local flatFoot = footFlat(leg, hip.Rotation * sub.Transform.Rotation * clipKnee, 0, 0, spinD)
					local held = skip[knee.ankle.Name] and knee.ankle.Transform.Rotation or flatFoot:Lerp(CFrame.identity, smooth(up / 0.6))
					knee.ankle.Transform = offFloor(leg, hip.Rotation * sub.Transform.Rotation * clipKnee, held, flatFoot, up)
					local need = dips(leg, hip.Rotation * sub.Transform.Rotation * clipKnee, flatFoot)
					knee.tuck = need > 0.04 and tuckFor(g, knee, need, now) or 0
				end
				if knee and knee.shinTips then
					clipDeep = max(clipDeep, sunk(leg, hipFrame(motors, sub, core.Transform, legsJoint and legsJoint.Transform or nil), sub.Transform, clipKnee, 0) - PRESS)
				end
				continue
			end
		end
		local clipTransform = type(clipShare) == "number" and sub.Transform or nil
		local hip = hipFrame(motors, sub, core.Transform, legsJoint and legsJoint.Transform or nil)
		local L = leg.L
		local turn, pitch, over = 0, 0, nil
		if knee and knee.ankle and g.rootCF and clipShare ~= true then
			turn, pitch, over = footTurn(g, leg)
			if pivotOn == leg.side and leg.planted and leg.sole then
				leg.pivotTurn = leg.pivotTurn or turn
				turn = leg.pivotTurn + pivotYaw
				over = flat(CFrame.Angles(0, leg.pivotTurn, 0) * leg.sole - CFrame.Angles(0, turn, 0) * leg.sole)
				local look = g.rootCF.LookVector
				leg.facing = math.atan2(-look.X, -look.Z) + turn -- (it stands the way it ends up)
			else
				leg.pivotTurn = nil
			end
		end
		local d = (raised or posOf(leg)) - hip.Position
		if clipTransform then
			-- partly the clip's (a kick going out or coming back): the FOOT goes between the clip's
			-- foot and its spot, held up off the floor by its share, so it lifts off and sets down
			-- on the spot (blending the leg's angle instead swept it round along the floor: live,
			-- the roundhouse's foot slid 0.6 coming back)
			local clipFoot = hip.Position + hip:VectorToWorldSpace(clipTransform:VectorToWorldSpace(clipRest))
			local from = posOf(leg)
			if leg.handBack and g.rootCF then
				-- coming back: it sets down under its hip as it stands now (the spot under where the
				-- kick went out is a stretch away once the body has turned back over: live at game
				-- speed the spinning back kick's foot came down there and dragged 1 stud home), and
				-- the gait stands it there when the clip lets go
				local rest = hip.Position + hip:VectorToWorldSpace(leg.restDir) * L
				from = Vector3.new(rest.X, leg.pos.Y, rest.Z)
				leg.clipWorld = toWorld(g.rootCF, Vector3.new(rest.X, 0, rest.Z))
			end
			local p = from:Lerp(clipFoot, clipShare)
			p = Vector3.new(p.X, max(p.Y, leg.pos.Y + 0.25 * L * clipShare), p.Z)
			d = p - hip.Position
		end
		-- (down on the floor an ankle can't lay the foot flat under a shin lying down: it rests on its toes, or
		-- its heel, the ankle held up by that much. Live, getting up off its front the Titan's toes
		-- were 1.9 studs through the floor. And so in any fold too deep for the ankle: the Storm Beast's paws, 0.7,
		-- spinning low at the end of its maul)
		if knee and knee.ankle and not raised then
			d += Vector3.new(0, knee.tuck or 0, 0)
		end
		leg.over = nil
		if over and not raised and not clipTransform then
			leg.over = spinD and spinD:VectorToWorldSpace(over) or over -- (Gait.Room, next frame)
			d += leg.over
		end
		local transform, bend, vec, give, used = strut(g, leg, hip, d)
		-- THE FOOT (see footTurn): flat, and how far its toes or heel would still be in the floor. That much higher it rides, this
		-- very frame (a frame late, the Titan's toes were 0.4 to 0.5 through the floor each time it folded fast).
		local flatFoot, held, shin, up = nil, nil, nil, 0
		if knee and knee.ankle and (raised or clipShare ~= true) then
			-- (not a planted foot of a player's: Gait.Room keeps its shin steep enough. Lifted, the shin only lay flatter and
			-- the foot was lifted more: a hound knelt through the eyes' whole beam with its front paws in the air)
			local rides = raised or g.inGetUp or (skip and not g.airborne and (leg.planted and g.boss or clipTransform)) or false
			for try = 1, 4 do
				shin = hip.Rotation * transform.Rotation * bend
				flatFoot = footFlat(leg, shin, turn, pitch, spinD, not raised and (g.boss or not clipTransform) and ANKLE_DOWN or nil)
				up = hip.Position.Y + vec.Y + give - leg.floor
				-- (going out to the clip or coming back it is square to the shin by its share, but its toes never
				-- point through the floor: live, both of the Scrap Titan's stomps came down toes first, 1.3 under)
				held = clipTransform and offFloor(leg, shin, flatFoot:Lerp(CFrame.identity, clipShare), flatFoot, up) or flatFoot
				local tuck = raised and leg.clear or knee.tuck or 0
				local need = dips(leg, shin, held) - ((raised or g.inGetUp) and 0 or max(up - tuck, 0))
				if not rides then -- (a swinging foot's toes are the swing's business, and a run's: kept, it hovered 0.2 over every landing)
					knee.tuck = leg.planted and not g.airborne and tuck > 0.02 and tuck * 0.4 or 0
					break
				elseif need <= tuck + 0.02 or try == 4 then
					-- (let down again bit by bit, from the next frame)
					knee.tuck = need > 0.04 and max(tuck * 0.4 + 0.6 * need, 0) or tuck > 0.02 and tuck * 0.4 or 0
					break
				end
				knee.tuck, leg.clear = need, need
				d += Vector3.new(0, need - tuck, 0)
				transform, bend, vec, give, used = strut(g, leg, hip, d)
			end
		end
		L = used
		if give > 1e-4 then
			transform = CFrame.new(hip:VectorToObjectSpace(Vector3.new(0, give, 0))) * transform
		end
		if DEBUG_ON and state.model and state.model:GetAttribute("GaitDebug") and leg.planted then
			-- (Studio only: why a planted foot isn't where it was put)
			local over = d.Magnitude - L
			if over > 0.02 or (fadeK and fade.From[leg.name]) then
				local n = state.model:GetAttribute("GaitDebug")
				if n > 0 then
					state.model:SetAttribute("GaitDebug", n - 1)
					print(string.format("[GAITDBG] %s over %.3f fade %s hipY %.3f footY %.3f horiz %.3f coreY %.3f coreP %.3f legsY %.3f s %.2f", leg.name, over, tostring(fadeK), hip.Position.Y, leg.pos.Y, flat(leg.pos - hip.Position).Magnitude, core.Transform.Y, select(1, core.Transform:ToEulerAnglesXYZ()), legsJoint and legsJoint.Transform.Y or 0, leg.s))
					local dc = g.outCore and g.outCore:ToObjectSpace(core.Transform)
					if dc then local rx, ry, rz = dc:ToEulerAnglesXYZ(); print(string.format("[GAITDBG]   core vs gait: pos %.3f %.3f %.3f  rot %.3f %.3f %.3f", dc.X, dc.Y, dc.Z, rx, ry, rz)) end
				end
			end
		end
		-- (a planted foot isn't blended out of the clip's last frame: its angle there was for the
		-- body as the clip had it, and the body is moving back now. Live: blended, the standing
		-- foot slid 0.25-0.3 and back as every kick ended)
		-- (nor a foot lifting off its spot: only a leg a clip had is brought back out of it. An idle habit has none, and a
		-- body setting off as one let go swung its foot with the knee held straight, 0.5 to 4.7 along the floor and through it)
		if leg.planted then
			leg.fromClip = nil
		end
		if fadeK and fade.From[leg.name] and leg.fromClip then
			transform = fade.From[leg.name]:Lerp(transform, fadeK)
			if bend and fade.From[knee.motor.Name] then
				bend = fade.From[knee.motor.Name]:Lerp(bend, fadeK)
			end
		end
		sub.Transform = transform
		if knee and knee.shinTips and (clipShare or leg.fromClip or g.legsClip) then
			clipDeep = max(clipDeep, sunk(leg, hip, transform, bend, 0) - PRESS)
		end
		if knee then
			knee.motor.Transform = bend
			if clipShare == true then -- (the clip turns it: set down again it faces with the body)
				leg.facing, leg.liftFacing = nil, nil
			end
			if held then
				if fadeK and leg.fromClip and not raised then -- (brought back out of a clip, above: its shin is not where it was)
					flatFoot = footFlat(leg, hip.Rotation * transform.Rotation * bend, turn, pitch, spinD, (g.boss or not clipTransform) and ANKLE_DOWN or nil)
					held = clipTransform and offFloor(leg, hip.Rotation * transform.Rotation * bend, flatFoot:Lerp(CFrame.identity, clipShare), flatFoot, up) or flatFoot
				end
				knee.ankle.Transform = held
			end
		end
	end
	g.shinRoom = nil
	-- (Gait.Room knows where a leg the clip has a share in is only from here: how deep it was, for the next frame)
	g.clipDeep = clipDeep > -math.huge and clipDeep or nil
end

-- How far a body getting up comes up for the knees folded under it, as it is posed now: live, a hound's thigh went 0.5 through the
-- floor for a third of a second as it rolled off its back.
function Gait.KneeLift(state): number
	return state.gait and state.gait.inGetUp and max(-Gait.Room(state, true, true, true), 0) or 0
end

-- Does this model use the gait? (player-built Nightmares, and the bosses that walk on planted feet)
function Gait.Applies(model: Model): boolean
	local bossId = model:GetAttribute("BossId")
	if bossId then
		return MotionProfiles.Bosses[bossId] ~= nil and model:GetAttribute("FootOffset") ~= nil
	end
	return model:GetAttribute("BodyParts") ~= nil
end


return Gait
