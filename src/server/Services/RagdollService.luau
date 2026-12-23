--[[
	RagdollService  (ModuleScript)
	Location: ServerScriptService/Server/Services/RagdollService

	Realistic ragdoll knockdowns (Config.Ragdoll). A big HEAVY hit throws a Handler or a
	Nightmare off its feet with real physics, then it gets back up.

	What makes it look real:
	  * Anatomical joints: knees and elbows are HINGES that only bend the natural way; the
	    neck and waist barely move; shoulders and hips swing wide; wrists / ankles flex a
	    little (JOINTS below). Unknown joints (Nightmare parts) get a sensible default.
	  * Joint friction: every joint resists a little, like muscle, so limbs fall with weight
	    instead of flailing like rope.
	  * Body physics: neighbouring body parts don't collide with each other (no jitter),
	    limbs grip the floor (high friction, no bounce).
	  * The hit throws the body AWAY from the attacker and tips it over backwards (a spin
	    around the right axis), instead of a random tumble.
	  * It only gets back up once the body has settled (not mid-air), and the client plays
	    a face-down or face-up get-up to match how it landed.

	Works with both joint types: Motor6D (classic rigs, Nightmares) and AnimationConstraint
	(avatars with Roblox's joint upgrade). The joint holding the HumanoidRootPart stays.
	While down: the model's "Ragdolled" attribute is true (Nightmare AI pauses, Handlers
	can't attack or dive). Bosses (KnockbackImmune) only go down when CombatService's
	odd-time roll lets them (options.AllowImmune): they topple slowly and are stood back up
	on the floor at their full height.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Passives = require(Shared:WaitForChild("PassiveDefinitions"))

local RagdollService = {}

local CFG = Config.Ragdoll
local active = {} -- [Model] = record
local lastDown = setmetatable({}, { __mode = "k" }) -- [Model] = os.clock()

-- Anatomical limits (degrees) and friction (muscle resistance) per joint name.
-- Hinge: Lower/Upper around the joint's X axis (knee bends back: negative; elbow bends forward: positive).
local JOINTS = {
	Neck = { Type = "Ball", Cone = 30, Twist = 35, Friction = 18 },
	Waist = { Type = "Ball", Cone = 25, Twist = 25, Friction = 45 },
	LeftShoulder = { Type = "Ball", Cone = 95, Twist = 75, Friction = 5 },
	RightShoulder = { Type = "Ball", Cone = 95, Twist = 75, Friction = 5 },
	LeftElbow = { Type = "Hinge", Lower = 0, Upper = 140, Friction = 3 },
	RightElbow = { Type = "Hinge", Lower = 0, Upper = 140, Friction = 3 },
	LeftWrist = { Type = "Ball", Cone = 40, Twist = 30, Friction = 1 },
	RightWrist = { Type = "Ball", Cone = 40, Twist = 30, Friction = 1 },
	LeftHip = { Type = "Ball", Cone = 75, Twist = 35, Friction = 14 },
	RightHip = { Type = "Ball", Cone = 75, Twist = 35, Friction = 14 },
	LeftKnee = { Type = "Hinge", Lower = -140, Upper = 0, Friction = 6 },
	RightKnee = { Type = "Hinge", Lower = -140, Upper = 0, Friction = 6 },
	LeftAnkle = { Type = "Ball", Cone = 30, Twist = 20, Friction = 2 },
	RightAnkle = { Type = "Ball", Cone = 30, Twist = 20, Friction = 2 },
}
-- (a Nightmare's sculpted legs, NightmareAssembler: a hound's front legs bend at the elbow, the
-- other way to a knee; a spider's knee, "Knee" with its KneeOffset far out, isn't a hinge about X)
local BACK_KNEE = { Type = "Hinge", Lower = -130, Upper = 8, Friction = 8 }
local ELBOW_KNEE = { Type = "Hinge", Lower = -8, Upper = 130, Friction = 8 }
local SPLAYED_KNEE = { Type = "Ball", Cone = 40, Twist = 15, Friction = 8 }
local CREATURE_ANKLE = { Type = "Ball", Cone = 35, Twist = 20, Friction = 4 }
local CHAIN_LINK = { Type = "Ball", Cone = 80, Twist = 20, Friction = 0.4 } -- (a tail's, tentacle's, wing's lengths go limp: they fold under a body, and never prop it up)
local DEFAULT_JOINT = { Type = "Ball", Cone = 55, Twist = 40, Friction = 10 }

local LIMB_PHYSICS = PhysicalProperties.new(0.9, 0.9, 0.02, 1, 1) -- density, friction, elasticity

function RagdollService:Init(services)
	self.Services = services
	self.PlayerFX = Net.Get("PlayerFX")
end

function RagdollService:IsRagdolled(model: Model): boolean
	return active[model] ~= nil
end

-- Throws a freshly ragdolled body as ONE object: every loose piece gets the launch velocity
-- plus the tumble (spin) around the root. Once the joints are physics constraints, each
-- limb is its own assembly, so pushing only the root would leave the body folding in place.
-- (The client does the same for its own character: HandlerAnimator.)
function RagdollService.Throw(model: Model, velocity: Vector3, spin: Vector3)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local center = root and root.Position or model:GetPivot().Position
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not part.Anchored and part.AssemblyRootPart == part then
			part.AssemblyLinearVelocity = velocity + spin:Cross(part.Position - center)
			part.AssemblyAngularVelocity = spin
		end
	end
end

-- Builds the physical joint for one rig joint (between attachments a0 and a1).
local function makeJoint(record, name: string, a0: Attachment, a1: Attachment)
	local spec = JOINTS[name] or DEFAULT_JOINT
	if name:match("^Knee_") then
		local model = a0:FindFirstAncestorOfClass("Model")
		local at = model and model:GetAttribute("KneeOffset")
		if typeof(at) == "Vector3" and math.abs(at.X) > 0.4 * at.Magnitude then
			spec = SPLAYED_KNEE
		else
			spec = name:match("^Knee_F") and ELBOW_KNEE or BACK_KNEE
		end
	elseif name:match("^Chain_") then
		spec = CHAIN_LINK
	elseif name:match("^Ankle_") then
		spec = CREATURE_ANKLE
	end
	local constraint
	if spec.Type == "Hinge" then
		constraint = Instance.new("HingeConstraint")
		constraint.LimitsEnabled = true
		constraint.LowerAngle = spec.Lower
		constraint.UpperAngle = spec.Upper
		-- a weak motor holding still = friction in the joint
		constraint.ActuatorType = Enum.ActuatorType.Motor
		constraint.AngularVelocity = 0
		constraint.MotorMaxTorque = spec.Friction * 40
	else
		constraint = Instance.new("BallSocketConstraint")
		constraint.LimitsEnabled = true
		constraint.UpperAngle = spec.Cone
		constraint.TwistLimitsEnabled = true
		constraint.TwistLowerAngle = -spec.Twist
		constraint.TwistUpperAngle = spec.Twist
		constraint.MaxFrictionTorque = spec.Friction * 40
	end
	constraint.Name = "RagdollJoint"
	constraint.Attachment0 = a0
	constraint.Attachment1 = a1
	constraint.Parent = a0.Parent
	table.insert(record.Created, constraint)
	-- the two body parts at a joint overlap: never let them push each other (jitter)
	local noCollide = Instance.new("NoCollisionConstraint")
	noCollide.Part0 = a0.Parent :: BasePart
	noCollide.Part1 = a1.Parent :: BasePart
	noCollide.Parent = a0.Parent
	table.insert(record.Created, noCollide)
end

-- The pieces you can see on either side of a joint (a thigh and its shin, a shoulder and the chest)
-- are welded to small unseen blocks that carry the joints, and they overlap: left to collide, they
-- shove each other for as long as the body lies there. (Live: a downed hound walked itself round at
-- a steady 1-2 rad/s, up to 184 degrees, on its own knees.)
local function letOverlap(model: Model, record)
	local pieces, holder = {}, {} -- [block] = what is welded on it; [block] = the block it hangs from
	for _, d in model:GetDescendants() do
		if d:IsA("Weld") and d.Part0 and d.Part1 and d.Part1.Transparency < 1 then
			pieces[d.Part0] = pieces[d.Part0] or {}
			table.insert(pieces[d.Part0], d.Part1)
		elseif d:IsA("Motor6D") and d.Part0 and d.Part1 then
			holder[d.Part1] = d.Part0
		end
	end
	local function pass(a: BasePart, b: BasePart)
		local pair = Instance.new("NoCollisionConstraint")
		pair.Part0, pair.Part1 = a, b
		pair.Parent = a
		table.insert(record.Created, pair)
	end
	-- (and its legs pass each other: four of them folded under one body have nowhere else to go)
	local legs = {}
	for joint in record.Joints do
		local leg = joint:IsA("Motor6D") and (joint.Name:match("^Sub_Legs_(%w+)$") or joint.Name:match("^Knee_(%w+)$") or joint.Name:match("^Ankle_(%w+)$"))
		for _, piece in leg and pieces[joint.Part1] or {} do
			table.insert(legs, { leg, piece })
		end
	end
	for i, a in legs do
		for j = i + 1, #legs do
			if legs[j][1] ~= a[1] then
				pass(a[2], legs[j][2])
			end
		end
	end
	for joint in record.Joints do
		if joint:IsA("Motor6D") then
			local own, above, guard = pieces[joint.Part1], joint.Part0, 0
			while above and not pieces[above] and guard < 5 do -- (past blocks with nothing on them)
				above, guard = holder[above], guard + 1
			end
			for _, a in own or {} do
				for _, b in above and pieces[above] or {} do
					pass(a, b)
				end
			end
		end
	end
end

-- Its limbs pass through walls while they are animated, so one can be INSIDE a ring post, a rope or a tree when
-- the body goes limp. Solid then, it was wedged there and shook the whole body from it (a beaten fighter
-- in the corner, its tail in the post, never lay still). Such a limb passes that one thing; the rest of
-- the body still stops against it, and everything still lands on the floor under it.
local function freeOfWalls(model: Model, record, root: BasePart)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	params.CollisionGroup = root.CollisionGroup
	params.MaxParts = 8
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Exclude
	down.FilterDescendantsInstances = { model }
	down.RespectCanCollide = true
	down.CollisionGroup = root.CollisionGroup
	local floor = workspace:Raycast(root.Position, Vector3.new(0, -40, 0), down)
	for part in record.Parts do
		for _, wall in workspace:GetPartsInPart(part, params) do
			if wall.Anchored and not wall:IsA("Terrain") and not (floor and floor.Instance == wall) then
				local pair = Instance.new("NoCollisionConstraint")
				pair.Part0, pair.Part1 = part, wall
				pair.Parent = part
				table.insert(record.Created, pair)
			end
		end
	end
end

-- A creature's pieces weigh nothing while it is animated (all its weight is the root's). Limp, that left a
-- body of 42 jointed to limbs of nearly none, and nothing the solver did with them came to rest: hands and
-- feet thrashed at 40 studs/s for as long as it lay there. So a limb has the weight of its size while it
-- is limp: `LIMB_DENSITY`, and never so little beside the body that it flails, or so much that it drags it.
local LIMB_DENSITY, LIMB_LEAST, LIMB_MOST = 0.35, 1.5, 12
local function weigh(model: Model, record)
	local holder, volume = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("Weld") and d.Part0 and d.Part1 then
			holder[d.Part1] = d.Part0
		end
	end
	for part, saved in record.Parts do
		if saved.Massless then
			local on = holder[part] or part
			volume[on] = (volume[on] or 0) + part.Size.X * part.Size.Y * part.Size.Z
		end
	end
	for part, saved in record.Parts do
		if saved.Massless then
			local v = math.max(volume[holder[part] or part], 0.001)
			local density = math.clamp(math.clamp(v * LIMB_DENSITY, LIMB_LEAST, LIMB_MOST) / v, 0.01, 50)
			part.CustomPhysicalProperties = PhysicalProperties.new(density, LIMB_PHYSICS.Friction, LIMB_PHYSICS.Elasticity, 1, 1)
			part.Massless = false
		end
	end
end

-- Once it is down it comes to REST: whatever turn about the upright it still has dies away, the way
-- a heavy body's does against the floor. (Limbs jostling at their limits kept a downed body turning.
-- Each piece only ever loses motion of its own: turning them all by the torso's spin, a noisy
-- number, fed the jostling instead, and a downed hound took 3.5 s to lie still.)
local REST_AFTER, REST_TURN, REST_SLIDE = 0.45, 9, 3 -- seconds after the fall starts; share of its turn / slide lost per second
local DEAD_STILL, DEAD_HELD = 0.7, 0.3
local ROLL_TIME, ROLLED = 0.8, math.cos(math.rad(80))
local ROLL_LIFT = 12 -- (studs a second up, to get its feet out from under it)
local TIP_GIANT = 2.4 -- (a boss topples slowly: at the usual rate the Titan went on over onto its head)
local TIP_AFTER, TIP_TILL, TIP_RATE, TIPPED = 0.3, 1.2, 4.5, math.cos(math.rad(65))
local LIE_AFTER, LIE_STILL = 0.9, 7 -- (and then all its swinging: a heavy hammer hand bobbed at its shoulder's limit till the body was gone)
local function bringToRest(model: Model, record, root: BasePart)
	local started, slow = os.clock(), 0
	local rolling = record.Roll and root.CFrame.LookVector * record.Roll
	local loop
	loop = RunService.Heartbeat:Connect(function(dt)
		if active[model] ~= record or not root.Parent then
			loop:Disconnect()
			return
		end
		-- (four legs and a barrel of a body land the right way up, and sat there: its middle keeps going over
		-- till it is on its side, or has had its time)
		if rolling then
			if os.clock() - started > ROLL_TIME or root.CFrame.UpVector.Y < ROLLED then
				rolling = nil
			else
				root.AssemblyAngularVelocity = rolling
			end
		end
		-- (and two legs with a post or the ropes behind them folded straight down, and sat there bolt upright:
		-- a body put down goes on over, the way it was going, or onto its face if there is no room that way)
		local age = os.clock() - started
		if record.Tip and age > TIP_AFTER then
			if age > TIP_TILL or root.CFrame.UpVector.Y < TIPPED then
				record.Tip = nil
			else
				local w = root.AssemblyAngularVelocity
				root.AssemblyAngularVelocity = record.Tip * (model:GetAttribute("KnockbackImmune") and TIP_GIANT or TIP_RATE) + Vector3.new(0, w.Y, 0)
			end
		end
		if os.clock() - started < REST_AFTER or root.AssemblyLinearVelocity.Magnitude > 8 or root:GetNetworkOwner() ~= nil then
			return
		end
		-- (a dead one, once down, is still for good: a hand trapped under it worked loose after two seconds
		-- and it hopped)
		-- (slow for a while, not just at the top of a bounce: held at the first slow moment, a hound froze
		-- propped on a tentacle with its body off the ground)
		slow = record.Dead and os.clock() - started > DEAD_STILL and root.AssemblyLinearVelocity.Magnitude < 1.2 and slow + dt or 0
		if slow > DEAD_HELD then
			for _, part in record.Loose do
				part.Anchored = true
			end
			loop:Disconnect()
			return
		end
		local turn, slide = math.exp(-REST_TURN * dt), math.exp(-REST_SLIDE * dt)
		local still = os.clock() - started > LIE_AFTER and math.exp(-LIE_STILL * dt) or 1
		for _, part in record.Loose do
			if part.Parent and part.AssemblyRootPart == part then
				local v, w = part.AssemblyLinearVelocity, part.AssemblyAngularVelocity
				part.AssemblyLinearVelocity = Vector3.new(v.X * slide, v.Y, v.Z * slide)
				part.AssemblyAngularVelocity = Vector3.new(w.X * still, w.Y * turn, w.Z * still)
			end
		end
	end)
end

local function restore(model: Model, record)
	if active[model] ~= record then
		return
	end
	active[model] = nil
	local dead = model:FindFirstChildOfClass("Humanoid")
	if dead and dead.Health <= 0 and not Players:GetPlayerFromCharacter(model) then
		return -- (killed, or finished while it was floored: it stays down, limp)
	end
	for _, item in record.Created do
		if item.Parent then
			item:Destroy()
		end
	end
	for joint in record.Joints do
		if joint.Parent then
			joint.Enabled = true
		end
	end
	for part, saved in record.Parts do
		if part.Parent then
			part.CanCollide = saved.CanCollide
			part.CustomPhysicalProperties = saved.Physics
			part.Massless = saved.Massless
		end
	end
	for part, group in record.Solid do
		if part.Parent then
			part.CollisionGroup = group
		end
	end
	if not model.Parent then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
	end
	-- Server-owned bodies (Nightmares) are stood back up here; a Handler's client stands
	-- itself up (its Humanoid gets up as soon as PlatformStand ends).
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and not Players:GetPlayerFromCharacter(model) and humanoid and humanoid.Health > 0 then
		-- how it came down (the client gets up from that: "GetUpFrom"), and which way it faces
		-- once up: off its back it sits up facing its feet, off its front it pushes up facing
		-- where its head was, off its side it comes up the way it was facing
		local cf = root.CFrame
		local look, up = cf.LookVector, cf.UpVector
		local from, face
		if look.Y > 0.55 then
			from, face = "Back", -up
		elseif look.Y < -0.55 then
			from, face = "Front", up
		else
			-- (on its side: four legs roll up onto their feet facing the way it was; two roll onto
			-- the front and push up, facing where the head was)
			from = cf.RightVector.Y > 0 and "SideL" or "SideR"
			face = model:GetAttribute("Archetype") == "Quadruped" and look or up
		end
		if up.Y > 0.8 then
			from, face = "Feet", look -- (never really went over: it just steadies itself)
		end
		model:SetAttribute("GetUpFrom", from)
		local flat = Vector3.new(face.X, 0, face.Z)
		flat = flat.Magnitude > 0.05 and flat.Unit or Vector3.zAxis
		-- (stood up over its FEET: lying, they are a leg and a hip away from the middle of it, and
		-- the client brings the body up over them, NightmareAnimator GetUp)
		local shift = Vector3.zero
		local foot = model:GetAttribute("FootOffset")
		local legsJoint = model:FindFirstChild("Joint_Legs", true) or model:FindFirstChild("Sub_Legs_L", true)
		if typeof(foot) == "Vector3" and legsJoint and legsJoint:IsA("Motor6D") and from ~= "Feet"
			and (model:GetAttribute("Archetype") ~= "Quadruped" or from == "SideL" or from == "SideR") then
			-- (as NightmareAnimator GetUp lays it: the hips low, the legs out straight from them)
			local L, H0 = foot.Magnitude, math.abs(foot.Y)
			local low = math.min(model:GetAttribute("GetUpLow") or 0.8, H0 * 0.6)
			local out0 = math.sqrt(foot.X * foot.X + foot.Z * foot.Z)
			-- (off its back the feet are a little nearer the hips than straight out, off its front a
			-- little further: standing, the foot is out0 ahead of its hip)
			local ahead = model:GetAttribute("Archetype") == "Quadruped" and 0 or (from == "Back" and -out0 or out0)
			local reach = math.abs(legsJoint.C0.Position.Y) + math.sqrt(math.max(L * L - low * low, 0)) + ahead
			-- (its feet lie the way its body's "down" points, whichever way it fell)
			local down = Vector3.new(-up.X, 0, -up.Z)
			shift = down.Magnitude > 0.05 and down.Unit * reach * math.min(down.Magnitude * 1.5, 1) or Vector3.zero
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		-- stand it up ON the floor beneath it at its proper height (a boss's hips are many
		-- studs up: lifting it a fixed amount would leave it half in the ground)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { model }
		local over = root.Position + shift
		if next(record.Solid) then
			-- (the other fighter may be standing right over it, and they are solid to each other again now: it
			-- comes up beside them, not inside them)
			for _, part in workspace:GetPartBoundsInRadius(over, 4) do
				if part.Name == "HumanoidRootPart" and part.CollisionGroup == "UGFighters" and not part:IsDescendantOf(model) then
					local apart = (over - part.Position) * Vector3.new(1, 0, 1)
					local clear = apart.Magnitude > 0.1 and apart.Unit or -part.CFrame.LookVector * Vector3.new(1, 0, 1)
					if apart.Magnitude < 4.5 then
						params.FilterDescendantsInstances = { model, part.Parent }
						local spot = Vector3.new(part.Position.X, over.Y + 1, part.Position.Z)
						for _, turn in { 0, 60, -60, 120, -120, 180 } do
							local way = CFrame.Angles(0, math.rad(turn), 0) * clear
							if not workspace:Raycast(spot, way * 7, params) then
								over = Vector3.new(part.Position.X, over.Y, part.Position.Z) + way * 4.5
								break
							end
						end
					end
					break
				end
			end
		end
		local hit = workspace:Raycast(over + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), params)
		local standY = hit and (hit.Position.Y + humanoid.HipHeight + root.Size.Y / 2 + 0.2) or (root.Position.Y + 1.5)
		local at = Vector3.new(over.X, standY, over.Z)
		model:PivotTo(CFrame.lookAt(at, at + flat))
	end
	model:SetAttribute("Ragdolled", nil)
end

-- Gets up once the body has (mostly) stopped moving, so nobody stands up mid-air.
local function restoreWhenSettled(model: Model, record, root: BasePart)
	local deadline = os.clock() + 2
	while active[model] == record and root.Parent and os.clock() < deadline do
		if root.AssemblyLinearVelocity.Magnitude < 4 then
			break
		end
		task.wait(0.15)
	end
	restore(model, record)
end

-- Knocks `model` down. `direction` = flat direction of the hit (away from the attacker),
-- `throw` = launch velocity for a Handler (client-owned; Nightmares were already thrown by
-- CombatService's knockback). Returns true if it happened.
-- options: AllowImmune (a boss, floored by CombatService's odd-time roll), SpinScale (how
-- fast it tips over: a huge body topples slowly), Flip (rad/s: a leg sweep's heels-over-
-- head rotation instead of the usual tip-over), Dead (the blow that finished it: even a
-- hovering body drops), Roll (rad/s, kept up till it lies there: over onto its right side, or its left below zero).
function RagdollService:Ragdoll(model: Model, throw: Vector3?, direction: Vector3?, duration: number?, options): boolean
	if active[model] or (model:GetAttribute("KnockbackImmune") and not (options and options.AllowImmune)) then
		return false
	end
	if model:GetAttribute("Rooted") then
		return false -- (the Abyssal Maw: half of it is under the floor)
	end
	if Passives.Has(model, "Hover") and not (options and options.Dead) then
		return false -- (passive) it just drifts with the blow: never floored
	end
	local now = os.clock()
	if lastDown[model] and now - lastDown[model] < CFG.Cooldown and not (options and options.IgnoreCooldown) then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or root.Anchored then
		return false
	end
	lastDown[model] = now

	-- FOUR LEGS prop a body up: pushed straight back it only sat down where it stood (live: the Storm Beast,
	-- floored from any side, never leaned more than 6 degrees). Put down, it rolls onto its side, the way
	-- the blow was going (options.Flip, a throw heels over head, has it over already)
	local roll = options and options.Roll
	if not roll and not (options and options.Flip) and direction and model:GetAttribute("Archetype") == "Quadruped" then
		roll = direction:Dot(root.CFrame.RightVector) >= 0 and 5 or -5
		throw = throw and Vector3.new(throw.X, math.max(throw.Y, ROLL_LIFT), throw.Z)
	end
	local record = { Joints = {}, Parts = {}, Created = {}, Solid = {}, Dead = options and options.Dead, Roll = roll }
	for _, joint in model:GetDescendants() do
		if joint:IsA("AnimationConstraint") and joint.Enabled and joint.Attachment0 and joint.Attachment1 then
			-- avatars with Roblox's joint upgrade: reuse the joint's own attachments
			local a0, a1 = joint.Attachment0, joint.Attachment1
			if a0.Parent ~= root and a1.Parent ~= root and a0.Parent:IsA("BasePart") and a1.Parent:IsA("BasePart") then
				makeJoint(record, joint.Name, a0, a1)
				record.Joints[joint] = true
				joint.Enabled = false
			end
		elseif joint:IsA("Motor6D") and joint.Enabled and joint.Part0 and joint.Part1 and joint.Part0 ~= root and joint.Part1 ~= root then
			local a0 = Instance.new("Attachment")
			a0.Name = "RagdollA0"
			a0.CFrame = joint.C0
			a0.Parent = joint.Part0
			local a1 = Instance.new("Attachment")
			a1.Name = "RagdollA1"
			a1.CFrame = joint.C1
			a1.Parent = joint.Part1
			table.insert(record.Created, a0)
			table.insert(record.Created, a1)
			makeJoint(record, joint.Name, a0, a1)
			record.Joints[joint] = true
			joint.Enabled = false
		end
	end
	letOverlap(model, record)
	-- (an Underground fighter is solid to the other one, and its group to itself: limp, every limb and its
	-- tail shoved its own body and the winner standing over it, and it thrashed in the ropes for as long as
	-- it lay there. Down, it passes both, like a companion does; solid again once it is up.)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.CollisionGroup == "UGFighters" then
			record.Solid[part] = part.CollisionGroup
			part.CollisionGroup = "Nightmares"
		end
	end
	for _, part in model:GetDescendants() do
		local accessory = part:FindFirstAncestor("HeldWeapon") or part:FindFirstAncestor("FistRightHand") or part:FindFirstAncestor("FistLeftHand")
		if part:IsA("BasePart") and part ~= root and (part.Transparency < 1 or part:GetAttribute("Gloved")) and not accessory then
			record.Parts[part] = { CanCollide = part.CanCollide, Physics = part.CustomPhysicalProperties, Massless = part.Massless }
			part.CanCollide = true
			part.CustomPhysicalProperties = LIMB_PHYSICS
		end
	end
	freeOfWalls(model, record, root)
	weigh(model, record)
	-- (nothing may hold it upright while it falls: a companion fighting has its facing align on, a
	-- 1e7 torque, and live it dropped into the splits with its body bolt upright instead of going over)
	for _, item in root:GetChildren() do
		if item:IsA("AlignOrientation") and item.Enabled then
			item.Enabled = false
		end
	end
	humanoid.PlatformStand = true
	model:SetAttribute("Ragdolled", true)
	active[model] = record

	-- tip over backwards, away from the hit (head goes the way the hit pushes)
	local dir = direction and Vector3.new(direction.X, 0, direction.Z)
	dir = dir and dir.Magnitude > 0.01 and dir.Unit or nil
	-- (options.Flip: a swept body rotates much faster, heels over head)
	local spin = dir and Vector3.yAxis:Cross(dir) * (options and options.Flip or 7) * (options and options.SpinScale or 1) or nil

	if roll then
		spin = root.CFrame.LookVector * roll
	end

	local length = duration or CFG.Duration
	if Passives.Has(model, "Bouncy") then
		length *= Passives.ById.Bouncy.DurationMultiplier -- (passive) springs back up
	end
	local player = Players:GetPlayerFromCharacter(model)
	if not player and record.Dead and root:GetNetworkOwner() ~= nil then
		-- (a beaten Nightmare its player was driving: the possession ends with this same blow and the
		-- body comes back to the server, so a throw sent to the client was lost and it only slumped)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and not part.Anchored and part.AssemblyRootPart == part then
				part:SetNetworkOwner(nil)
			end
		end
	end
	if player then
		self.PlayerFX:FireClient(player, "Ragdoll", { Velocity = throw or Vector3.zero, Spin = spin, Duration = length })
	elseif root:GetNetworkOwner() == nil then
		RagdollService.Throw(model, throw or root.AssemblyLinearVelocity, spin or Vector3.zero)
		if dir and not record.Roll and not (options and options.Flip) then
			local room = RaycastParams.new()
			room.FilterType = Enum.RaycastFilterType.Exclude
			room.FilterDescendantsInstances = { model }
			room.RespectCanCollide = true
			room.CollisionGroup = root.CollisionGroup
			local blocked = workspace:Raycast(root.Position, dir * 6, room)
			record.Tip = Vector3.yAxis:Cross(blocked and -dir or dir)
		end
		record.Loose = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and not part.Anchored then
				table.insert(record.Loose, part)
			end
		end
		bringToRest(model, record, root)
	elseif model:GetAttribute("PossessedBy") and root:GetNetworkOwner().UserId == model:GetAttribute("PossessedBy") then
		-- a Nightmare its player is driving (NIGHTMARE UNDERGROUND): their client simulates
		-- it, so the throw happens there
		self.Services.PossessionService:AllowBurst(model, length + 0.5)
		self.PlayerFX:FireClient(root:GetNetworkOwner(), "BodyRagdoll", { Model = model, Velocity = throw or Vector3.zero, Spin = spin or Vector3.zero })
	end
	task.delay(length, restoreWhenSettled, model, record, root)
	return true
end

-- A beaten body lies there for `seconds`, then fades out and is gone (it blinked out).
local FADE = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
function RagdollService:TakeAway(model: Model, seconds: number)
	task.delay(math.max(seconds - FADE.Time, 0), function()
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") or item:IsA("Decal") then
				if item.Transparency < 1 then
					TweenService:Create(item, FADE, { Transparency = 1 }):Play()
				end
			elseif item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") or item:IsA("Highlight") or item:IsA("BillboardGui") then
				(item :: any).Enabled = false
			elseif item:IsA("Light") then
				TweenService:Create(item, FADE, { Brightness = 0 }):Play()
			end
		end
		task.wait(FADE.Time)
		if model.Parent then
			model:Destroy()
		end
	end)
end

function RagdollService:Start()
	Players.PlayerRemoving:Connect(function(player)
		local character = player.Character
		if character then
			active[character] = nil
		end
	end)
end

return RagdollService
