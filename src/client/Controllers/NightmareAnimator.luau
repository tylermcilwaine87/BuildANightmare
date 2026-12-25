--[[
	NightmareAnimator  (ModuleScript)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/NightmareAnimator

	Procedural, client-side animation for EVERY part combination. Instead of authoring an
	animation per creature, each joint is driven by its ROLE:

	  Joint_Core        idle breathing / floating bob, forward lean while moving,
	                    flinch on hit, lunge on bites, collapse on defeat
	  Joint_Head        idle glances, "IdleLook" personality, bite nod
	  Joint_RightArm /  idle sway, walk swing, windup -> strike -> recover on combo hits
	  Joint_LeftArm
	  Joint_Tail        lazy sway
	  Joint_Legs        hover wobble (floating legs)
	  Sub_Legs_L/R      walking stride
	  Sub_Back_L/R      wing flaps

	Writes Motor6D.Transform only (purely visual, never replicated) so it cannot affect
	server hitboxes. Models far from the camera are skipped. Phase 7 can layer authored
	AnimationTracks on top for signature parts without changing this contract.
]]

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local AnimationDefinitions = require(Shared:WaitForChild("AnimationDefinitions"))
local AbilityDefinitions = require(Shared:WaitForChild("AbilityDefinitions"))
local POSES = require(script.Parent:WaitForChild("NightmarePoses"))
local PoseCurve = require(script.Parent:WaitForChild("PoseCurve"))
local BOSS_POSES = require(script.Parent:WaitForChild("BossPoses"))
-- (the smaller joints every body may have; a boss's others are its own)
local SHARED_SUBS = { Sub_RightArm_Fore = true, Sub_LeftArm_Fore = true, Sub_Head_Jaw = true }
local BossMotion = require(script.Parent:WaitForChild("BossMotion"))
local FightAim = require(script.Parent:WaitForChild("FightAim"))
local Chains = require(script.Parent:WaitForChild("Chains"))
local RingCraft = require(script.Parent:WaitForChild("RingCraft"))
local Gait = require(script.Parent:WaitForChild("Gait"))

-- The keyframed-attack library for a model, and the asset name prefix:
-- bosses by BossId (BossPoses), Nightmares by body plan (NightmarePoses).
-- A body built from Nightmare parts moves like one, whoever's it is. (The Champion's Challenge fighters are
-- tagged "Enemy": by the tag alone none of their clips played, not a jab, a guard or a get-up. They fought
-- with the bare arm swing.)
local function isNightmareBody(model: Model): boolean
	return CollectionService:HasTag(model, "Nightmare") or model:GetAttribute("BodyParts") ~= nil
end

local function libraryFor(model: Model)
	local bossId = model:GetAttribute("BossId")
	if bossId then
		return BOSS_POSES[bossId], "Boss_" .. bossId
	end
	if isNightmareBody(model) then
		local archetype = model:GetAttribute("Archetype") or "Biped"
		return POSES[archetype], "Nightmare_" .. archetype
	end
	return nil, nil
end

local NightmareAnimator = {}

-- MarkerReached(model, actionName, markerName): a keyframed attack reached an event marker
local markerEvent = Instance.new("BindableEvent")
NightmareAnimator.MarkerReached = markerEvent.Event
local IS_STUDIO = RunService:IsStudio()

local CULL_DISTANCE = 160
local STRIKE_TIME = 0.12
-- the new locomotion foundation (Gait): Config.Animation.Foundation = false brings back the
-- old procedural walk
local GAIT_ON = Config.Animation == nil or Config.Animation.Foundation ~= false

local tracked = {} -- [Model] = state
local labCache = { Source = nil, Def = nil } -- Studio pose lab (NMScrubAction = "Lab")

-- Which limbs each action uses. Unknown actions swing both arms.
local ACTION_ARMS = {
	Combo1 = "Right",
	Combo2 = "Left",
	Combo3 = "Both",
	Swipe = "Right",
	Slam = "Both",
	Barrage = "Left",
	MagnetPull = "Both",
	Roar = "Roar",
	Ability_Melee = "Both",
	Ability_AoE = "Both",
	Ability_Pull = "Right",
	Ability_Dash = "Lunge",
	Ability_Shield = "None",
	Heavy = "Heavy",
	Ultimate = "Ultimate",
	-- the beast moves are keyframed whole-body (NightmarePoses): no procedural arm swing
	Beast_Pounce = "None",
	Beast_Roll = "None",
	Beast_TailWhip = "None",
	Beast_Headbutt = "None",
	-- UNLEASHED (possessed): whole-body keyframed blows too
	Rage_Haymaker = "None",
	Rage_Elbow = "None",
	Rage_Uppercut = "None",
	Rage_Smash = "None",
	Rage_GrabSlam = "None",
	Rage_Leap = "None",
	-- NIGHTMARE UNDERGROUND: single keyframed strikes (Config.Underground.Fight)
	UG_Jab = "None",
	UG_Cross = "None",
	UG_HookL = "None",
	UG_Uppercut = "None",
	UG_LiverHook = "None",
	UG_Overhand = "None",
	UG_Launcher = "None",
	UG_BodyBlast = "None",
	UG_SpinBackfist = "None",
	UG_DoubleSlam = "None",
	UG_Parried = "None",
	UG_Feint = "None",
	UG_Victory = "None",
	UG_VictoryChampion = "None",
	-- (the entrances and the other victory poses: UGCosmetics)
	UG_IntroContender = "None",
	UG_IntroChampion = "None",
	UG_IntroBeast = "None",
	UG_IntroMachine = "None",
	UG_IntroPredator = "None",
	UG_IntroKing = "None",
	UG_VictoryFlex = "None",
	UG_VictoryChest = "None",
	UG_VictoryBow = "None",
	UG_VictoryTrophy = "None",
	UG_VictoryBelt = "None",
	Gym_Rest = "None",
	Slip_L = "None",
	Slip_R = "None",
	PullBack = "None",
	RollUnder = "None",
	-- footwork (NightmareAIService Fight)
	StepBack = "Hop",
	Sidestep = "Hop",
	DashIn = "Lunge",
}

------------------------------------------------------------------------------------------
-- Tracking
------------------------------------------------------------------------------------------
local function untrack(model: Model)
	local state = tracked[model]
	if not state then
		return
	end
	for _, connection in state.connections do
		connection:Disconnect()
	end
	if state.hung and state.hung.Joint.Parent then -- (settleRoot's shift: never left on)
		state.hung.Joint.C0 = state.hung.C0
	end
	tracked[model] = nil
end

local function track(model: Model)
	if tracked[model] then
		return
	end
	local state = {
		model = model,
		motors = {},
		seed = math.random() * 10,
		walkPhase = 0,
		action = nil,
		actionStart = 0,
		windup = 0,
		duration = 0,
		flinch = 0,
		defeatT = 0,
		connections = {},
	}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			state.motors[d.Name] = d
		end
	end
	table.insert(state.connections, model.DescendantAdded:Connect(function(d)
		if d:IsA("Motor6D") then
			state.motors[d.Name] = d
		end
	end))
	-- the knockdown ends: get up properly instead of popping straight upright
	table.insert(state.connections, model:GetAttributeChangedSignal("Ragdolled"):Connect(function()
		if model:GetAttribute("Ragdolled") then
			if state.track then
				state.track:Stop(0)
				state.track = nil
			end
			state.pose = nil
			return
		end
		-- (dead, it stays down)
		if model:GetAttribute("Defeated") then
			return
		end
		-- up the way it came down (RagdollService: "GetUpFrom" Back / Front / SideL / SideR / Feet),
		-- in its own body plan's get-up if it has one
		local from = model:GetAttribute("GetUpFrom")
		local library = libraryFor(model)
		local name = from and ("GetUp_" .. from) or "GetUp"
		local def = (library and library[name]) or (POSES.Common and POSES.Common[name]) or (POSES.Common and POSES.Common.GetUp)
		if def then
			state.action = "GetUp"
			state.pose = { Def = def, Start = os.clock(), Speed = 1, LastT = -1 }
			-- (not a body this player is driving: that one is simulated here)
			state.stood = model:GetAttribute("PossessedBy") ~= Players.LocalPlayer.UserId and { At = os.clock() } or nil
		end
	end))
	table.insert(state.connections, model:GetAttributeChangedSignal("ActionSeq"):Connect(function()
		state.action = model:GetAttribute("ActionName")
		state.windup = model:GetAttribute("ActionWindup") or 0.25
		state.duration = model:GetAttribute("ActionDuration") or 0.6
		state.actionStart = os.clock()
		NightmareAnimator:PlayKeyframed(state)
	end))
	table.insert(state.connections, model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			untrack(model)
		end
	end))
	tracked[model] = state
end

------------------------------------------------------------------------------------------
-- Curves
------------------------------------------------------------------------------------------
-- Arm swing for an attack: raise during windup, slam during strike, settle in recovery.
-- Returns (armAngle, lungeAmount 0..1)
local function swingCurve(t: number, windup: number): (number, number)
	local raised = 2.3
	if t < windup then
		local p = windup > 0 and t / windup or 1
		return raised * (1 - (1 - p) ^ 2), 0
	elseif t < windup + STRIKE_TIME then
		local p = (t - windup) / STRIKE_TIME
		return raised + (0.35 - raised) * p, p
	end
	local p = math.clamp((t - windup - STRIKE_TIME) / 0.3, 0, 1)
	return 0.35 * (1 - p), 1 - p
end

