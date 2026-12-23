--[[
	Chains  (ModuleScript, client)
	Location: StarterPlayerScripts/Controllers/Chains

	What a Nightmare trails behind it: a tail's lengths, a tentacle's coils past its elbow, the hands of
	its wings (NightmareAssembler: motors "Chain_<Slot>_<Link>", from a part's `Chain`). Each link hangs
	on a spring from the one before and has weight of its own: when that one turns, it is left behind,
	swings through and settles, so a strike whips out to the tip and a stop runs down the tail.

	Clips move the first joint (Joint_Tail, Sub_<Side>Arm_Fore, Sub_Back_<side>) and the rest follows. A clip
	may also key "Chain_Tail": how far every length of the tail is bent from the one before (+X uncurls it). Chains.Step runs last in the frame, when everything above the links is where it will be.
]]

local Chains = {}

local min, clamp, sin, rad = math.min, math.clamp, math.sin, math.rad

-- Stiff: how hard it is pulled straight. Damp: how soon it settles. Lag: how much of a turn above it is
-- left behind. Most: how far it may bend (radians). Sway: what it does by itself (degrees each way, about
-- each axis), Rate of it, and how far behind the link before (Phase).
-- Curl: how much of the bend at a tentacle's elbow each link past it takes up too: it coils, not hinges.
local KINDS = {
	Tentacle = { Stiff = 75, Damp = 7, Lag = 0.75, Most = 0.9, Sway = Vector3.new(9, 3, 6), Rate = 1.7, Phase = 0.9, Curl = 0.55 },
	Tail = { Stiff = 70, Damp = 6, Lag = 0.7, Most = 0.5, Sway = Vector3.new(3.5, 5, 0), Rate = 1.5, Phase = 0.8 },
	Metal = { Stiff = 260, Damp = 9, Lag = 0.5, Most = 0.22, Sway = Vector3.new(0.6, 1.2, 0), Rate = 2.2, Phase = 0.6 }, -- (loose pipe, rattling in its clamps)
	Wing = { Stiff = 170, Damp = 13, Lag = 0.8, Most = 0.7, Sway = Vector3.new(0, 3, 0), Rate = 1.3, Phase = 0.4 },
}

local function kindOf(name: string, tail: string?): string
	if name:find("^Chain_Back_") then
		return "Wing"
	elseif name:find("Arm_") then
		return "Tentacle"
	end
	return tail == "BentMetalTail" and "Metal" or "Tail"
end

local function build(state)
	local byPart, links = {}, {}
	local count = 0
	for _, motor in state.motors do
		count += 1
		if motor.Part1 then
			byPart[motor.Part1] = motor
		end
	end
	local tail = (state.model:GetAttribute("BodyParts") or ""):match("Tail=(%w+)")
	for name, motor in state.motors do
		if name:sub(1, 6) == "Chain_" and motor.Part0 and motor.Part1 then
			-- the joints from the body's root down to this one
			local above, part, guard = {}, motor.Part0, 0
			while part and byPart[part] and guard < 12 do
				table.insert(above, 1, byPart[part])
				part = byPart[part].Part0
				guard += 1
			end
			local first = above[#above]
			while first and first.Name:sub(1, 6) == "Chain_" do
				first = byPart[first.Part0]
			end
			table.insert(links, {
				motor = motor, above = above, first = first, depth = #above,
				kind = KINDS[kindOf(name, tail)],
				side = name:find("_L_") and -1 or 1,
				bend = Vector3.zero, spin = Vector3.zero, frame = nil,
				seed = (#name * 7 + name:byte(-1)) % 6,
			})
		end
	end
	-- (each after the one it hangs from)
	table.sort(links, function(a, b)
		return a.depth < b.depth
	end)
	return { Links = links, Count = count }
end

local function limited(v: Vector3, most: number): Vector3
	local m = v.Magnitude
	return m > most and v * (most / m) or v
end

-- `rootCF` is where the body is drawn this frame.
function Chains.Step(state, rootCF: CFrame, dt: number, now: number)
	local chains = state.chains
	local count = 0
	for _ in state.motors do
		count += 1
	end
	if not chains or chains.Count ~= count then
		chains = build(state)
		state.chains = chains
	end
	if #chains.Links == 0 or dt <= 0 then
		return
	end
	for _, link in chains.Links do
		local kind = link.kind
		local motor = link.motor
		local frame = rootCF.Rotation
		for _, joint in link.above do
			frame = frame * joint.C0.Rotation * joint.Transform.Rotation * joint.C1.Rotation:Inverse()
		end
		frame = frame * motor.C0.Rotation
		-- how fast what it hangs from is turning, in its own frame
		local turn = Vector3.zero
		if link.frame and dt < 0.12 then
			local axis, angle = (link.frame:Inverse() * frame):ToAxisAngle()
			if angle == angle and angle > 1e-5 then
				turn = limited(axis * (angle / dt), 16)
			end
		else
			link.bend, link.spin = Vector3.zero, Vector3.zero
		end
		link.frame = frame
		local wave = now * kind.Rate + link.seed - link.depth * kind.Phase
		local rest = Vector3.new(sin(wave) * rad(kind.Sway.X), sin(wave * 0.8 + 1) * rad(kind.Sway.Y) * link.side, sin(wave * 0.63 + 2) * rad(kind.Sway.Z))
		local held = state.trail and link.motor.Name:find("^Chain_Tail_") and state.trail
		if held then
			rest += held
		end
		if kind.Curl and link.first then
			rest += Vector3.new((link.first.Transform:ToEulerAnglesXYZ()) * kind.Curl, 0, 0)
		end
		-- its own motion, less the turn it was left behind by, on its spring
		local left = dt
		while left > 1e-4 do
			local h = min(left, 1 / 90)
			left -= h
			local rate = link.spin - turn * kind.Lag
			link.spin += ((rest - link.bend) * kind.Stiff - rate * kind.Damp) * h
			link.bend += rate * h
			local far = link.bend - rest
			if far.Magnitude > kind.Most then
				link.bend = rest + far.Unit * kind.Most
				link.spin *= 0.8
			end
		end
		local b = link.bend
		motor.Transform = CFrame.Angles(clamp(b.X, -1.6, 1.6), clamp(b.Y, -1.6, 1.6), clamp(b.Z, -1.6, 1.6))
	end
end

return Chains
