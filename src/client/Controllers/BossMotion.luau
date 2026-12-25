--[[
	BossMotion  (ModuleScript, client)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/BossMotion

	How each boss stands and moves when it isn't attacking: every boss is its own creature, so
	each has its own idle and its own way across the floor, driven by how fast it's really
	going. BossMotion[bossId](state, motors, root, dt, now, speed, markerEvent, gait) lays that over
	the animator's base pose each frame (hit rocking stays; attack clips still override it).

	Joints: +X on arms is forward / up, Z +=toward its right; Joint_Core +X leans back, +Y turns
	left, +Z leans left; Knee -X bends the shin back; Sub_Legs +X forward.
]]

local BossMotion = {}

local function add(motor: Motor6D?, cframe: CFrame)
	if motor then
		motor.Transform = motor.Transform * cframe
	end
end

local function angles(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- SCRAP TITAN: tons of walking scrap on planted feet (Gait, with its stride from
-- MotionProfiles.Bosses). What is its own is everything over them: the whole mass is thrown onto
-- each foot as it comes down and the plates ring with it; the wrecking ball hangs from the shoulder
-- and swings on its own weight, late, off every step, stop and turn; the magnet is carried ready,
-- twitching; the head doesn't turn, it RATCHETS round, notch by notch, like a rusted crane. Standing,
-- it heaves with the reactor and shifts from foot to foot. In OVERDRIVE it hunches and shakes.
local TAU = 2 * math.pi
local function swingOn(x: number, v: number, target: number, k: number, damping: number, dt: number): (number, number)
	local steps = math.max(1, math.ceil(dt * 120))
	local h = dt / steps
	for _ = 1, steps do
		v += ((target - x) * k - v * damping) * h
		x += v * h
	end
	return x, v
end
function BossMotion.ScrapTitan(state, motors, _root, dt: number, now: number, _speed: number, _markerEvent, gait)
	local g = state.gait
	if not gait or not g then
		return
	end
	local t = state.titan
	if not t then
		t = {
			ball = 0, ballV = 0, out = 0, outV = 0, fore = 0, foreV = 0, magnet = 0, magnetV = 0,
			head = 0, headV = 0, notch = 0, nextNotch = 0, goal = 0,
			side = 1, nextShift = now + 4, shift = 0, shiftV = 0, ring = 0, over = 0, step = 0,
			rng = Random.new(),
		}
		state.titan = t
	end
	dt = math.min(dt, 1 / 15)
	local move = gait.moveFrac
	local idle = 1 - math.clamp(move * 1.6, 0, 1)
	local phase = g.phase * TAU
	local turning = g.turnRate or 0
	t.over += (((state.model:GetAttribute("Phase") or 1) >= 2 and 1 or 0) - t.over) * math.min(1, dt * 2)
	local over = t.over

	-- a foot came down: the plates ring, the jaw clacks, the ball jolts
	t.ring *= math.exp(-7 * dt)
	if g.footfall and g.footfall ~= t.step then
		t.step = g.footfall
		t.ring = 0.6 + 0.4 * move
		g.jawV -= 2.6
		t.ballV -= 0.5
	end
	local ring = math.sin(now * 74) * t.ring

	-- the weight: over whichever foot it is on (the right one from 0 to half the cycle)
	if now >= t.nextShift then
		t.side = -t.side
		t.nextShift = now + t.rng:NextNumber(4.5, 8.5)
	end
	local lean = math.sin(phase) * move + t.side * 0.8 * idle
	t.shift, t.shiftV = swingOn(t.shift, t.shiftV, lean, 14 + 60 * move, 6 + 8 * move, dt)
	local heaveRate = 1.15 + 1.5 * over
	local heave = math.sin(now * heaveRate + state.seed)
	local shake = over * (math.noise(now * 19, state.seed) + ring * 0.2)
	add(motors.Joint_Core, CFrame.new(0.34 * t.shift, -0.12 * math.abs(t.shift) * idle + heave * 0.06 * idle, 0)
		* angles(heave * 1.5 * idle - 7 * over + ring * 0.5 + shake * 1.2, shake, -4.2 * t.shift + shake * 1.4))

	-- the head: a notch at a time toward where it is looking
	if now >= t.nextNotch then
		if math.abs(t.goal - t.notch) < 4 then
			t.goal = t.rng:NextNumber(-34, 34) * idle
			t.nextNotch = now + t.rng:NextNumber(1.4, 3.6) * (1 - 0.6 * over)
		else
			t.notch += math.clamp(t.goal - t.notch, -11, 11)
			t.nextNotch = now + 0.16
		end
	end
	t.head, t.headV = swingOn(t.head, t.headV, t.notch * (0.35 + 0.65 * idle), 420, 22, dt)
	add(motors.Joint_Head, angles(-heave * 1.2 * idle + 5 * over + ring * 1.6, t.head, 2.6 * t.shift + shake * 1.5))

	-- the ball: a pendulum off the shoulder, driven by the stride and by the body starting, stopping
	-- and turning under it; the forearm trails it
	local drive = -math.cos(phase) * 24 * move + math.clamp(g.accel.Z * 0.55, -26, 26)
	t.ball, t.ballV = swingOn(t.ball, t.ballV, math.rad(drive), 21, 2.6, dt)
	t.out, t.outV = swingOn(t.out, t.outV, math.clamp(math.abs(turning) * 0.16 - turning * 0.08, -0.1, 0.6), 21, 3, dt)
	t.fore, t.foreV = swingOn(t.fore, t.foreV, math.clamp(-t.ballV * 0.16, -0.05, 0.5), 60, 7, dt)
	add(motors.Joint_RightArm, angles(9 + math.deg(t.ball) + heave * 2 * idle, 0, 13 + math.deg(t.out) + 2 * t.shift))
	add(motors.Sub_RightArm_Fore, angles(math.max(9 + 8 * over + math.deg(t.fore), 0), 0, 0))
	-- the magnet: up and ready, hunting for something to pull
	t.magnet, t.magnetV = swingOn(t.magnet, t.magnetV, math.rad(math.cos(phase) * 9 * move), 40, 7, dt)
	local hunt = math.noise(now * 0.9, state.seed + 7)
	add(motors.Joint_LeftArm, angles(20 + 8 * over + math.deg(t.magnet) - heave * 2 * idle, 0, -13 + 6 * hunt * idle + 2 * t.shift))
	add(motors.Sub_LeftArm_Fore, angles(36 + 10 * over + 22 * hunt * idle + 5 * ring, 0, 0))
end

-- MIRROR WARDEN: floats, and never hurries. It hangs on guard, blade level, mirror up, drifting on a
-- slow figure of eight and leaning into where it glides. The crystal tail is the only loose thing
-- about it: three joints on their own weight, streaming out behind whatever the body really does (its
-- attacks too: measured off the body as drawn). Now and then it stops dead and tilts its head at
-- you, sharply, like a thing that has seen people do that. CRACKED, it flickers: for an instant
-- it is somewhere else, and back, and the crown never quite settles.
function BossMotion.MirrorWarden(state, motors, root, dt: number, now: number, _speed: number)
	local core = motors.Joint_Core and motors.Joint_Core.Part1
	if not core then
		return
	end
	local w = state.warden
	if not w then
		w = {
			v = Vector3.zero, turn = 0, lean = Vector3.zero, tail = {}, crown = 0, crownV = 0, blade = 0, bladeV = 0,
			tilt = 0, tiltV = 0, tiltTo = 0, nextTilt = now + 5, cracked = 0, nextGlitch = now, glitch = CFrame.identity, glitchTo = 0,
			rng = Random.new(),
		}
		for i = 1, 3 do
			w.tail[i] = { x = 0, xv = 0, z = 0, zv = 0 }
		end
		state.warden = w
	end
	dt = math.clamp(dt, 1 / 500, 1 / 15)
	-- how the body really moved since the last frame (a blink across the arena isn't a movement)
	local at = core.CFrame
	if w.at then
		local moved = (at * CFrame.new(0, -4, 0)).Position - (w.at * CFrame.new(0, -4, 0)).Position
		local v = moved.Magnitude < 6 and at:VectorToObjectSpace(moved / dt) or w.v
		v = v.Magnitude > 45 and v.Unit * 45 or v
		w.v = w.v:Lerp(v, math.min(1, dt * 14))
		local _, yaw = w.at:ToObjectSpace(at):ToEulerAnglesYXZ()
		w.turn += (math.clamp(yaw / dt, -9, 9) - w.turn) * math.min(1, dt * 14)
	end
	w.at = at
	local glide = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	w.lean = w.lean:Lerp(Vector3.new(math.clamp(glide.X / 18, -1.3, 1.3), 0, math.clamp(glide.Z / 18, -1.3, 1.3)), math.min(1, dt * 3.5))
	local lean = w.lean
	local still = 1 - math.clamp(lean.Magnitude * 2.5, 0, 1)
	w.cracked += (((state.model:GetAttribute("Phase") or 1) >= 2 and 1 or 0) - w.cracked) * math.min(1, dt * 2)

	local a = now * 0.8 + state.seed
	-- CRACKED: for a frame or three it is a step away from itself
	if now >= w.nextGlitch then
		if w.glitchTo > now or w.cracked < 0.5 then
			w.glitch, w.glitchTo = CFrame.identity, 0
			w.nextGlitch = now + w.rng:NextNumber(0.35, 1.7)
		else
			w.glitch = CFrame.new(w.rng:NextNumber(-0.7, 0.7), w.rng:NextNumber(-0.25, 0.35), 0) * angles(w.rng:NextNumber(-7, 7), w.rng:NextNumber(-12, 12), w.rng:NextNumber(-8, 8))
			w.glitchTo = now + 1
			w.nextGlitch = now + w.rng:NextNumber(0.03, 0.09)
		end
	end
	add(motors.Joint_Core, w.glitch * CFrame.new(math.sin(a) * 0.4, 0.35 + math.sin(a * 2) * 0.22, 0)
		* angles(lean.Z * 21 - 3 * still, math.sin(a * 0.5) * 5 * still, -lean.X * 17 - math.cos(a) * 2.2))

	-- the head: level whatever the body does, but for that tilt
	if now >= w.nextTilt then
		w.tiltTo = w.tiltTo == 0 and still > 0.4 and w.rng:NextNumber(14, 24) * (w.rng:NextNumber() < 0.5 and -1 or 1) or 0
		w.nextTilt = now + (w.tiltTo == 0 and w.rng:NextNumber(3.5, 8) * (1 - 0.6 * w.cracked) or w.rng:NextNumber(0.7, 1.6))
	end
	w.tilt, w.tiltV = swingOn(w.tilt, w.tiltV, w.tiltTo, 700, 38, dt)
	add(motors.Joint_Head, angles(-lean.Z * 16 + 1, -math.sin(a * 0.5) * 5 * still, lean.X * 12 + w.tilt))

	-- the crown rides over it, a beat behind, up when the body drops away under it
	w.crown, w.crownV = swingOn(w.crown, w.crownV, math.clamp(-w.v.Y * 0.05, -0.6, 1.2) + math.sin(a * 1.7) * 0.1, 90, 7, dt)
	local jitter = w.cracked * 0.16
	add(motors.Sub_Head_Crown, CFrame.new(math.noise(now * 13, state.seed) * jitter * 2, 0.15 + w.crown + math.noise(now * 11, 9) * jitter, 0)
		* angles(0, math.sin(a * 0.7) * 10 + math.noise(now * 9, 4) * 60 * w.cracked, -w.tilt * 0.3))

	-- the tail: each joint hangs back off the way the one before it is going, and swings past
	local bias = { -5, -9, -11 }
	for i, seg in w.tail do
		local share = ({ 0.42, 0.34, 0.3 })[i]
		local wave = math.sin(a * 1.9 - i * 0.9)
		local backTo = math.clamp(w.v.Z * 2.1, -72, 60) * share + bias[i] + wave * 3.5
		local sideTo = math.clamp(-w.v.X * 2.1 + w.turn * 9, -65, 65) * share + math.sin(a * 1.1 - i * 0.8) * 3.5
		seg.x, seg.xv = swingOn(seg.x, seg.xv, backTo, 95 - 22 * i, 9 - 1.6 * i, dt)
		seg.z, seg.zv = swingOn(seg.z, seg.zv, sideTo, 95 - 22 * i, 9 - 1.6 * i, dt)
		add(motors["Sub_Tail_" .. i], angles(math.clamp(seg.x, -75, 60), 0, math.clamp(seg.z, -60, 60)))
	end

	-- ON GUARD (WardenPoses GUARD): the point stays on you; it breathes along the blade, no more
	w.blade, w.bladeV = swingOn(w.blade, w.bladeV, math.clamp(lean.Z * 26 + w.turn * 3, -30, 30), 60, 9, dt)
	local breath = math.sin(a * 1.6)
	add(motors.Joint_RightArm, angles(10 + breath * 1.5 + w.blade * 0.4, 0, 20 + math.cos(a) * 2))
	add(motors.Sub_RightArm_Fore, angles(44 - breath * 2, 0, 0))
	add(motors.Sub_RightArm_Hand, angles(44 - lean.Z * 21 + w.blade * 0.5 + breath + math.noise(now * 17, 2) * 7 * w.cracked, w.turn * -4, 0))
	local up, fore = 24 - lean.Z * 8, 60 + breath * 2
	add(motors.Joint_LeftArm, angles(up, 0, -8 - math.clamp(lean.X, -1, 1) * 8))
	add(motors.Sub_LeftArm_Fore, angles(fore, 0, 0))
	-- (the mirror, turned on the wrist to face you square)
	add(motors.Sub_LeftArm_Hand, angles(-up - fore - lean.Z * 21 + 3 * still, 0, 8 + math.sin(a * 1.3) * 3))
end

-- STORM BEAST: a hunting cat, on planted paws (Gait, with its stalk, lope and bound from
-- MotionProfiles.Bosses). What is its own: it goes low, shoulders working one after the other under a
-- head that stays dead level and does not leave you; the tail is three joints on their own weight,
-- lashing when it stands, streaming when it runs, cracking round when it turns. Its sides pump. Every few
-- seconds the charge runs up it: a shiver, nose to tail, and the mane stands up. SUPERCHARGED the
-- mane never lies down and it can't keep still.
function BossMotion.StormBeast(state, motors, _root, dt: number, now: number, _speed: number, _markerEvent, gait)
	local g = state.gait
	if not gait or not g then
		return
	end
	local b = state.beast
	if not b then
		b = {
			tail = {}, mane = 0, maneV = 0, look = 0, lookV = 0, lookTo = 0, nextLook = now + 2, ear = 0, low = 0,
			shiver = 0, nextShiver = now + 3, flick = 0, nextFlick = now + 1.5, over = 0, step = 0, jaw = 0, breath = 0,
			rng = Random.new(),
		}
		for i = 1, 3 do
			b.tail[i] = { x = 0, xv = 0, y = 0, yv = 0 }
		end
		state.beast = b
	end
	dt = math.clamp(dt, 1 / 500, 1 / 15)
	local move = gait.moveFrac
	local idle = 1 - math.clamp(move * 1.6, 0, 1)
	local phase = g.phase * TAU
	local turning = g.turnRate or 0
	b.over += (((state.model:GetAttribute("Phase") or 1) >= 2 and 1 or 0) - b.over) * math.min(1, dt * 2)
	local over = b.over

	-- the body as drawn: how it really moves (its attacks throw the tail about too)
	local core = motors.Joint_Core and motors.Joint_Core.Part1
	local pitchRate, yawRate = 0, turning
	if core then
		if b.at then
			local x, y = b.at:ToObjectSpace(core.CFrame):ToEulerAnglesYXZ()
			pitchRate, yawRate = math.clamp(x / dt, -9, 9), math.clamp(y / dt, -9, 9)
		end
		b.at = core.CFrame
	end

	-- the shiver
	if now >= b.nextShiver then
		b.shiver = 1
		b.nextShiver = now + b.rng:NextNumber(4, 8) * (1 - 0.65 * over)
	end
	b.shiver *= math.exp(-3.2 * dt)
	local shake = math.sin(now * 61) * b.shiver * math.clamp((1 - b.shiver) * 6, 0, 1)

	-- low, breathing hard; the weight rolls from shoulder to shoulder over the front paws
	b.low += ((0.35 + 0.35 * move) - b.low) * math.min(1, dt * 3)
	b.breath += dt * (2.4 + 2.6 * move + 1.4 * over)
	local breath = math.sin(b.breath)
	local roll = math.sin(phase + 1) * 2.6 * move
	g.stoop = b.low - breath * 0.07 -- (the gait fits its next frame to it)
	add(motors.Joint_Core, CFrame.new(0, -b.low + breath * 0.07, 0)
		* angles(-1.5 + breath * 0.7 * idle, math.sin(phase) * 3 * move, roll + shake * 2))

	-- the head: level, and on you; standing, it casts about, quick, and holds
	if now >= b.nextLook then
		b.lookTo = b.lookTo == 0 and b.rng:NextNumber(-30, 30) or 0
		b.nextLook = now + (b.lookTo == 0 and b.rng:NextNumber(1.8, 4) or b.rng:NextNumber(0.5, 1.3))
	end
	b.look, b.lookV = swingOn(b.look, b.lookV, b.lookTo * idle, 130, 19, dt)
	add(motors.Joint_Head, angles(-3 - 5 * move + breath * 1.2 * idle, b.look - math.sin(phase) * 3 * move + math.clamp(turning * 5, -16, 16), -roll * 0.8 + shake * 7 + b.look * 0.14))
	-- (panting)
	b.jaw += ((4 + 6 * move + 5 * over) - b.jaw) * math.min(1, dt * 4)
	add(motors.Sub_Head_Jaw, angles(-math.max(b.jaw + breath * 3.4 + math.abs(shake) * 6, 0), 0, 0))
	b.mane, b.maneV = swingOn(b.mane, b.maneV, -5 - 17 * over - 24 * b.shiver - 3 * breath + math.clamp(pitchRate * 3, -14, 14) + 7 * move, 160, 11, dt)
	add(motors.Sub_Mane, angles(b.mane, 0, shake * 5))

	-- the tail: thrown by the root, each joint after the one before it; now and then the end of it flicks
	if now >= b.nextFlick then
		b.flick = b.rng:NextNumber() < 0.5 and -1 or 1
		b.nextFlick = now + b.rng:NextNumber(1.2, 3.4) * (1 - 0.5 * over)
	end
	b.flick *= math.exp(-6 * dt)
	local lash = now * (2.1 + 1.6 * over) + state.seed
	local bias = { 14 - 12 * move, -9 + 5 * move, -16 + 9 * move } -- (hung down and curled up at the end; out straight at a run)
	for i, seg in b.tail do
		local side = math.sin(lash - i * 0.95) * ({ 15, 17, 19 })[i] * (1 - 0.55 * move) - math.clamp(yawRate * 7, -34, 34) + b.flick * ({ 0, 16, 46 })[i]
		local up = bias[i] + math.sin(phase - i * 0.8) * 5 * move - math.clamp(pitchRate * 5, -24, 24)
		seg.x, seg.xv = swingOn(seg.x, seg.xv, up, 120 - 22 * i, 11 - 1.6 * i, dt)
		seg.y, seg.yv = swingOn(seg.y, seg.yv, side, 120 - 22 * i, 11 - 1.6 * i, dt)
		local motor = motors[i == 1 and "Joint_Tail" or "Sub_Tail_" .. i]
		if motor then
			motor.Transform = angles(math.clamp(seg.x, -55, 65), math.clamp(seg.y, -62, 62), 0)
		end
	end
end

-- ABYSSAL MAW: a column of muscle out of the floor, never still, because the water it comes from never is. One
-- slow wave starts at the floor and climbs it, and each tentacle passes on a wave of its own; the jaws
-- open and shut with its breath, and now and then they work, one after the other, tasting. The head stays on
-- you however the body goes. It moves by sliding its length through the floor: leaning into it, the wave
-- quicker, the tentacles left trailing. THE ABYSS OPEN: faster, wider, and it never quite shuts its mouth.
-- (It moves about the pose its clips begin and end in: MawPoses.REST.)
local MAW_SHARE = { 0.28, 0.34, 0.38 }
local MAW_CURL = { 0.14, 0.18, 0.21, 0.23, 0.24 }
function BossMotion.AbyssalMaw(state, motors, root, dt: number, now: number, _speed: number)
	local w = state.maw
	if not w then
		w = {
			clock = state.seed, over = 0, turn = 0, drift = Vector3.zero, taste = -9, nextTaste = now + 3, breath = 0,
			arms = {}, rng = Random.new(),
		}
		for _, side in { "RightArm", "LeftArm" } do
			w.arms[side] = { x = 0, xv = 0, z = 0, zv = 0 }
		end
		state.maw = w
	end
	dt = math.clamp(dt, 1 / 500, 1 / 15)
	w.over += (((state.model:GetAttribute("Phase") or 1) >= 2 and 1 or 0) - w.over) * math.min(1, dt * 2)
	local over = w.over
	local v = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	v = Vector3.new(math.clamp(v.X, -14, 14), 0, math.clamp(v.Z, -14, 14))
	w.drift = w.drift:Lerp(v, math.min(1, dt * 3))
	local drift = w.drift
	local go = math.clamp(drift.Magnitude / 6, 0, 1)
	w.turn += (math.clamp(root.AssemblyAngularVelocity.Y, -5, 5) - w.turn) * math.min(1, dt * 5)
	w.clock += dt * (1.15 + 1.1 * go + 0.7 * over)
	w.breath += dt * (1.5 + 0.8 * go + 1.3 * over)
	local a = w.clock

	-- the body: the wave climbing it, over the lean of the rest pose and of the way it is going
	local lean = -10 + drift.Z * 1.7
	local roll = -drift.X * 1.7
	local big = 1 + 0.35 * over
	add(motors.Joint_Core, CFrame.new(math.sin(a) * 0.25, math.sin(a * 0.7) * 0.4 + 0.2, 0) * angles(0, math.sin(a * 0.5) * 5, 0))
	local pitched, rolled = 0, 0
	for i, share in MAW_SHARE do
		local x = lean * share + math.sin(a - i * 1.05) * 5 * big
		local z = roll * share + math.cos(a * 0.8 - i * 1.05) * 6.5 * big
		pitched += x
		rolled += z
		add(motors["Sub_Body_" .. i], angles(x, w.turn * -5 * share, z))
	end
	-- the head: level, and on you, a little late
	add(motors.Joint_Head, angles(-pitched * 0.92 + math.sin(a - 3.6) * 3, -math.sin(a * 0.5 - 0.5) * 6 + w.turn * 7, -rolled * 0.8))

	-- the jaws: breath, and a taste of the air now and then
	if now >= w.nextTaste then
		w.taste = now
		w.nextTaste = now + w.rng:NextNumber(3.5, 8) * (1 - 0.5 * over)
	end
	local breath = 0.5 + 0.5 * math.sin(w.breath)
	for i, name in { "U", "R", "D", "L" } do
		local since = now - w.taste - i * 0.11
		local taste = since > 0 and since < 0.75 and math.sin(since / 0.75 * math.pi) or 0
		add(motors["Sub_Petal_" .. name], angles(9 + 16 * breath + 34 * over * (0.6 + 0.4 * breath) + 46 * taste, 0, 0))
	end

	-- the tentacles: coiled up in front of it, a wave running out along each; they are dragged behind
	-- whatever the body does, turning and sliding
	for side, arm in w.arms do
		local s = side == "RightArm" and 1 or -1
		local b = a * 1.25 + (s > 0 and 0 or 2.1)
		arm.x, arm.xv = swingOn(arm.x, arm.xv, math.clamp(drift.Z * 2.2, -26, 26), 16, 5, dt)
		arm.z, arm.zv = swingOn(arm.z, arm.zv, math.clamp(-drift.X * 2.4 - w.turn * 11, -40, 40), 16, 5, dt)
		local base = motors["Joint_" .. side]
		if base then
			base.Transform = angles(42 - pitched + arm.x + math.sin(b) * 9 * big, 0, (28 + 8 * over + math.cos(b * 0.8) * 9) * s + arm.z * 0.5)
		end
		for i, share in MAW_CURL do
			add(motors["Sub_" .. side .. "_" .. (i + 1)], angles((175 - 40 * go) * share + math.sin(b - i * 0.8) * 13 * big, 0, math.cos(b * 0.9 - i * 0.7) * 8 * big * s + arm.z * 0.14))
		end
	end
end

return BossMotion