-- Joints an AnimationTrack is driving right now (the procedural layer leaves them alone so
-- the animation shows; tails / wings / anything it doesn't key keep their procedural sway).
local currentSkip = nil
local function setTransform(motor: Motor6D?, cframe: CFrame)
	if motor and not (currentSkip and currentSkip[motor.Name]) then
		motor.Transform = cframe
	end
end

------------------------------------------------------------------------------------------
-- Keyframed attacks (NightmarePoses): an animation asset through the Animator when one
-- exists (published Id, or the editable KeyframeSequence previewed in Studio), else the
-- same keyframes evaluated here. Played at the speed that lands its "Hit" frame on the
-- server's hit (the attack's windup).
------------------------------------------------------------------------------------------
-- (how a clip moves between its keys: splines, eases, stops - see PoseCurve)
local angleAt = PoseCurve.Sample

-- every joint a pose keys anywhere (+ which one carries a position)
local poseJoints = setmetatable({}, { __mode = "k" })
-- (the joints of a leg the gait solves: hip, knee, ankle)
local function isLeg(joint: string): boolean
	return joint:sub(1, 9) == "Sub_Legs_" or joint:sub(1, 5) == "Knee_" or joint:sub(1, 6) == "Ankle_"
end
local function jointsOf(def)
	local joints = poseJoints[def]
	if not joints then
		joints = {}
		for _, key in def.Keys do
			for name, value in key do
				if type(value) == "table" and not name:match("Pos$") then
					joints[name] = true
				end
			end
		end
		poseJoints[def] = joints
	end
	return joints
end

-- the joints a clip takes from the gait: all it keys, but a leg it never turns more than
-- STANDING_LEG degrees stays the gait's (it's standing on it)
local STANDING_LEG = 35 -- (punches bend the lead leg to 26; kicks and knees swing theirs 58-105)
local LEG_FREE = 18 -- (below this a clip's leg is wholly the gait's, moment to moment)
local LEG_TAKE = 0.08 -- (seconds for a kick to take its leg off the gait)
local LEG_GIVE = 0.12 -- (and to give it back)
local clipTakes = setmetatable({}, { __mode = "k" })
local function clipJoints(def)
	-- (def.Legs: the legs a clip says it has, and from when to when: a knee it kneels on, a body
	-- toppling. How far they turn says nothing there)
	local joints = clipTakes[def]
	if not joints then
		local swing = {}
		for _, key in def.Keys do
			for name, value in key do
				if type(value) == "table" and name:sub(1, 9) == "Sub_Legs_" then
					swing[name] = math.max(swing[name] or 0, math.abs(value[1] or 0), math.abs(value[2] or 0), math.abs(value[3] or 0))
				end
			end
		end
		joints = {}
		for name in jointsOf(def) do
			-- (and the body height stays the gait's to correct, so that standing foot stays in reach)
			if name ~= "Joint_Core" and not (swing[name] and not (def.Legs and def.Legs[name]) and swing[name] <= STANDING_LEG) then
				joints[name] = true
			end
		end
		clipTakes[def] = joints
	end
	return joints
end

local function hitTime(def): number
	for _, marker in def.Markers or {} do
		if marker[2] == "Hit" then
			return marker[1]
		end
	end
	return def.Duration * 0.45
end

-- The asset id for prefix/action: published (AnimationDefinitions.Nightmare / .Boss) or, in
-- Studio, the KeyframeSequence Shared/Animations/.../<prefix>_<Action>.
local assetIds = {}
local function assetId(prefix: string, action: string): string?
	local key = prefix .. "_" .. action
	local published = (AnimationDefinitions.Nightmare and AnimationDefinitions.Nightmare[key]) or (AnimationDefinitions.Boss and AnimationDefinitions.Boss[key])
	if published and published.Id ~= "" then
		return published.Id
	end
	if not IS_STUDIO or not Config.Dev.PreviewKeyframesInStudio then
		return nil
	end
	if assetIds[key] == nil then
		assetIds[key] = false
		local folder = Shared:FindFirstChild("Animations")
		local sequence = folder and folder:FindFirstChild(key, true)
		if sequence and sequence:IsA("KeyframeSequence") then
			local ok, result = pcall(KeyframeSequenceProvider.RegisterKeyframeSequence, KeyframeSequenceProvider, sequence)
			assetIds[key] = ok and result or false
		end
	end
	return assetIds[key] or nil
end

-- Every change of clip blends over from wherever the body is right now (a clip's rest key
-- would otherwise snap the guard's hands down for a frame).
-- Does this clip turn the whole body round (a core turn of 90 degrees or more, not on a planted
-- foot)? The gait then steps the feet round with it (Gait.Body).
local spinClips = setmetatable({}, { __mode = "k" })
local function isSpin(def): boolean
	local known = spinClips[def]
	if known == nil then
		known = false
		if not def.Pivot then
			for _, key in def.Keys do
				local c = key.Joint_Core
				if c and math.abs(c[2] or 0) >= 90 then
					known = true
					break
				end
			end
		end
		spinClips[def] = known
	end
	return known
end

local function startFade(state, time: number)
	local from = {}
	for name, motor in state.motors do
		from[name] = motor.Transform
	end
	state.fade = { From = from, Start = os.clock(), Time = time }
end

local function applyFade(state, now: number)
	local fade = state.fade
	if not fade then
		return
	end
	local k = (now - fade.Start) / fade.Time
	if k >= 1 then
		state.fade = nil
		return
	end
	k = k * k * (3 - 2 * k)
	for name, from in fade.From do
		local motor = state.motors[name]
		if motor and not (currentSkip and currentSkip[name]) then
			motor.Transform = from:Lerp(motor.Transform, k)
		end
	end
end

-- When a clip really swings a leg (a kick, a knee): from it passing LEG_FREE degrees till it's back,
-- if it gets past STANDING_LEG in between; and the wind-back just before one. A lean of the standing
-- leg isn't one. (Live: Perfect Counter kicks at 1.0 s, and the 18 degree lean of that same leg in the
-- slip took it off its spot, 0.2-0.7 along the floor.)
local WIND_GAP = 0.1 -- seconds: a wind-back this close before a swing is part of it
local swingsOf = setmetatable({}, { __mode = "k" })
local function legSwings(def, joint: string)
	local said = def.Legs and def.Legs[joint]
	if said then
		return { { from = said[1], to = said[2], peak = 90, whole = true } }
	end
	local byJoint = swingsOf[def]
	if not byJoint then
		byJoint = {}
		swingsOf[def] = byJoint
	end
	local swings = byJoint[joint]
	if not swings then
		local humps, open = {}, nil
		for t = 0, def.Duration + 0.02, 0.02 do
			local x, y, z = angleAt(def, joint, math.min(t, def.Duration))
			local a = math.max(math.abs(x), math.abs(y), math.abs(z))
			if a > LEG_FREE then
				open = open or { from = t, to = t, peak = 0 }
				open.to, open.peak = t, math.max(open.peak, a)
			elseif open then
				table.insert(humps, open)
				open = nil
			end
		end
		if open then
			table.insert(humps, open)
		end
		swings = {}
		for i = #humps, 1, -1 do
			local hump, after = humps[i], swings[1]
			if hump.peak >= STANDING_LEG then
				table.insert(swings, 1, hump)
			elseif after and after == humps[i + 1] and after.from - hump.to <= WIND_GAP then
				after.from = hump.from
			end
		end
		byJoint[joint] = swings
	end
	return swings
end

-- how fast a joint moves, on average, when one clip gives way to another or to the idle (deg/s;
-- the ease peaks at half as much again: a blow moves at 1200-1800)
local BLEND_SPEED = 450

local ARM_COMBOS = { Combo1 = true, Combo2 = true, Combo3 = true }

function NightmareAnimator:PlayKeyframed(state)
	local model = state.model
	startFade(state, 0.09)
	if state.track then
		state.track:Stop(0.1)
		state.track = nil
	end
	state.pose = nil
	local library, prefix = libraryFor(model)
	-- Nightmares also share POSES.Common (any body plan: bites, slashes, get-ups...)
	local common = isNightmareBody(model) and POSES.Common or nil
	local function find(name: string)
		if library and library[name] then
			return library[name], prefix
		elseif common and common[name] then
			return common[name], "Nightmare_Common"
		end
		return nil, nil
	end
	local action = state.action
	-- an arm ability performed by the LEFT limb plays the mirrored version
	if model:GetAttribute("ActionSource") == "LeftArm" and find(action .. "_Left") then
		action ..= "_Left"
	end
	local def
	def, prefix = find(action)
	-- (the basic punches need a fist: an armless biped keeps its procedural headbutt)
	if ARM_COMBOS[action] and model:GetAttribute("Archetype") ~= "Quadruped" and not state.motors.Joint_RightArm and not state.motors.Joint_LeftArm then
		def = nil
	end
	if not def then
		return
	end
	state.action = action
	local speed = state.windup > 0.01 and hitTime(def) / state.windup or 1
	-- into the clip for as long as the joints need to get from where they are to its first pose at a
	-- believable speed (BLEND_SPEED), never past most of its windup (the hit still lands on time).
	-- Live: in a fixed 0.09 s, the forearm swung into a combo at 1760 deg/s, faster than any blow
	-- in it; chained off the last string's recovery, 1050.
	if state.fade then
		local far = 0
		for joint in jointsOf(def) do
			local from = state.fade.From[joint]
			if from and not isLeg(joint) then
				local x, y, z = angleAt(def, joint, 0)
				local _, a = (from.Rotation:Inverse() * CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))):ToAxisAngle()
				far = math.max(far, math.deg(math.abs(a)))
			end
		end
		local most = math.max(0.09, math.min(0.25, 0.6 * state.windup))
		state.fade.Time = math.clamp(far / BLEND_SPEED, 0.09, most)
	end
	local id = assetId(prefix, state.action)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if id and humanoid then
		local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, track = pcall(animator.LoadAnimation, animator, animation)
		if ok and track then
			track.Priority = Enum.AnimationPriority.Action2
			-- one connection per marker NAME for the track's life (a combo has several
			-- "BagJab" / "Whoosh" markers; each one must fire once, in order)
			local names, actionName = {}, state.action
			for _, marker in def.Markers or {} do
				names[marker[2]] = true
			end
			for name in names do
				local connection = track:GetMarkerReachedSignal(name):Connect(function()
					markerEvent:Fire(model, actionName, name)
				end)
				track.Stopped:Once(function()
					connection:Disconnect()
				end)
			end
			track:Play(0.06, 1, speed)
			state.track = track
			state.trackJoints = jointsOf(def)
			return
		end
	end
	state.pose = { Def = def, Start = os.clock(), Speed = speed, LastT = -1 }
end

-- Applies a code-evaluated keyframed attack over the procedural pose (after it).
-- a joint as a clip has it at `t`
local function clipFrame(def, joint: string, t: number): CFrame
	local x, y, z = angleAt(def, joint, t)
	local cframe = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
	for _, key in def.Keys do
		if key[joint .. "Pos"] then
			local px, py, pz = angleAt(def, joint .. "Pos", t)
			return CFrame.new(px, py, pz) * cframe
		end
	end
	return cframe
end

-- STANDING ABOUT (IdlePoses): every few seconds a body with nothing to do does something one of its own
-- parts would do. Laid over the breathing, feet planted (Gait); anything that happens to it lets it go.
local HABIT_FIRST, HABIT_EVERY, HABIT_LET_GO = { 2.5, 6 }, { 5, 11 }, 0.18
local function habitsOf(state)
	local list = {}
	for slot, id in string.gmatch(state.model:GetAttribute("BodyParts") or "", "(%w+)=(%w+)") do
		local def = POSES.Common["Idle_" .. id .. (slot == "LeftArm" and "_Left" or "")]
		if def then
			table.insert(list, def)
		end
	end
	return list
end
local function applyHabit(state, now: number, free: boolean)
	local habit = state.habit
	-- (Studio: a model's PlayHabit attribute, "Idle_<PartId>", plays that one now)
	local asked = IS_STUDIO and state.model:GetAttribute("PlayHabit")
	if asked and POSES.Common[asked] and free then
		state.model:SetAttribute("PlayHabit", nil)
		habit = { Def = POSES.Common[asked], Start = now }
		state.habit = habit
	end
	if not free then
		state.nextHabit = nil
	elseif not habit then
		state.nextHabit = state.nextHabit or now + HABIT_FIRST[1] + math.random() * (HABIT_FIRST[2] - HABIT_FIRST[1])
		if now >= state.nextHabit then
			state.habits = state.habits or habitsOf(state)
			local list = state.habits
			if #list > 0 then
				local pick = math.random(#list)
				if list[pick] == state.lastHabit then
					pick = pick % #list + 1
				end
				state.lastHabit = list[pick]
				habit = { Def = list[pick], Start = now }
				state.habit = habit
			end
			state.nextHabit = now + HABIT_EVERY[1] + math.random() * (HABIT_EVERY[2] - HABIT_EVERY[1])
		end
	end
	if not habit then
		return
	end
	local def, t = habit.Def, now - habit.Start
	if t >= def.Duration or not free then
		state.habit = nil
		return
	end
	for joint in jointsOf(def) do
		local motor = state.motors[joint]
		if joint == "Chain_Tail" then -- (not a joint: how its tail is curled, Chains)
			local x, y, z = angleAt(def, joint, t)
			state.trail = Vector3.new(math.rad(x), math.rad(y), math.rad(z)) 
		elseif motor then
			motor.Transform *= clipFrame(def, joint, t)
		end
	end
end

-- the same, for FightAim.Land: any motor (one the clip leaves alone is where it is)
local function clipPose(state)
	local def = state.pose.Def
	return function(motor, t: number): CFrame
		return jointsOf(def)[motor.Name] and clipFrame(def, motor.Name, t) or motor.Transform
	end
end

local function humanoidOf(state): Humanoid?
	return state.model:FindFirstChildOfClass("Humanoid")
end

-- the floor it stands on (or hovers over). (Not the legs' own `floor`: with knees that is its ankles' height)
local function floorUnder(state, root: BasePart): number?
	local humanoid = humanoidOf(state)
	return humanoid and root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
end

local CATCH_UP = 0.6 -- (how much faster a clip runs making up a hit-stop: 0.04 s in 0.07)
local function applyPose(state, now: number, dt: number)
	local pose = state.pose
	local def = pose.Def
	-- HIT-STOP: the attacker's clip holds on the contact frame for a moment, and then makes that time up before its
	-- next blow: the server's blows don't wait for it. (Live: left to add up, a six-punch string was 0.2 s behind by its
	-- last, and that one landed with the fist still wound up, up to 4 studs off.)
	if state.hitStopUntil and now < state.hitStopUntil then
		pose.Start += dt
		pose.Late = (pose.Late or 0) + dt
	elseif pose.Late then
		local back = math.min(pose.Late, dt * CATCH_UP)
		pose.Start -= back
		pose.Late = pose.Late > back and pose.Late - back or nil
	end
	local t = (now - pose.Start) * pose.Speed
	-- (held on its last frame, or round and round its last part, till something else takes over)
	if def.Hold then
		t = math.min(t, def.Duration)
	elseif def.Loop and t > def.Duration then
		pose.Start += (def.Duration - def.Loop) / pose.Speed
		t -= def.Duration - def.Loop
		pose.LastT = math.min(pose.LastT, t)
	end
	for _, marker in def.Markers or {} do
		if marker[1] > pose.LastT and marker[1] <= t then
			markerEvent:Fire(state.model, state.action, marker[2])
		end
	end
	for _, key in def.Keys do
		if key.Stop and key.T > pose.LastT and key.T <= t then
			RingCraft.Thud(state)
		end
	end
	pose.LastT = t
	if t > def.Duration then
		state.pose = nil
		state.gripWeight = 0
		startFade(state, 0.14)
		for joint, cframe in pose.Last or {} do
			-- (the legs as they were last drawn: the gait fitted them after the clip)
			if not (state.gait and isLeg(joint)) then
				state.fade.From[joint] = cframe
				-- (out of it at the same believable speed: the motors hold what the body does without
				-- the clip, laid on just before this)
				local motor = state.motors[joint]
				if motor then
					local _, a = (cframe.Rotation:Inverse() * motor.Transform.Rotation):ToAxisAngle()
					state.fade.Time = math.clamp(math.deg(math.abs(a)) / BLEND_SPEED, state.fade.Time, 0.35)
				end
			end
		end
		return
	end
	if jointsOf(def).Chain_Tail then -- (not a joint: how its tail is curled, Chains)
		local x, y, z = angleAt(def, "Chain_Tail", t)
		state.trail = Vector3.new(math.rad(x), math.rad(y), math.rad(z))
	end
	for joint in jointsOf(def) do
		local motor = state.motors[joint]
		if motor then
			motor.Transform = clipFrame(def, joint, t)
		end
	end
	-- GETTING UP (def.GetUp): the clip keys how the body is turned and how far up it is ("Rise",
	-- 0 lying .. 1 standing); where the body is follows from the legs: the feet stay where they
	-- lay (the gait holds them), the hips are that high off the floor, and the straight legs
	-- reach the feet from there, so a body with any length of leg comes up over its own feet
	-- without them sliding or sinking through the floor. GetUp.Side: +1 the hips start behind
	-- the feet (off its back), -1 ahead of them (off its front); GetUp.Lat: -1 to their left, +1 to
	-- their right (a four-legged body off its side).
	local firstLeg = def.GetUp and state.gait and state.gait.legs and state.gait.legs[1]
	if firstLeg and firstLeg.rest then
		local core, legsJoint = state.motors.Joint_Core, state.motors.Joint_Legs
		local hipSub = firstLeg.sub
		if core and (legsJoint or hipSub) then
			-- (the leg as it stands: L long, its hip H0 over the floor, its foot out0 from under the hip.
			-- Live, the floor taken as a fixed hip depth less the leg had a 3.3-stud leg lying 1.6 deep)
			local rest, L = firstLeg.rest, firstLeg.L
			local H0 = -rest.Y
			local out0 = math.sqrt(rest.X * rest.X + rest.Z * rest.Z)
			local rise = math.clamp((angleAt(def, "Rise", t)), 0, 1)
			-- (a leg that bends is planned by its ankle, that much over the floor)
			local knee = firstLeg.knee
			local sole = knee and knee.sole and -knee.sole.Y or 0
			local low = math.max(math.min((def.GetUp.Low or 0.8) - sole, H0 * 0.6), 0.15)
			local h = low + (H0 - low) * rise
			-- (the hips under the core, at rest; a boss hangs its legs straight off the core)
			local hipDrop = legsJoint and legsJoint.C0.Position or Vector3.new(0, hipSub.C0.Position.Y, hipSub.C0.Position.Z)
			local side, lat = def.GetUp.Side or 0, def.GetUp.Lat or 0
			if lat ~= 0 then
				-- (lying on its side the legs it stands on are the low side's, a hip's width out from the
				-- middle: live, measured from the middle a hound's low hips sat a stud under the floor)
				local wide = 0
				for _, leg in state.gait.legs do
					wide = math.max(wide, math.abs(leg.hipXZ.X))
				end
				hipDrop += Vector3.new(lat * wide, 0, 0)
			end
			local turned = core.C0.Rotation * core.Transform.Rotation
			local hips = turned * hipDrop
			-- the leg a straight strut swinging up over its planted foot: the hip that far out from
			-- the foot (sz back along the body, sx to the side), always exactly a leg from it (nearer,
			-- a rigid leg splays out sideways to make up the length, and the foot slides with it: live,
			-- 0.4 off its front). Off its front the hips start ahead of the feet and swing over them.
			local sz0 = -rest.Z -- (standing: the hip this far behind its foot)
			local down = math.acos(math.clamp(low / L, -1, 1)) -- (the leg's angle lying)
			local sx, sz = 0, sz0
			if side ~= 0 then
				local stand = math.asin(math.clamp(sz0 / L, -1, 1))
				sz = L * math.sin(side * down + (stand - side * down) * rise)
			elseif lat ~= 0 then
				sx = L * math.sin(lat * down * (1 - rise))
			end
			if side ~= 0 or lat ~= 0 then
				local strut = math.sqrt(math.max(L * L - sx * sx - sz * sz, 0))
				if knee then
					-- (knees: it gathers its feet under it, then stands up out of the crouch)
					local gather = 1 - math.clamp(rise / 0.7, 0, 1) ^ 2 * (3 - 2 * math.clamp(rise / 0.7, 0, 1))
					sx *= gather
					sz = sz0 + (sz - sz0) * gather
					h = math.min(h, strut)
				else
					h = strut
				end
			end
			local want = hipDrop + Vector3.new(sx, h - H0, rest.Z + sz)
			-- (over where the feet really lie: the root drifts a little while it is down, and a leg
			-- nearly straight has no give to make up the difference)
			local lay, n = Vector3.zero, 0
			for _, leg in state.gait.legs do
				if leg.pos and leg.neutral then
					lay += Vector3.new(leg.pos.X - leg.neutral.X, 0, leg.pos.Z - leg.neutral.Z)
					n += 1
				end
			end
			if n > 0 then
				want += lay / n
			end
			local at = want - hips
			core.Transform = CFrame.new(core.C0.Rotation:VectorToObjectSpace(at)) * core.Transform.Rotation
		end
	end
	-- (however it is turned, it lies on the floor, not in it, and so do its arms)
	-- (getting up, or down for good: def.Lies, from when)
	local rising = state.action and state.action:sub(1, 5) == "GetUp" or (def.Lies and t >= def.Lies)
	local floorY = rising and state.model.PrimaryPart and floorUnder(state, state.model.PrimaryPart)
	if floorY and state.motors.Joint_Core then
		state.aimRig = state.aimRig or FightAim.Rig(state.model, state.motors)
		local core = state.motors.Joint_Core
		local up = FightAim.Prop(state.aimRig, floorY)
		if up > 0 then
			core.Transform = CFrame.new((state.model.PrimaryPart.CFrame * core.C0):VectorToObjectSpace(Vector3.new(0, up, 0))) * core.Transform
		end
		-- (eased in: a jelly rolled on its side popped a stud up in the first frame)
		-- (from as high as the limp body lay: a spider's was let down onto its knees again, 0.7 in)
		local want = Gait.KneeLift(state)
		if not pose.Lift then
			local part = if core:IsA("Motor6D") then core.Part1 else nil
			pose.Lift = part and math.clamp(part.Position.Y - (state.model.PrimaryPart.CFrame * core.C0 * core.Transform * core.C1:Inverse()).Position.Y, 0, want) or 0
		end
		up = math.min(want, pose.Lift + 8 * dt)
		pose.Lift = up
		if up > 0 then
			core.Transform = CFrame.new((state.model.PrimaryPart.CFrame * core.C0):VectorToObjectSpace(Vector3.new(0, up, 0))) * core.Transform
		end
		local under = math.min(FightAim.Rest(state.aimRig, floorY, dt, not pose.Rested), 0.6)
		if under > 0 then
			core.Transform = CFrame.new((state.model.PrimaryPart.CFrame * core.C0):VectorToObjectSpace(Vector3.new(0, under, 0))) * core.Transform
		end
		pose.Rested = true
	end
	-- a spin turns on the foot it stands on (def.Pivot = "L" | "R"), not round the body's middle:
	-- the body is moved so that leg's hip stays put however far the clip turns it (live: the
	-- spinning back kick turned round its middle and dragged the standing foot 1.4 studs)
	if def.Pivot then
		local core, legsJoint, sub = state.motors.Joint_Core, state.motors.Joint_Legs, state.motors["Sub_Legs_" .. def.Pivot]
		if core and sub then
			local function hipAt(coreT: CFrame): Vector3
				local f = core.C0 * coreT * core.C1:Inverse()
				if legsJoint then
					f *= legsJoint.C0 * legsJoint.Transform * legsJoint.C1:Inverse()
				end
				return (f * sub.C0).Position
			end
			pose.pivotHome = pose.pivotHome or hipAt(CFrame.identity)
			local d = pose.pivotHome - hipAt(core.Transform)
			core.Transform = CFrame.new(core.C0.Rotation:VectorToObjectSpace(Vector3.new(d.X, 0, d.Z))) * core.Transform
		end
	end
	-- the punches go all the way out and connect
	if def.Aim then
		state.aimRig = state.aimRig or FightAim.Rig(state.model, state.motors)
		if state.aimRig.Root then
			FightAim.Apply(def, t, state.aimRig)
		end
	end
	-- a body in its hands: they hold onto it, wherever it is carried
	local grip = state.model:FindFirstChild("Grip")
	local held = grip and grip.Value
	if held then
		state.held = held
	end
	state.gripWeight = math.clamp((state.gripWeight or 0) + (held and dt / 0.12 or -dt / 0.1), 0, 1)
	if state.gripWeight > 0 and state.held and state.held.Parent then
		state.aimRig = state.aimRig or FightAim.Rig(state.model, state.motors)
		local w = state.gripWeight
		FightAim.Grip(state.aimRig, state.held, w * w * (3 - 2 * w), state.action == "Combo_TentacleSlam" and "Right" or state.action == "Combo_TentacleSlam_Left" and "Left" or nil)
	end
	-- (kept: when the clip ends the blend out starts from here, not from the frame's procedural pose,
	-- which the body would snap to. Live: the spinning back kick ends turned 10 degrees and it
	-- jumped square in one frame, dragging the feet 0.17)
	local last = pose.Last or {}
	for joint in jointsOf(def) do
		local motor = state.motors[joint]
		if motor then
			last[joint] = motor.Transform
		end
	end
	pose.Last = last
end

-- The fighting stance (server: attribute FightStance), laid over the procedural pose by its
-- weight: hands up, bladed, knees bent, and a light bounce in the feet.
local function applyStance(state, weight: number, now: number)
	local stance = POSES.Stance and POSES.Stance[state.model:GetAttribute("Archetype") or "Biped"]
	if not stance or weight <= 0.001 then
		return
	end
	for joint, value in stance do
		if joint ~= "Joint_CorePos" then
			local motor = state.motors[joint]
			if motor and not (currentSkip and currentSkip[joint]) then
				motor.Transform = motor.Transform * CFrame.Angles(math.rad(value[1]) * weight, math.rad(value[2]) * weight, math.rad(value[3]) * weight)
			end
		end
	end
	local core = state.motors.Joint_Core
	if core and not (currentSkip and currentSkip.Joint_Core) then
		local lift = stance.Joint_CorePos or { 0, 0, 0 }
		local bounce = math.sin(now * 6.4 + state.seed) * 0.05
		local shift = math.sin(now * 3.2 + state.seed) * 0.04
		core.Transform = CFrame.new(lift[1] * weight + shift * weight, (lift[2] + bounce) * weight, lift[3] * weight) * core.Transform
	end
end

-- BLOCKING (attribute Guarding, BlockService): the guard stance, for as long as it's held. Below
-- the meter's CrackAt the stance fails, by how far: the arms drop, it sinks, and it shakes.
local function applyGuard(state, weight: number, now: number)
	if weight <= 0.001 then
		return
	end
	local model, motors = state.model, state.motors
	local library = POSES[model:GetAttribute("Archetype") or "Biped"]
	-- (the Underground's LOW guard: dropped to the body while pulling back)
	local low = model:GetAttribute("GuardLow") and ((library and library.Guard_Low) or POSES.Common.Guard_Low)
	local hold = (low or (library and library.Guard_Hold) or POSES.Common.Guard_Hold).Keys[3]
	local failing = math.clamp(1 - (model:GetAttribute("GuardLevel") or Config.Block.Max) / Config.Block.CrackAt, 0, 1)
	local shake = math.sin(now * 42) * failing * 2.5
	for joint, value in hold do
		local motor = type(value) == "table" and motors[joint]
		if motor then
			local x = value[1] + shake
			if joint == "Joint_RightArm" or joint == "Joint_LeftArm" then
				x -= 38 * failing
			elseif joint == "Sub_RightArm_Fore" or joint == "Sub_LeftArm_Fore" then
				x -= 30 * failing
			elseif joint == "Joint_Core" then
				x -= 16 * failing
			elseif joint == "Joint_Head" then
				x += 22 * failing
			end
			motor.Transform = motor.Transform:Lerp(CFrame.Angles(math.rad(x), math.rad(value[2]), math.rad(value[3])), weight)
		end
	end
	local core = motors.Joint_Core
	local lift = hold.Joint_CorePos
	if core and lift then
		core.Transform = CFrame.new(lift[1] * weight, (lift[2] - 0.35 * failing) * weight, lift[3] * weight) * core.Transform
	end
end

-- A hit reaction (POSES.Reactions) on top of everything else the body is doing.
local function reactionLayer(state, layer, now: number): boolean
	local def = layer.Def
	local t = (now - layer.Start) / layer.Scale
	if t >= def.Duration then
		return false
	end
	if t < 0 then
		return true
	end
	-- (how hard it was hit: a glancing blow rocks it a little, a big one a long way)
	local amp = layer.Amp or 1
	for joint in jointsOf(def) do
		local motor = state.motors[joint]
		if motor and not (currentSkip and currentSkip[joint]) then
			local x, y, z = angleAt(def, joint, t)
			motor.Transform = motor.Transform * CFrame.Angles(math.rad(x * amp), math.rad(y * amp), math.rad(z * amp))
		end
	end
	local core = state.motors.Joint_Core
	if core and not (currentSkip and currentSkip.Joint_Core) then
		local px, py, pz = angleAt(def, "Joint_CorePos", t)
		core.Transform = CFrame.new(px * amp, py * amp, pz * amp) * core.Transform
	end
	return true
end

local function applyReaction(state, now: number)
	local react = state.react
	if not react then
		return
	end
	local live = not react.Done and reactionLayer(state, react, now)
	react.Done = not live
	-- (a heavy blow: rocked back on top of where it landed)
	if react.Over and not reactionLayer(state, react.Over, now) then
		react.Over = nil
	end
	if not live and not react.Over then
		state.react = nil
	end
end

------------------------------------------------------------------------------------------
-- Per-frame animation
------------------------------------------------------------------------------------------
-- STOOD UP, IT STAYS UP. The server stands a floored body up in one step, and it is upright here at once; but some 0.2 s
-- later its old places, still lying, can come in after that and be played through for five frames, and the
-- get-up, laid on a root lying flat, threw the Mirror Warden 7 studs and into the ground (one fall in five). For the
-- first half second of a get-up a root that tips over again is put back where it was stood.
local STOOD_FOR = 0.5
local function holdStood(state, root: BasePart, now: number)
	local stood = state.stood
	if not stood then
		return
	end
	if now - stood.At > STOOD_FOR or not state.pose or not state.pose.Def.GetUp and state.action ~= "GetUp" or state.model:GetAttribute("Ragdolled") then
		state.stood = nil
	elseif root.CFrame.UpVector.Y > 0.98 then
		stood.CFrame = root.CFrame
	elseif stood.CFrame then
		root.CFrame = stood.CFrame
	end
end

-- A BOSS SQUARES UP. As it strikes the server turns it to its target at once (Context:Face: what the blow hits is
-- worked out from there): up to a half turn in one frame. It is drawn coming round to it instead, inside the
-- windup, and its feet step round with it (Gait.Body plans them on this).
local EASE_FROM, EASE_RATE = math.rad(6), math.rad(600) -- (a frame's turn over both is a snap: none turns so fast by itself)
local EASE_SPEED = math.rad(360)
local function easeFacing(state, root: BasePart, dt: number, now: number)
	local model = state.model
	local cf = root.CFrame
	if not model:GetAttribute("BossId") or cf.UpVector.Y < 0.95 or model:GetAttribute("Ragdolled") or model:GetAttribute("Defeated") then
		state.easeYaw, state.easeLast = nil, nil
		return
	end
	local last, from = state.easeLast, state.easeFrom
	state.easeLast, state.easeNow, state.easeDt = cf, now, dt
	local left = 0
	if from then
		local p = (now + math.min(dt, 0.1) - state.easeAt) / state.easeTime -- (as it will be when this frame is drawn)
		left = p < 1 and from * (1 - p * p * (3 - 2 * p)) or 0
		state.easeFrom = p < 1 and from or nil
	end
	if last and (cf.Position - last.Position).Magnitude < 4 then
		local a, b = last.LookVector, cf.LookVector
		local step = math.atan2(a.Z * b.X - a.X * b.Z, a.X * b.X + a.Z * b.Z)
		if math.abs(step) > EASE_FROM and math.abs(step) > EASE_RATE * dt then
			left = (left - step + math.pi) % (2 * math.pi) - math.pi
			state.easeFrom, state.easeAt = left, now
			state.easeTime = math.clamp(math.abs(left) / EASE_SPEED, 0.12, 0.42)
		end
	elseif last then
		left, state.easeFrom = 0, nil -- (put somewhere else)
	end
	state.easeYaw = left
end

-- DRAWN WHERE THE FEET WERE FITTED. The legs are aimed before the physics step, at where the root is guessed to be when the
-- frame is drawn; a body the server moves then lands a little off that (live: 0.05 studs, and in a turn a degree
-- or two, as its turning comes over the network unevenly), and every planted foot trembles by it, the more the further
-- it stands from the middle: the Storm Beast's 0.3 studs. Nothing can guess that, so the body is drawn on the guess
-- instead, on this screen only. The root itself is not touched (written here, it came off the network and walked
-- away): the joint the whole body hangs from it by is shifted for the drawing, and put back before anything
-- reads it again. (Not a body simulated here, its player's.) Further off than this, something really moved it,
-- and the shift gives way, all gone at twice as far. (Not all at once: a body whipped round dropped 6 degrees
-- in a frame, and its feet went half a stud.)
local SETTLE_FAR, SETTLE_TURN = 0.4, math.rad(12)
-- (whether it is drawn where the gait has it: standing on its feet, and moved by the server, not from this screen)
local function followed(state)
	local model, g = state.model, state.gait
	return not (g and g.airborne) and not model:GetAttribute("Ragdolled") and model:GetAttribute("PossessedBy") ~= Players.LocalPlayer.UserId
end
local function settleRoot(state, root: BasePart)
	-- (the server's snap often comes in after the gait's look at it, just before the frame is drawn: missed, the
	-- boss was drawn turned for that one frame and back again the next)
	if state.easeLast then
		easeFacing(state, root, state.easeDt, state.easeNow)
	end
	local at = root.CFrame
	local core = state.motors.Joint_Core
	local g = state.gait
	local fitted = g and g.fresh and g.rootCF
	if g then
		g.fresh = false
	end
	if at.UpVector.Y < 0.98 or not core or core.Part0 ~= root then
		return
	end
	local model = state.model
	local eased = state.easeYaw and state.easeYaw ~= 0
	local drawn = eased and CFrame.new(at.Position) * CFrame.Angles(0, state.easeYaw, 0) * at.Rotation or at
	if fitted and (g.legs or g.drawn) and not (g.inGetUp or root.Anchored) and followed(state) then
		local off = Vector3.new(fitted.X - at.X, 0, fitted.Z - at.Z)
		local turn = math.acos(math.clamp(fitted.LookVector:Dot(drawn.LookVector), -1, 1))
		-- (a player's body is let trail further, and brought back, by the gait: Gait.Body FOLLOW)
		local k = 2 - math.max(off.Magnitude / (g.drawn and SETTLE_FAR * 4 or SETTLE_FAR), g.drawn and not g.boss and 0 or turn / SETTLE_TURN, 1)
		if k > 0 then
			drawn = drawn:Lerp(CFrame.new(fitted.X, at.Y, fitted.Z) * fitted.Rotation, k)
			eased = true
		end
	end
	if eased then
		state.hung = { Joint = core, C0 = core.C0 }
		core.C0 = at:ToObjectSpace(drawn) * core.C0
	end
end
local function unsettle(state)
	local hung = state.hung
	if hung then
		state.hung = nil
		if hung.Joint.Parent then
			hung.Joint.C0 = hung.C0
		end
	end
end

local HELD_RATE = 22 -- (studs, and radians, a second)
local function animate(state, root: BasePart, dt: number, now: number)
	holdStood(state, root, now)
	easeFacing(state, root, dt, now)
	local model = state.model
	local motors = state.motors
	if state.track and not state.track.IsPlaying then
		state.track = nil
	end
	currentSkip = state.track and state.trackJoints or nil

	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local move = math.clamp(speed / 14, 0, 1)
	state.walkPhase += dt * (4 + speed * 0.45) * (move > 0.05 and 1 or 0.2)

	local floating = model:GetAttribute("Archetype") == "Floating"
	local defeated = model:GetAttribute("Defeated") == true
	state.flinch = math.max(0, state.flinch - dt * 3.2) -- (~0.3 s from the hit back to neutral)
	if defeated then
		state.defeatT = math.min(1, state.defeatT + dt * 2.5)
	end

	-- (something has come up: the body blends out of its idle habit from just where that had it. A blow or a
	-- clip starting has begun that blend already, from this same pose: laying the habit on top of it as well
	-- threw a raised tentacle 85 degrees in one frame)
	if state.habit and (state.pose or state.track or state.react or speed >= 1 or defeated or model:GetAttribute("FightStance") or model:GetAttribute("Guarding") or model:GetAttribute("Ragdolled")) then
		if not state.fade and not model:GetAttribute("Ragdolled") then
			startFade(state, HABIT_LET_GO)
		end
		state.habit = nil
	end

	-- Attack / action layer
	local rightSwing, leftSwing, lunge, headPitch, headYaw = 0, 0, 0, 0, 0
	local ultimateLift, hopLean, hopCrouch = 0, 0, 0
	local staggered = (model:GetAttribute("StaggeredUntil") or 0) > Workspace:GetServerTimeNow()
	-- a boss that breaks, and dies, in a way of its own (its clips: Broken, looped while it is open,
	-- then Recover; Death, held)
	local bossClips = model:GetAttribute("BossId") and BOSS_POSES[model:GetAttribute("BossId")]
	local function own(name: string)
		startFade(state, 0.12)
		state.action, state.actionStart, state.duration = name, now, 0
		state.pose = { Def = bossClips[name], Start = now, Speed = 1, LastT = -1 }
	end
	local ownDeath = bossClips ~= nil and bossClips.Death ~= nil
	local ownBreak = bossClips ~= nil and bossClips.Broken ~= nil
	if not model:GetAttribute("Ragdolled") then
		if ownDeath and defeated and not state.dying then
			state.dying = true
			state.react = nil
			own("Death")
		elseif ownBreak and not defeated then
			if staggered and not state.broken then
				state.broken = true
				own("Broken")
			elseif state.broken and not staggered then
				state.broken = false
				if state.pose and state.pose.Def == bossClips.Broken then
					own("Recover")
				end
			end
		end
	end
	local actionTime = now - state.actionStart
	if state.action and actionTime <= state.duration then
		local hasRight = motors.Joint_RightArm ~= nil
		local hasLeft = motors.Joint_LeftArm ~= nil
		local action = state.action

		-- (an ability with no keyframed animation yet falls back to its type's motion)
		local abilityDef = action:sub(1, 8) == "Ability_" and AbilityDefinitions.Get(action:sub(9))
		local style = ACTION_ARMS[action] or (abilityDef and ACTION_ARMS["Ability_" .. abilityDef.Type])
			or (action:sub(1, 9) == "Ultimate_" and "Ultimate") or "Both"
		if action == "IdleLook" then
			headYaw = math.sin(actionTime / state.duration * math.pi * 2) * 0.7
		elseif style == "Roar" then
			headPitch = 0.5 * math.sin(math.min(actionTime / 0.4, 1) * math.pi / 2)
			state.flinch = math.max(state.flinch, 0.4 * math.abs(math.sin(actionTime * 20)))
		elseif style == "None" then
			lunge = 0
		elseif style == "Hop" then
			-- quick step out: sink, lean away, guard up, then settle
			local p = math.sin(math.clamp(actionTime / state.duration, 0, 1) * math.pi)
			hopLean = 0.35 * p
			hopCrouch = -0.35 * p
			rightSwing = 0.9 * p
			leftSwing = 0.9 * p
			headPitch = -0.15 * p
		elseif style == "Ultimate" then
			-- Arms rise overhead through the startup and stay up while it plays out.
			local p = math.clamp(actionTime / math.max(state.windup, 0.01), 0, 1)
			rightSwing = 2.9 * p
			leftSwing = 2.9 * p
			headPitch = 0.35 * p
			ultimateLift = 0.8 * p
		elseif style == "Heavy" then
			local angle, thrust = swingCurve(actionTime, state.windup)
			rightSwing = (hasRight or not hasLeft) and angle * 1.15 or 0
			leftSwing = hasLeft and angle * 1.15 or 0
			if not hasRight and not hasLeft then
				headPitch = -angle * 0.35
			end
			lunge = thrust * 1.3
		elseif style == "Lunge" then
			local _, thrust = swingCurve(actionTime, state.windup)
			lunge = thrust * 1.5
			headPitch = -0.3 * thrust
		else
			local angle, thrust = swingCurve(actionTime, state.windup)
			local useRight, useLeft = false, false
			if style == "Right" then
				useRight, useLeft = hasRight, (not hasRight) and hasLeft
			elseif style == "Left" then
				useLeft, useRight = hasLeft, (not hasLeft) and hasRight
			else
				useRight, useLeft = hasRight, hasLeft
			end
			if useRight then
				rightSwing = angle
			end
			if useLeft then
				leftSwing = angle
			end
			if not useRight and not useLeft then
				-- Armless Nightmares bite / headbutt instead.
				headPitch = -angle * 0.25
			end
			lunge = thrust
		end
	end

	-- THE GAIT (player Nightmares): planted feet, the body carried over them, breathing,
	-- follow-through (Gait). Bosses move their own way (BossMotion).
	local gait = nil
	if GAIT_ON and Gait.Applies(model) and not model:GetAttribute("Ragdolled") then
		gait = Gait.Body(state, root, dt, now, { follow = followed(state), stance = state.stance or 0, spin = state.pose ~= nil and isSpin(state.pose.Def), getUp = state.pose ~= nil and state.pose.Def.GetUp and state.pose or nil }, markerEvent)
	end
	if state.aimRig then
		state.aimRig.Drawn = state.gait and gait and state.gait.drawn and state.gait.rootCF or nil
	end

	-- Core
	local bob
	if gait then
		bob = 0
	elseif floating then
		bob = math.sin(now * 2 + state.seed) * 0.35
	else
		bob = math.sin(now * 3 + state.seed) * 0.06 + math.abs(math.sin(state.walkPhase)) * 0.15 * move
	end
	-- the hit reaction: tilt the way the force went (local space: +Z = backward, +X = right),
	-- shoved a little that way, knees sagging under a heavy one; snaps in fast, springs back
	local f = state.flinch
	local snap = f > 0 and math.sin(math.min((1 - f) / 0.25, 1) * math.pi * 0.5) * f or 0
	local dir = state.flinchDir or Vector3.zero
	local force = (state.flinchHeavy and 0.6 or 0.32) * snap * (state.flinchAmp or 1)
	local hitPitch, hitRoll = dir.Z * force, -dir.X * force
	local hitShove = Vector3.new(dir.X, math.min(dir.Y, 0) - (state.flinchHeavy and 0.6 or 0), dir.Z) * 0.35 * snap

	local lean = -0.12 * move + hopLean + hitPitch
	local sink, collapse = hopCrouch, 0
	if defeated and ownDeath or staggered and ownBreak then
		sink = 0 -- (its own clip has it)
	elseif defeated then
		sink = -1.2 * state.defeatT
		collapse = 1.1 * state.defeatT
	elseif staggered and model:GetAttribute("BossId") then
		-- BROKEN (Config.Bosses): the boss sags to its knees, hunched over, while it's open
		sink -= 1.4
		collapse = -0.55 -- (+X leans back; the stagger's own +0.25 is folded into this)
	end
	local tipped = staggered and not ownBreak
	local wobble = tipped and math.sin(now * 28) * 0.18 or 0
	if gait then
		-- (the gait carries the body; the action, hit and stagger layers act on top of it)
		setTransform(motors.Joint_Core, CFrame.new(hitShove.X, sink + ultimateLift + hitShove.Y, -0.7 * lunge + hitShove.Z) * gait.core * CFrame.Angles(hopLean + hitPitch + collapse + (tipped and 0.25 or 0), 0, wobble + hitRoll))
		setTransform(motors.Joint_Head, CFrame.Angles(headPitch + hitPitch * 1.4 + gait.headPitch, headYaw + gait.headYaw, hitRoll * 1.6 + gait.headRoll))
	else
		setTransform(motors.Joint_Core, CFrame.new(hitShove.X, bob + sink + ultimateLift + hitShove.Y, -0.7 * lunge + hitShove.Z) * CFrame.Angles(lean + collapse + (tipped and 0.25 or 0), 0, math.sin(state.walkPhase) * 0.05 * move + wobble + hitRoll))
		-- Head (whips further than the body on a hit)
		setTransform(motors.Joint_Head, CFrame.Angles(headPitch + hitPitch * 1.4 + math.sin(now * 0.9 + state.seed) * 0.04, headYaw + math.sin(now * 0.5 + state.seed) * 0.08, hitRoll * 1.6))
	end

	-- the fighting stance: how far into it the body is (it comes up fast, and drops slowly)
	local bossId = model:GetAttribute("BossId")
	local bossMotion = bossId and BossMotion[bossId]
	local wantStance = model:GetAttribute("FightStance") == true and not defeated
	state.stance = (state.stance or 0) + ((wantStance and 1 or 0) - (state.stance or 0)) * math.min(1, dt * (wantStance and 9 or 4))
	local stance = state.stance

	-- Arms (a boss's own motion drives its limbs: BossMotion)
	local idleSway = math.sin(now * 1.6 + state.seed) * 0.06 * (1 - stance * 0.6)
	local walkSwing = math.sin(state.walkPhase) * 0.5 * move * (1 - stance * 0.85)
	if bossMotion then
		idleSway, walkSwing = 0, 0
	end
	if gait then
		setTransform(motors.Joint_RightArm, CFrame.Angles(rightSwing + gait.armR, 0, 0))
		setTransform(motors.Joint_LeftArm, CFrame.Angles(leftSwing + gait.armL, 0, 0))
	else
		setTransform(motors.Joint_RightArm, CFrame.Angles(rightSwing + idleSway + walkSwing, 0, 0))
		setTransform(motors.Joint_LeftArm, CFrame.Angles(leftSwing + idleSway - walkSwing, 0, 0))
	end

	if gait then
		-- (the legs are aimed at their planted feet last thing: Gait.Legs below)
		setTransform(motors.Sub_Back_R, gait.wingR)
		setTransform(motors.Sub_Back_L, gait.wingL)
		setTransform(motors.Joint_Tail, gait.tail)
		setTransform(motors.Sub_RightArm_Fore, CFrame.Angles(gait.foreR, 0, 0))
		setTransform(motors.Sub_LeftArm_Fore, CFrame.Angles(gait.foreL, 0, 0))
		setTransform(motors.Sub_Head_Jaw, gait.jaw)
		setTransform(motors.Joint_Legs, gait.legsRoot)
	end

	-- Legs (in the stance it's footwork: the feet step the way the body is really going, a
	-- shuffle to the side when it circles, not a walk)
	if not gait then
		local stride = math.sin(state.walkPhase) * 0.6 * move * (1 - stance * 0.3)
		local forward, side = stride, 0
		if stance > 0.01 and speed > 0.5 then
			local localVelocity = root.CFrame:VectorToObjectSpace(velocity)
			local along, across = -localVelocity.Z / speed, localVelocity.X / speed
			forward = stride * (1 + (along - 1) * stance)
			side = stride * across * stance * 0.7
		end
		if bossMotion then
			forward, side, stride = 0, 0, 0
		end
		setTransform(motors.Sub_Legs_L, CFrame.Angles(forward, 0, side))
		setTransform(motors.Sub_Legs_R, CFrame.Angles(-forward, 0, -side))
		-- Quadruped trot: diagonal pairs move together.
		setTransform(motors.Sub_Legs_FL, CFrame.Angles(forward, 0, side))
		setTransform(motors.Sub_Legs_BR, CFrame.Angles(forward, 0, side))
		setTransform(motors.Sub_Legs_FR, CFrame.Angles(-forward, 0, -side))
		setTransform(motors.Sub_Legs_BL, CFrame.Angles(-forward, 0, -side))
		if floating then
			setTransform(motors.Joint_Legs, CFrame.Angles(math.sin(now * 3) * 0.1, 0, math.sin(now * 2.3) * 0.1))
		end

		-- Wings
		local flapSpeed = floating and 6 or (2.5 + move * 4)
		local flap = math.sin(now * flapSpeed + state.seed) * 0.3
		setTransform(motors.Sub_Back_R, CFrame.Angles(0, 0, flap))
		setTransform(motors.Sub_Back_L, CFrame.Angles(0, 0, -flap))

		-- Tail
		setTransform(motors.Joint_Tail, CFrame.Angles(0, math.sin(now * 2.2 + state.seed) * 0.25 + math.sin(state.walkPhase) * 0.2 * move, 0))

		-- (joints only clips and the layers below move: back to rest, so those layers add to a clean
		-- pose each frame rather than to their own last frame)
		setTransform(motors.Sub_RightArm_Fore, CFrame.identity)
		setTransform(motors.Sub_LeftArm_Fore, CFrame.identity)
		setTransform(motors.Sub_Head_Jaw, CFrame.identity)
		if not floating then
			setTransform(motors.Joint_Legs, CFrame.identity)
		end
	end -- (not gait)
	if not gait then
		setTransform(motors.Knee_L, CFrame.identity)
		setTransform(motors.Knee_R, CFrame.identity)
	end
	if bossMotion then
		-- (joints only this boss has, a tail in pieces, a wrist, a crown: back to rest too, for the same
		-- reason. Live, without it the Mirror Warden's crown crept 30 studs into the floor)
		if not state.ownJoints then
			state.ownJoints = {}
			for name, motor in motors do
				if name:sub(1, 4) == "Sub_" and not SHARED_SUBS[name] and not name:find("^Sub_Legs_") and not name:find("^Sub_Back_") then
					table.insert(state.ownJoints, motor)
				end
			end
		end
		for _, motor in state.ownJoints do
			setTransform(motor, CFrame.identity)
		end
		bossMotion(state, motors, root, dt, now, speed, markerEvent, gait)
	end
	applyStance(state, stance, now)
	local ringed = not bossId and isNightmareBody(model)
	-- (behind a guard it isn't slipping about: the stance is set)
	local wantGuard = ringed and model:GetAttribute("Guarding") == true and not defeated
	state.guardWeight = (state.guardWeight or 0) + ((wantGuard and 1 or 0) - (state.guardWeight or 0)) * math.min(1, dt * 16)
	if ringed then
		RingCraft.Apply(state, root, stance * (1 - state.guardWeight), dt, now, speed, velocity, markerEvent)
		applyGuard(state, state.guardWeight, now)
	end

	-- a keyframed attack overrides the joints it keys (the rest keep their procedural motion)
	local skipping = currentSkip
	currentSkip = nil
	if state.pose then
		applyPose(state, now, dt)
	end
	currentSkip = skipping
	applyFade(state, now)
	if gait and not bossId then
		applyHabit(state, now, not state.pose and not state.track and not state.react and stance < 0.05 and speed < 1 and not defeated
			and not staggered and not gait.airborne and now - state.actionStart > state.duration and model:GetAttribute("Guarding") ~= true)
	end
	applyReaction(state, now)
	currentSkip = nil
	if ringed then
		RingCraft.Settle(state)
	end

	-- (a blow this clip lands on the ground: the body comes down onto it)
	local slam = state.pose and state.pose.Def.Ground
	-- the legs, aimed at the planted feet now the body above them has gone wherever every
	-- layer took it (a clip, a track or a reaction that keys a leg keeps it)
	if gait then
		local skip = nil
		local function keep(joints)
			if joints then
				skip = skip or {}
				for joint in joints do
					skip[joint] = true
				end
			end
		end
		if state.pose then
			-- (a leg the clip only shifts a little is the one it stands on: the gait keeps that
			-- foot planted; a leg it swings, a kick or a knee, is the clip's. Measured live: the
			-- roundhouse's standing foot slid 1 stud when the clip had both legs)
			keep(clipJoints(state.pose.Def))
			-- and a leg it swings only for a moment (one knee, then the other) is the clip's only
			-- then: its share grows from 0 at LEG_FREE degrees to all of it at STANDING_LEG (a
			-- moment ahead, so the gait lets go before the swing starts). Live: the knee clinch's
			-- standing foot slid 1.2 studs while the clip had both legs throughout.
			if skip then
				local def, t = state.pose.Def, state.pose.LastT
				local had = state.legShare or {}
				state.legShare = {}
				for joint in skip do
					if joint:sub(1, 9) == "Sub_Legs_" then
						local a = 0
						for _, swing in legSwings(def, joint) do
							if t >= swing.from - 0.12 and t <= swing.to then
								a = swing.whole and 90 or a
								for _, at in { t, t + 0.06, t + 0.12 } do
									local x, y, z = angleAt(def, joint, math.min(at, def.Duration))
									a = math.max(a, math.abs(x), math.abs(y), math.abs(z))
								end
							end
						end
						local w = math.clamp((a - LEG_FREE) / (STANDING_LEG - LEG_FREE), 0, 1)
						-- (taken over LEG_TAKE seconds and given back over LEG_GIVE, not all at once: the foot
						-- flicked 0.65 in a frame going out to a kick, 1.4 coming down from a knee)
						local before = had[joint] or 0
						w = math.clamp(w, before - dt / LEG_GIVE, before + dt / LEG_TAKE)
						state.legShare[joint] = w
						skip[joint] = if w <= 0 then nil elseif w >= 1 then true else w
					end
				end
			end
		else
			state.legShare = nil
		end
		if state.track then
			keep(state.trackJoints)
		end
		if state.react then
			-- a blow rocks the body above its planted feet: the gait keeps the legs (and keeps
			-- the body where the feet can hold it), the reaction has the rest. (A reaction's leg
			-- keys are added onto the joint each frame: left to it with nothing resetting the
			-- legs first, they piled up frame on frame.)
			local upper = {}
			for _, layer in { state.react, state.react.Over } do
				for joint in jointsOf(layer.Def) do
					if not isLeg(joint) and joint ~= "Joint_Core" then
						upper[joint] = true
					end
				end
			end
			keep(upper)
		end
		-- (a clip made for a taller body can push a low one's knees through the floor: live, the hound's
		-- hammer slam, 0.7. It holds its body up off them)
		local core, room = motors.Joint_Core, 0
		if core and state.pose and not state.pose.Def.GetUp and state.gait and not state.gait.airborne then
			local laid, rise, tipped = core.Transform, 0, 0
			local laidY, laidPitch = (core.C0 * laid).Position.Y, (laid:ToEulerAnglesYXZ())
			local function held(up: number, tip: number): CFrame
				return CFrame.new(core.C0.Rotation:VectorToObjectSpace(Vector3.new(0, up, 0))) * CFrame.Angles(tip, 0, 0) * laid
			end
			local whole = state.pose.Def.Legs -- (a kick: its legs are all the clip's, only held up by how deep they went)
			state.gait.legsClip = whole
			for pass = 1, whole and 0 or 3 do -- (tipped, its hips have moved a little too)
				local tip
				room, tip = Gait.Room(state, false, pass > 1)
				if room >= 0 and tip == 0 then
					break
				end
				rise, tipped = rise - room, tipped + tip
				core.Transform = held(rise, tipped)
			end
			-- (eased up and let down: a foot coming near the floor asks for it all at once. Live, a stud in one frame)
			local was = state.heldUp
			local deep = state.gait.clipDeep
			if was and now - was.At < 0.1 and deep then
				-- (a leg the clip moves: from how deep it was, and how high the body was held then)
				local least = was.Rise - was.Drop + deep
				rise = math.max(rise, least)
				room = math.min(room, rise - least)
				core.Transform = held(rise, tipped)
			end
			if was and now - was.At < 0.1 then
				-- (but stopped as fast as the clip itself brings it down: that is no jump. Live, shins 0.2 to 0.4 in for the frame or
				-- two of a slam's landing)
				local most, asked = HELD_RATE * dt, rise
				rise = math.clamp(rise, was.Rise - most, was.Rise + most + math.max(was.Y - laidY, 0))
				room -= math.max(asked - rise, 0) -- (not up there yet: that much less to come down)
				tipped = math.clamp(tipped, was.Tip - most, was.Tip + most + math.max(was.Pitch - laidPitch, 0))
				core.Transform = held(rise, tipped)
			end
			state.heldUp = { At = now, Rise = rise, Tip = tipped, Drop = 0, Y = laidY, Pitch = laidPitch }
		end
		if slam and state.gait and not state.gait.airborne and floorUnder(state, root) then
			state.aimRig = state.aimRig or FightAim.Rig(state.model, state.motors)
			state.aimRig.Gripping = (state.gripWeight or 0) > 0
			local drop, bent = FightAim.Land(state.pose.Def, state.pose.LastT, state.aimRig, floorUnder(state, root), math.max(room, 0), false, clipPose(state))
			if state.heldUp then
				state.heldUp.Drop = drop
			end
			room -= drop
			-- (bent forward too, its knees point somewhere else: what is left now. Live, 0.24 in at the hit)
			local after = (drop > 0 or bent) and Gait.Room(state, true, true) or 0
			if after < 0 then
				core.Transform = CFrame.new(core.C0.Rotation:VectorToObjectSpace(Vector3.new(0, -after, 0))) * core.Transform
				room = 0
			end
		end
		if slam and state.gait and not state.gait.airborne and floorUnder(state, root) then
			-- (nor its belly: a hound leaping down onto its fists, 0.22 in)
			state.aimRig = state.aimRig or FightAim.Rig(state.model, state.motors)
			local belly = FightAim.Prop(state.aimRig, floorUnder(state, root))
			if belly > 0 then
				core.Transform = CFrame.new(core.C0.Rotation:VectorToObjectSpace(Vector3.new(0, belly, 0))) * core.Transform
				room = 0
			end
		end
		if state.gait and state.heldUp and state.heldUp.At == now and not state.pose.Def.Legs then
			state.gait.shinRoom = math.max(room, 0) -- (what is left of it)
		end
		Gait.Legs(state, skip, state.fade, now)
		-- (lying down for good, no foot to keep where it stands: up off what is under it there and then. Rolling onto its side the
		-- Storm Beast's thigh was a frame late, 0.37 in)
		local lies = state.pose and state.pose.Def.Lies
		local under = lies and state.pose.LastT >= lies and state.gait and state.gait.clipDeep or 0
		if core and under > 0 then
			core.Transform = CFrame.new(core.C0.Rotation:VectorToObjectSpace(Vector3.new(0, math.min(under, 1), 0))) * core.Transform
			if state.heldUp then
				state.heldUp.Rise += math.min(under, 1)
				state.gait.clipDeep = 0
			end
		end
	end
	if slam and floating and humanoidOf(state) then
		state.aimRig = state.aimRig or FightAim.Rig(state.model, state.motors)
		FightAim.Land(state.pose.Def, state.pose.LastT, state.aimRig, floorUnder(state, root), math.min(humanoidOf(state).HipHeight, 3.2), true, clipPose(state))
	end
	-- and no hand goes through the floor it stands on (a body in the air or lying down is on its own)
	local g = state.gait
	local trailFloor = nil
	local lying = model:GetAttribute("Ragdolled") or (state.pose and state.pose.Def.GetUp)
	if not (g and g.airborne) and not lying and not (state.gripWeight and state.gripWeight > 0) then
		state.aimRig = state.aimRig or FightAim.Rig(state.model, state.motors)
		local floor = floorUnder(state, root)
		if floor then
			-- (a clip's Planted { from, to, hand }: that hand is down there on purpose then)
			local stuck = state.pose and state.pose.Def.Planted
			trailFloor = floor
			FightAim.Trail(state.aimRig, floor, dt, state.pose and state.pose.Def.Chin)
			FightAim.Clear(state.aimRig, floor, dt, stuck and state.pose.LastT >= stuck[1] and state.pose.LastT <= stuck[2] and stuck[3] or nil, slam and state.pose.Def or nil, slam and state.pose.LastT or nil)
			if slam then
				FightAim.Reach(state.pose.Def, state.pose.LastT, state.aimRig, floor, dt)
			end
		end
	elseif state.pose and state.pose.Def.GetUp and not model:GetAttribute("Ragdolled") then
		trailFloor = floorUnder(state, root) -- (live, a tail went 0.37 in under a body coming up off its back)
	end
	-- and what it trails follows all of that: tail, tentacle, wingtips (a limp body's are the physics')
	if not model:GetAttribute("Ragdolled") then
		Chains.Step(state, root.CFrame, dt, now)
		state.trail = nil
		if trailFloor then
			FightAim.TrailTip(state.aimRig, trailFloor)
		end
	end
end

------------------------------------------------------------------------------------------
-- API
------------------------------------------------------------------------------------------
-- A hit lands: the body snaps the way the blow's force travelled (`direction`, world
-- space; default straight back), the head whipping further than the torso, and a heavy
-- blow sags the knees. It springs back over ~0.3 s.
function NightmareAnimator:Flinch(model: Model?, direction: Vector3?, heavy: boolean?, severity: number?)
	local state = model and tracked[model]
	if not state then
		return
	end
	state.flinch = 1
	state.flinchAmp = math.clamp(severity or 1, 0.4, 1.5)
	state.flinchHeavy = heavy == true
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if root and typeof(direction) == "Vector3" and direction.Magnitude > 0.01 then
		state.flinchDir = root.CFrame:VectorToObjectSpace(direction.Unit)
	else
		state.flinchDir = Vector3.new(0, 0, 1) -- pushed straight back
	end
end

-- A blow of a known kind lands (Config.Nightmare.Reactions): the body reacts to WHERE it was
-- hit: a jab rocks the head back, a hook whips it round, a body shot folds it up... and to HOW
-- HARD (`severity`, 1 = as authored): a glancing one a quick nod, a big one further and slower,
-- and from 1.2 up it is rocked back on top of that, the knees nearly going.
function NightmareAnimator:React(model: Model?, kind: string, severity: number?): boolean
	local state = model and tracked[model]
	if not state or not POSES.Reactions then
		return false
	end
	local own = model:GetAttribute("BossId") and BOSS_POSES[model:GetAttribute("BossId")]
	local set = own and own.Reactions or model:GetAttribute("Archetype") == "Quadruped" and POSES.Reactions.Quadruped or POSES.Reactions.Biped
	local def = set[kind]
	if not def then
		return false
	end
	-- (a bigger body takes the same blow slower)
	local scale = model:GetAttribute("BossId") and not (own and own.Reactions) and 1.25 or 1
	local amp = math.clamp(severity or 1, 0.4, 1.5)
	-- (four short legs hold less: rocked further than this, a foot slid before it could step.
	-- Live, MangyHoundLegs: 0.29)
	local quad = model:GetAttribute("Archetype") == "Quadruped"
	if quad then
		amp = math.min(amp, 1.3)
	end
	local now = os.clock()
	state.react = { Def = def, Start = now, Scale = scale * (1 + 0.35 * (amp - 1)), Amp = amp }
	local heavy = set.Heavy
	if amp >= 1.2 and heavy and kind ~= "Heavy" and kind ~= "Block" then
		state.react.Over = { Def = heavy, Start = now + 0.04, Scale = scale * 1.1, Amp = math.min((amp - 1) * 2, quad and 0.45 or 0.8) }
	end
	return true
end

-- The attacker's clip holds on its contact frame for a moment: the blow has weight.
function NightmareAnimator:HitStop(model: Model?, time: number)
	local state = model and tracked[model]
	if state then
		state.hitStopUntil = os.clock() + time
	end
end

-- STUDIO CHECK: every ability must play its own animation, with a Hit frame (the moment the
-- server lands it), on every body plan - never a generic swing, never an idle. Prints a line
-- per gap, then a summary ("[AnimAudit]").
local function auditAbilities()
	local plans = { "Biped", "Quadruped", "Floating" }
	local checked, gaps = 0, 0
	local ids = {}
	for id in AbilityDefinitions.ById do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local name = "Ability_" .. id
		for _, plan in plans do
			checked += 1
			local def = (POSES[plan] and POSES[plan][name]) or (POSES.Common and POSES.Common[name])
			local hit = false
			for _, marker in def and def.Markers or {} do
				if marker[2] == "Hit" then
					hit = true
				end
			end
			if not def then
				gaps += 1
				print(("[AnimAudit] %s on %s: NO CLIP (it would play the generic swing)"):format(id, plan))
			elseif not hit and AbilityDefinitions.ById[id].Type ~= "Shield" then
				gaps += 1
				print(("[AnimAudit] %s on %s: clip has no Hit marker"):format(id, plan))
			end
		end
	end
	print(("[AnimAudit] abilities: %d ability x body checks, %d gaps"):format(checked, gaps))
end

function NightmareAnimator:Start()
	if IS_STUDIO and Config.Animation and Config.Animation.AuditInStudio then
		task.defer(auditAbilities)
	end
	-- the sculpted part meshes, loaded up front: a body showing up shouldn't be missing pieces
	-- for its first moments
	task.spawn(function()
		local meshes = Shared:FindFirstChild("Meshes")
		local templates = meshes and meshes:FindFirstChild("PartMeshes")
		if templates then
			pcall(ContentProvider.PreloadAsync, ContentProvider, templates:GetChildren())
		end
	end)

	for _, tag in { "Nightmare", "Enemy" } do
		for _, model in CollectionService:GetTagged(tag) do
			track(model)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(track)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(untrack)
	end

	-- (and what the network laid on it since, before it is drawn)
	RunService.PreRender:Connect(function()
		for model, state in tracked do
			if state.stood and model.PrimaryPart then
				holdStood(state, model.PrimaryPart, os.clock())
			end
		end
	end)
	-- (put back as soon as the frame is drawn, before any other code of the next one)
	RunService.PreAnimation:Connect(function()
		for _, state in tracked do
			unsettle(state)
		end
	end)
	RunService:BindToRenderStep("NightmareRoots", Enum.RenderPriority.Last.Value + 1, function()
		for model, state in tracked do
			if (state.gait or state.easeYaw) and model.PrimaryPart then
				settleRoot(state, model.PrimaryPart)
			end
		end
	end)
	RunService.PreSimulation:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local cameraPosition = camera.CFrame.Position
		local now = os.clock()
		-- Studio scrubbing: workspace attributes NMScrubAction = "Heavy", NMScrubTime = 0.45
		-- hold every Nightmare on that frame of its body plan's keyframed attack
		-- (NMScrubAction = "Lab" holds the pose in the NMPoseLab attribute (JSON), so a move
		-- can be tuned live from the command bar)
		local scrubAction, scrubTime = IS_STUDIO and Workspace:GetAttribute("NMScrubAction"), Workspace:GetAttribute("NMScrubTime")
		local labDef = nil
		if scrubAction == "Lab" then
			local source = Workspace:GetAttribute("NMPoseLab")
			if source ~= labCache.Source then
				labCache.Source = source
				local ok, decoded = pcall(HttpService.JSONDecode, HttpService, source or "")
				labCache.Def = ok and type(decoded) == "table" and decoded or nil
			end
			labDef = labCache.Def
		end
		for model, state in tracked do
			local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - cameraPosition).Magnitude <= CULL_DISTANCE then
				if type(scrubAction) == "string" and type(scrubTime) == "number" then
					local library = libraryFor(model)
					local def = labDef or (library and library[scrubAction]) or (POSES.Common and POSES.Common[scrubAction])
					if def then
						state.action = scrubAction
						state.pose = { Def = def, Start = now - scrubTime, Speed = 1, LastT = math.huge }
					end
				end
				animate(state, root, dt, now)
			end
		end
	end)
end

return NightmareAnimator
