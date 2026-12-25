--[[
	FightAim  (ModuleScript, client)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/FightAim

	EVERY BLOW CONNECTS. A clip's strikes are keyed on the guard's centre line, but every body and
	every opponent is a different size. So around each contact frame (a clip's Aim list:
	{ T, Arm = limb, At = "Head" | "Body" | "Legs" }) the striking limb is laid over the clip:
	  * it straightens fully (the elbow / knee opens right out)
	  * the whole limb points at the enemy's body, wherever that is
	  * if it would still fall short, the body drives forward the rest of the way
	Used for Nightmares and bosses (NightmareAnimator) and Handlers (HandlerAnimator). Nothing
	here affects play: hits are still the server's.

	Limbs: Left, Right (arms), LeftLeg, RightLeg, FrontLeft, FrontRight (a four-legged body's).

	Studio: workspace attribute FightAimLog = true prints how far each limb was from the body it
	hit, on its contact frame (negative: sunk in).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Outline = require(script.Parent:WaitForChild("Outline"))

local FightAim = {}

local RANGE = 11 -- studs round the striker to look for what it's hitting
local LEAD = 0.1 -- seconds before contact the limb starts straightening
local HOLD = 0.05 -- stays out this long after contact
local RELEASE = 0.1 -- then comes back to the clip over this long
local MAX_DRIVE = 2.4 -- studs the body may drive forward to close the last of the gap
local HANG = Vector3.new(0, -1, 0) -- which way a limb lies at rest in its joint's frame

-- which joints a limb is, on each kind of body: { limb joint, bend joint }
local CREATURE = {
	Left = { "Joint_LeftArm", "Sub_LeftArm_Fore", "Sub_LeftArm_Hand" },
	Right = { "Joint_RightArm", "Sub_RightArm_Fore", "Sub_RightArm_Hand" }, -- (a wrist: the Mirror Warden's)
	LeftLeg = { "Sub_Legs_L", "Knee_L" },
	RightLeg = { "Sub_Legs_R", "Knee_R" },
	FrontLeft = { "Sub_Legs_FL" },
	FrontRight = { "Sub_Legs_FR" },
	BackLeft = { "Sub_Legs_BL" },
	BackRight = { "Sub_Legs_BR" },
	Tail = { "Joint_Tail" },
	Trunk = { "Sub_Tail_1" }, -- (what the Mirror Warden has for legs)
	Face = { "Joint_Head" }, -- (the Abyssal Maw's: head and four jaws; a beast's, biting)
}
local HANDLER = {
	Left = { "LeftShoulder", "LeftElbow", Sizes = { "LeftUpperArm", "LeftLowerArm", "LeftHand" } },
	Right = { "RightShoulder", "RightElbow", Sizes = { "RightUpperArm", "RightLowerArm", "RightHand" } },
	LeftLeg = { "LeftHip", "LeftKnee", Sizes = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" } },
	RightLeg = { "RightHip", "RightKnee", Sizes = { "RightUpperLeg", "RightLowerLeg", "RightFoot" } },
}

-- A joint's two ends (avatars with Roblox's joint upgrade have AnimationConstraints, not Motor6Ds).
local function upper(joint): CFrame
	return joint:IsA("Motor6D") and joint.C0 or joint.Attachment0.CFrame
end
local function lower(joint): CFrame
	return joint:IsA("Motor6D") and joint.C1 or joint.Attachment1.CFrame
end
local function parentPart(joint): BasePart?
	return joint:IsA("Motor6D") and joint.Part0 or (joint.Attachment0 and joint.Attachment0.Parent)
end
local function childPart(joint): BasePart?
	return joint:IsA("Motor6D") and joint.Part1 or (joint.Attachment1 and joint.Attachment1.Parent)
end

-- How far through the strike's window we are: 0 (the clip alone) .. 1 (fully out, on target)
local function weightAt(strike, t: number): number
	local lead = strike.Lead or LEAD
	local from = t - (strike.T - lead)
	if from <= 0 then
		return 0
	elseif from < lead then
		local k = from / lead
		return k * k * (3 - 2 * k)
	end
	local after = t - (strike.T + (strike.Hold or HOLD))
	if after <= 0 then
		return 1
	elseif after < RELEASE then
		local k = 1 - after / RELEASE
		return k * k * (3 - 2 * k)
	end
	return 0
end

local function ownerOf(model: Model): Player?
	local id = model:GetAttribute("OwnerUserId")
	if id then
		return Players:GetPlayerByUserId(id)
	end
	return Players:GetPlayerFromCharacter(model)
end

-- What it's hitting: the nearest fighter in front of it that isn't on its own side.
local function targetFor(model: Model, root: BasePart): (Model?, BasePart?)
	local owner = ownerOf(model)
	local monster = owner == nil and CollectionService:HasTag(model, "Enemy") and not model:GetAttribute("BodyParts") -- (a champion reaches as far as its body does)
	local reachBonus = math.max(root.Size.X, root.Size.Z) / 2 + (monster and 10 or 0)
	local best, bestRoot, bestScore = nil, nil, math.huge
	local seen = {}
	local function consider(other: Model)
		if other == model or seen[other] then
			return
		end
		seen[other] = true
		local otherOwner = ownerOf(other)
		if owner and otherOwner == owner then
			return
		end
		local otherIsMonster = CollectionService:HasTag(other, "Enemy")
		if monster and otherIsMonster then
			return
		end
		local otherRoot = other:FindFirstChild("HumanoidRootPart")
		local humanoid = other:FindFirstChildOfClass("Humanoid")
		if not otherRoot or not humanoid or humanoid.Health <= 0 then
			return
		end
		local offset = otherRoot.Position - root.Position
		local reach = RANGE + reachBonus + math.max(otherRoot.Size.X, otherRoot.Size.Z) / 2
		if math.abs(offset.Y) > reach or Vector3.new(offset.X, 0, offset.Z).Magnitude > reach then
			return
		end
		local facing = offset.Magnitude > 0.01 and offset.Unit:Dot(root.CFrame.LookVector) or 1
		if facing < 0.05 then
			return
		end
		-- (a player's side goes for monsters first, other players only if nothing else is there)
		local score = offset.Magnitude * (2 - facing) + ((otherIsMonster or monster) and 0 or 6)
		if score < bestScore then
			best, bestRoot, bestScore = other, otherRoot, score
		end
	end
	for _, tag in { "Enemy", "Nightmare" } do
		for _, other in CollectionService:GetTagged(tag) do
			consider(other)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			consider(player.Character)
		end
	end
	return best, bestRoot
end

-- The point on them the blow is going for, at a height the limb can get to (a boss's head is out
-- of reach: it hits what it can reach).
local function pointOn(target: Model, targetRoot: BasePart, at: string?, joint: Vector3, length: number): Vector3
	local point = targetRoot.Position
	if at == "Legs" then
		point -= Vector3.new(0, targetRoot.Size.Y * 0.5 + 0.5, 0)
	elseif at ~= "Body" then
		local head = target:FindFirstChild("Head") or target:FindFirstChild("Head_Root")
		point = head and head:IsA("BasePart") and head.Position or (targetRoot.Position + Vector3.new(0, targetRoot.Size.Y * 0.3, 0))
	end
	return Vector3.new(point.X, math.clamp(point.Y, joint.Y - length * 0.95, joint.Y + length * 0.8), point.Z)
end

-- Everything hanging off a limb, followed through its welds and joints from the end away from
-- the body (measured at rest: the parts of a body the server moves).
local function measure(model: Model, joint): (number, { BasePart }?)
	local neighbours = {}
	local function link(a, b)
		if a and b then
			neighbours[a] = neighbours[a] or {}
			neighbours[b] = neighbours[b] or {}
			table.insert(neighbours[a], b)
			table.insert(neighbours[b], a)
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			link(d.Part0, d.Part1)
		end
	end
	local start, base = childPart(joint), parentPart(joint)
	if not start or not base then
		return 0
	end
	local pivot = (base.CFrame * upper(joint)).Position
	local seen, stack, longest, parts = { [base] = true, [start] = true }, { start }, 0, {}
	while #stack > 0 do
		local part = table.remove(stack)
		if part.Transparency < 1 then
			table.insert(parts, part)
		end
		local half = part.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					longest = math.max(longest, (part.CFrame:PointToWorldSpace(Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)) - pivot).Magnitude)
				end
			end
		end
		for _, other in neighbours[part] or {} do
			if not seen[other] then
				seen[other] = true
				table.insert(stack, other)
			end
		end
	end
	return longest, parts
end

-- How far a limb, posed as it is now, reaches past its joint in `direction` (world, unit): a head tipped down or a paw
-- held high comes nowhere near as far forward as it is long. `segment`: where its first part is about to be drawn.
local function reachOf(limb, pivot: Vector3, segment: CFrame, direction: Vector3): number
	local start, furthest = childPart(limb.Joint), 0
	for _, part in limb.Parts do
		local at, half = segment * start.CFrame:ToObjectSpace(part.CFrame), part.Size / 2
		local spread = math.abs(at.RightVector:Dot(direction)) * half.X + math.abs(at.UpVector:Dot(direction)) * half.Y + math.abs(at.LookVector:Dot(direction)) * half.Z
		furthest = math.max(furthest, (at.Position - pivot):Dot(direction) + spread)
	end
	return furthest
end

-- The rig, built once per body: `motors` is its joints by name.
function FightAim.Rig(model: Model, motors, isHandler: boolean?)
	return { Model = model, Motors = motors, Root = model:FindFirstChild("HumanoidRootPart"), Names = isHandler and HANDLER or CREATURE, Limbs = {}, Found = {} }
end

-- Where the body is drawn: its root, or, while it catches up with where the server has it (Gait.Body FOLLOW), a little
-- off that. A fist aimed from the root itself would miss by as much.
local function frameOf(rig): CFrame
	return rig.Drawn or rig.Root.CFrame
end

local function limbOf(rig, name: string)
	if rig.Limbs[name] ~= nil then
		return rig.Limbs[name]
	end
	local names = rig.Names[name]
	local joint = names and rig.Motors[names[1]]
	if not joint or not rig.Root then
		rig.Limbs[name] = false
		return false
	end
	-- the chain of joints from the root out to where this limb hangs
	local chain, part, guard = {}, parentPart(joint), 0
	while part and part ~= rig.Root and guard < 8 do
		guard += 1
		local up
		for _, other in rig.Motors do
			if childPart(other) == part then
				up = other
				break
			end
		end
		if not up then
			break
		end
		table.insert(chain, 1, up)
		part = parentPart(up)
	end
	local length, parts = 0, nil
	if names.Sizes then
		for _, partName in names.Sizes do
			local piece = rig.Model:FindFirstChild(partName)
			length += piece and piece.Size.Y or 0
		end
	else
		length, parts = measure(rig.Model, joint)
	end
	local limb = { Joint = joint, Bend = names[2] and rig.Motors[names[2]] or nil, Wrist = names[3] and rig.Motors[names[3]] or nil, Chain = chain, Length = length, Parts = parts }
	rig.Limbs[name] = limb
	return limb
end

-- Lays the clip's strikes over the joints it has just set.
function FightAim.Apply(def, t: number, rig)
	for index, strike in def.Aim do
		local weight = weightAt(strike, t)
		local limb = weight > 0 and limbOf(rig, strike.Arm)
		if limb then
			-- find who it's hitting once per strike, as it starts
			local found = rig.Found[index]
			if not found or found.Def ~= def then
				local target, targetRoot = targetFor(rig.Model, rig.Root)
				found = { Def = def, Target = target, Root = targetRoot }
				rig.Found[index] = found
			end
			if limb.Bend and not strike.Drive then
				limb.Bend.Transform = limb.Bend.Transform:Lerp(CFrame.identity, weight)
			end
			if found.Root and found.Root.Parent then
				local frame = frameOf(rig)
				for _, joint in limb.Chain do
					frame = frame * upper(joint) * joint.Transform * lower(joint):Inverse()
				end
				local pivot = frame * upper(limb.Joint)
				-- (a knee, a tail coming round: the clip's own shape stands, and the body goes in till it reaches.
				-- The knee is as far from the hip as the thigh is long)
				local length = limb.Length
				if strike.Drive and limb.Bend then
					length = (lower(limb.Joint):Inverse() * upper(limb.Bend)).Position.Magnitude + 0.4
				end
				local point = pointOn(found.Target, found.Root, strike.At, pivot.Position, length)
				local along = point - pivot.Position
				local radius = math.max(found.Root.Size.X, found.Root.Size.Z) / 2
				local gap = along.Magnitude - length - radius * 0.6
				-- (a forepaw is laid along its leg and meets them with its edge: a spider's rake stopped 0.25 to 0.36 short)
				if not strike.Drive and (strike.Arm == "FrontLeft" or strike.Arm == "FrontRight") then
					gap += 0.3
				end
				if strike.Drive and not limb.Bend and limb.Parts then
					local across = Vector3.new(along.X, 0, along.Z)
					if across.Magnitude > 0.01 then
						gap = across.Magnitude - reachOf(limb, pivot.Position, pivot * limb.Joint.Transform * lower(limb.Joint):Inverse(), across.Unit) - radius * 0.6
						-- (a tail comes round at a slant: its furthest corner isn't what meets them)
						if strike.Arm == "Tail" then
							gap += 0.6
						elseif strike.Arm == "Face" then
							gap += 0.3 -- (a skull tipped down meets them with its brow, not the corner of its box)
						end
					end
				end
				-- (nowhere near it: the blow isn't for them; the clip's own swing stands)
				if along.Magnitude > 0.1 and gap <= MAX_DRIVE + 3 then
					local direction = pivot:VectorToObjectSpace(along.Unit)
					if direction.Y < 0.999 and not strike.Drive then
						limb.Joint.Transform = limb.Joint.Transform:Lerp(CFrame.fromRotationBetweenVectors(HANG, direction), weight)
					end
					-- still short of the body? Everything drives forward the rest of the way.
					local drive = 0
					local base = limb.Chain[1]
					if gap > 0 and base then
						drive = math.min(gap, MAX_DRIVE) * weight
						local flat = Vector3.new(along.X, 0, along.Z)
						if flat.Magnitude > 0.01 then
							base.Transform = CFrame.new((frameOf(rig) * upper(base)):VectorToObjectSpace(flat.Unit * drive)) * base.Transform
						end
					end
					if RunService:IsStudio() and Workspace:GetAttribute("FightAimLog") and t >= strike.T and not found.Logged then
						found.Logged = true
						print(("[FightAim] %s %s -> %s: %.2f studs from the body (drove %.2f, limb %.1f)"):format(rig.Model.Name, strike.Arm, tostring(found.Target), gap - drive, drive, limb.Length))
					end
				end
			end
		elseif t > strike.T + (strike.Hold or HOLD) + RELEASE then
			rig.Found[index] = nil
		end
	end
end

-- HOLDING ON: while a body is in its hands (the server's Grip points at it), both hands are ON it,
-- wherever it's carried: the shoulder and elbow are solved so each palm lands on its side of the
-- held body, elbows down and out. `weight` 0..1 blends in from the clip's own arms. (`only`: just that arm, a tentacle's hold.)
local PALM = 0.92 -- how far down the limb the palm is (the length is measured to the claws' tips)
function FightAim.Grip(rig, held: Model, weight: number, only: string?)
	local heldRoot = held:FindFirstChild("HumanoidRootPart")
	if weight <= 0 or not heldRoot or not rig.Root then
		return
	end
	local right = frameOf(rig).RightVector
	-- the held body's half width across its holder, whichever way it's turned
	local size = heldRoot.Size
	local half = math.abs(heldRoot.CFrame.RightVector:Dot(right)) * size.X / 2 + math.abs(heldRoot.CFrame.LookVector:Dot(right)) * size.Z / 2
	for name, side in { Left = -1, Right = 1 } do
		local limb = (not only or only == name) and limbOf(rig, name)
		if limb and limb.Bend then
			local frame = frameOf(rig)
			for _, joint in limb.Chain do
				frame = frame * upper(joint) * joint.Transform * lower(joint):Inverse()
			end
			local pivot = frame * upper(limb.Joint)
			local point = heldRoot.Position + right * (side * half * 0.9) + Vector3.new(0, size.Y * 0.2, 0)
			local along = pivot:PointToObjectSpace(point)
			-- the two bones: shoulder to elbow, elbow to palm
			local a = (lower(limb.Joint):Inverse() * upper(limb.Bend)).Position.Magnitude
			local b = limb.Length * PALM - a
			if a > 0.05 and b > 0.05 and along.Magnitude > 0.05 then
				local far = math.clamp(along.Magnitude, math.abs(a - b) * 1.02 + 0.01, (a + b) * 0.995)
				local bend = math.acos(math.clamp((far * far - a * a - b * b) / (2 * a * b), -1, 1))
				-- where the palm is with the elbow bent that far and the upper arm hanging, and which way
				-- the elbow points off that line; turned onto the line to the hold, elbow down and out
				local palm = Vector3.new(0, -(a + b * math.cos(bend)), -b * math.sin(bend)).Unit
				local direction = along.Unit
				local elbow = Vector3.zAxis - palm * palm.Z
				local pole = pivot:VectorToObjectSpace(-Vector3.yAxis + right * side * 0.5)
				pole -= direction * pole:Dot(direction)
				if elbow.Magnitude > 1e-3 and pole.Magnitude > 1e-3 then
					elbow, pole = elbow.Unit, pole.Unit
					local rest = CFrame.fromMatrix(Vector3.zero, palm, elbow, palm:Cross(elbow))
					local want = CFrame.fromMatrix(Vector3.zero, direction, pole, direction:Cross(pole))
					limb.Joint.Transform = limb.Joint.Transform:Lerp(want * rest:Inverse(), weight)
					limb.Bend.Transform = limb.Bend.Transform:Lerp(CFrame.Angles(bend, 0, 0), weight)
				end
			end
		end
	end
end

-- KEEPING OUT OF THE FLOOR. Bodies are built from any parts: a long hammer arm on short legs, or a
-- clip that stoops low, puts the hand through the ground (measured: up to 1.7 studs). A forearm that
-- would go through folds up at the elbow by just as much as clears it, so a blow at the ground lands ON it.
local SINK = 0.12 -- how far it may press in
local FOLD_MAX = math.rad(110)
-- radians a second: into the floor with the arm's own swing (at 22 a slammed hammer was 1.2 studs through
-- it for a frame), out of it easily
local FOLD_IN, FOLD_OUT = 60, 14
-- the outermost points of everything a joint carries (their real shape: Outline), in the frame of the part it hangs from
local function tips(rig, joint)
	local start = childPart(joint)
	if not start then
		return {}
	end
	local others = {}
	for _, joint in rig.Motors do
		-- (what trails from it, a tentacle's coils, is part of it: Chains)
		others[joint] = joint.Name:sub(1, 6) ~= "Chain_" or nil
	end
	local links = {}
	for _, d in rig.Model:GetDescendants() do
		if (d:IsA("JointInstance") or d:IsA("WeldConstraint")) and not others[d] and d.Part0 and d.Part1 then
			links[d.Part0] = links[d.Part0] or {}
			links[d.Part1] = links[d.Part1] or {}
			table.insert(links[d.Part0], d.Part1)
			table.insert(links[d.Part1], d.Part0)
		end
	end
	local out, seen, stack = {}, { [start] = true }, { start }
	while #stack > 0 do
		local part = table.remove(stack)
		if part.Transparency < 1 then
			local at = start.CFrame:ToObjectSpace(part.CFrame)
			for _, p in Outline.Of(rig.Model, part) do
				table.insert(out, at * p)
			end
		end
		for _, other in links[part] or {} do
			if not seen[other] then
				seen[other] = true
				table.insert(stack, other)
			end
		end
	end
	return Outline.Prune(out)
end

-- where a limb's elbow is now (or in `pose`: a joint's turn there), and the corners of all it carries
local function elbowOf(rig, limb, pose): CFrame
	limb.Tips = limb.Tips or tips(rig, limb.Bend)
	local frame = frameOf(rig)
	for _, joint in limb.Chain do
		frame = frame * upper(joint) * (pose and pose(joint) or joint.Transform) * lower(joint):Inverse()
	end
	local joint = limb.Joint
	return frame * upper(joint) * (pose and pose(joint) or joint.Transform) * lower(joint):Inverse() * upper(limb.Bend)
end

-- the lowest point of what the blow lands with, now or in `pose`, and the joint that carries the body
local function lowOf(rig, blow, pose): (number, any)
	local low, base = math.huge, nil
	for _, name in { "Left", "Right" } do
		local limb = blow[name] and limbOf(rig, name)
		if limb and limb.Bend then
			local at = elbowOf(rig, limb, pose) * (pose and pose(limb.Bend) or limb.Bend.Transform) * lower(limb.Bend):Inverse()
			for _, tip in limb.Tips do
				low = math.min(low, (at * tip).Y)
			end
			base = limb.Chain[1]
		end
	end
	return low, base
end

-- A BODY SLAMS THE GROUND (a clip's Ground list): it drops until the fist is on the floor, rides the blow
-- there, and comes back up: a floating one whole, one on legs by folding them (called before the gait aims
-- them at their feet). `floorY` is the floor under it; `most`, how far it can go; `poseAt(joint, t)`, the clip.
-- (How far is measured on the clip's own hit frame: measured on the arm as it swings down, a hound whose
-- fist reaches the floor by itself went 1.2 studs through it.)
-- (Short arms on short legs don't reach the floor however far it squats: a jelly's shoulders are still 4.2 up then. It bends
-- forward at the hips for the rest, as anything would: LEAN at most.)
local LAND_LEAD, LAND_HOLD, LAND_RISE = 0.2, 0.18, 0.45
local LEAN, LEAN_BOW, LEAN_ARM = 0.7, 0.2, 0.94 -- (radians, on two legs and on four; how much of the arm's length it counts on)
local DIP, DIP_BOW = 0.26, 0.15 -- (radians: how far that shoulder dips, and it bows further, for the last of it)
-- is that hand on its way into the floor, on it, or coming up from it?
local function slamming(def, name: string, t: number): boolean
	for _, blow in def.Ground do
		if blow[name] and t >= blow.T - LAND_LEAD and t < blow.T + LAND_HOLD + LAND_RISE then
			return true
		end
	end
	return false
end

-- how far a body has to bend at the hips, in its pose at the hit and `drop` lower, for its fists to reach the floor
local function leanFor(rig, blow, pose, drop: number, floorY: number): number
	local legs, most = rig.Motors.Joint_Legs, 0
	if not legs then
		return 0
	end
	-- (four legs only bow: further, and the back feet come off the floor)
	local far = rig.Model:GetAttribute("Archetype") == "Quadruped" and LEAN_BOW or LEAN
	local look = rig.Root.CFrame.LookVector
	for _, name in { "Left", "Right" } do
		local limb = blow[name] and limbOf(rig, name)
		if not limb or not limb.Bend then
			continue
		end
		local core = limb.Chain[1]
		local hip = frameOf(rig) * upper(core) * pose(core) * lower(core):Inverse() * upper(legs)
		local shoulder = frameOf(rig)
		for _, joint in limb.Chain do
			shoulder = shoulder * upper(joint) * pose(joint) * lower(joint):Inverse()
		end
		shoulder = shoulder * upper(limb.Joint)
		if not limb.Longest then -- (the whole arm, held straight)
			limb.Tips = limb.Tips or tips(rig, limb.Bend)
			local out, far = lower(limb.Joint):Inverse() * upper(limb.Bend) * lower(limb.Bend):Inverse(), 0
			for _, tip in limb.Tips do
				far = math.max(far, (out * tip).Magnitude)
			end
			limb.Longest = far
		end
		local v = shoulder.Position - hip.Position
		local up, ahead = v.Y, v:Dot(look)
		local need = shoulder.Position.Y - drop - (floorY - SINK) - limb.Longest * LEAN_ARM
		local angle = 0
		while need > 0 and angle < far and up - (up * math.cos(angle) - ahead * math.sin(angle)) < need do
			angle += 0.02
		end
		most = math.max(most, angle)
	end
	return most
end
function FightAim.Land(def, t: number, rig, floorY: number, most: number, floats: boolean, poseAt): (number, boolean)
	if not rig.Root then
		return 0, false
	end
	-- (blows one on another: the deepest of them, not one drop on top of the last. Live, a hound's front went 0.3 through its room)
	local drop, base, lean, roll = 0, nil, 0, 0
	local landings = rig.Landing
	if not landings or landings.Def ~= def or t < landings.T then
		landings = { Def = def, T = t }
		rig.Landing = landings
	end
	landings.T = t
	for index, blow in def.Ground do
		local from, after = t - (blow.T - LAND_LEAD), t - (blow.T + LAND_HOLD)
		if from <= 0 or after >= LAND_RISE then
			continue
		end
		local k = after > 0 and 1 - after / LAND_RISE or math.min(from / LAND_LEAD, 1)
		-- (falling: slow, then fast into it; rising: eased at both ends)
		local weight = after > 0 and k * k * (3 - 2 * k) or k * k
		local low, carrier = lowOf(rig, blow, nil)
		local landing = landings[index]
		if not landing then
			local hit = lowOf(rig, blow, function(joint)
				return poseAt(joint, blow.T)
			end)
			landing = { Far = hit - floorY + SINK }
			landing.Lean = floats and 0 or leanFor(rig, blow, function(joint)
				return poseAt(joint, blow.T)
			end, math.clamp(landing.Far, 0, most), floorY)
			landings[index] = landing
		end
		-- (and never on through it: following through, or coming up again)
		landing.Far = math.min(landing.Far, after > -LAND_HOLD and math.max(low - floorY + SINK, 0) or landing.Far)
		if carrier then
			base, drop = carrier, math.max(drop, math.min(landing.Far, most) * weight)
			-- (and still short of it with the arm right out, Reach: the shoulder it strikes with comes down, then more of a bow)
			if after <= 0 and t >= blow.T and not floats then
				landing.More = math.min((landing.More or 0) + 0.4 * (rig.Short or 0), DIP + DIP_BOW)
			end
			local one = blow.Left ~= blow.Right
			local dip = one and math.min(landing.More or 0, DIP) or 0
			-- (an enemy in that hand: it is what meets the floor. For the rest of the blow too, or it would dive after it as it lets go)
			landing.Held = landing.Held or rig.Gripping
			if landing.Held then
				continue
			end
			lean = math.max(lean, (landing.Lean + math.min((landing.More or 0) - dip, DIP_BOW)) * weight)
			roll = math.abs(dip * weight) > math.abs(roll) and (blow.Right and 1 or -1) * dip * weight or roll
		end
	end
	local legs = rig.Motors.Joint_Legs
	rig.Short = nil
	if base and roll ~= 0 and legs then
		local socket = frameOf(rig) * upper(base)
		local hip = (socket * base.Transform * lower(base):Inverse() * upper(legs)).Position
		local bend = CFrame.new(hip) * CFrame.fromAxisAngle(rig.Root.CFrame.LookVector, roll) * CFrame.new(-hip)
		base.Transform = socket:Inverse() * bend * socket * base.Transform
	end
	if base and lean > 0 and legs then
		local socket = frameOf(rig) * upper(base)
		local core = socket * base.Transform * lower(base):Inverse()
		local at = core * upper(legs)
		-- (its foremost hips stay where they are: six legs' front knees went 0.2 in under a body bent about its middle)
		local hip, ahead = at.Position, -math.huge
		for name, joint in rig.Motors do
			if name:sub(1, 9) == "Sub_Legs_" then
				local p = (at * legs.Transform * lower(legs):Inverse() * upper(joint)).Position
				if p:Dot(rig.Root.CFrame.LookVector) > ahead then
					hip, ahead = p, p:Dot(rig.Root.CFrame.LookVector)
				end
			end
		end
		local bend = CFrame.new(hip) * CFrame.fromAxisAngle(rig.Root.CFrame.RightVector, -lean) * CFrame.new(-hip)
		base.Transform = socket:Inverse() * bend * socket * base.Transform
	end
	if base and drop > 0 then
		base.Transform = CFrame.new((frameOf(rig) * upper(base)):VectorToObjectSpace(Vector3.new(0, -drop, 0))) * base.Transform
		-- what it floats on (a flame) is squashed up under it, not pushed through the floor
		if floats and legs and childPart(legs) then
			rig.LegTips = rig.LegTips or tips(rig, legs)
			local socket = frameOf(rig) * upper(base) * base.Transform * lower(base):Inverse() * upper(legs)
			local at, under = socket * legs.Transform * lower(legs):Inverse(), math.huge
			for _, tip in rig.LegTips do
				under = math.min(under, (at * tip).Y)
			end
			if under < floorY + 0.1 then
				legs.Transform = CFrame.new(socket:VectorToObjectSpace(Vector3.new(0, floorY + 0.1 - under, 0))) * legs.Transform
			end
		end
	end
	return base and drop or 0, lean > 0 or roll ~= 0 -- (how far it came down; whether it bent for it)
end

-- everything that moves with `joint`: each joint from it outward (an elbow, a wrist with a blade on it), in
-- order, with what it hangs from and the corners it carries
local function outward(rig, joint)
	local list, i = { { Joint = joint, Tips = tips(rig, joint) } }, 1
	while i <= #list and #list < 8 do
		local start = childPart(list[i].Joint)
		for _, other in rig.Motors do
			local from = other ~= joint and other.Name:sub(1, 6) ~= "Chain_" and parentPart(other)
			if from and from == start then
				table.insert(list, { Joint = other, On = i, Tips = tips(rig, other) })
			end
		end
		i += 1
	end
	return list
end

-- What `joint` carries (`links`: outward) would be under the floor: it is swung up about `socket` till it lies along
-- it, no further than that takes, and let go again at REST_RATE. `limb[slot]` keeps how far it is up. Returns how deep it still is.
local REST_MOST, REST_RATE = math.rad(150), 14 -- (radians a second)
local function lift(rig, limb, slot: string, name: string, joint, socket: CFrame, links, floorY: number, dt: number, fresh: boolean, level: boolean?): number
	-- (nowhere near the floor: most of the time)
	if not links.Reach then
		links.Reach = 0
		for _, link in ipairs(links) do
			local far = 0
			for _, tip in type(link) == "table" and link.Tips or {} do
				far = math.max(far, (lower(link.Joint):Inverse() * tip).Magnitude, (upper(link.Joint).Position).Magnitude)
			end
			links.Reach += far
		end
	end
	if socket.Position.Y - links.Reach > floorY and not (limb[slot] and limb[slot] > 0) then
		return 0
	end
	-- where every corner of it is now, from the shoulder
	local frames, points, sum = {}, {}, Vector3.zero
	for i, link in ipairs(links) do
		local j = link.Joint
		frames[i] = (link.On and frames[link.On] * upper(j) or socket) * j.Transform * lower(j):Inverse()
		for _, tip in link.Tips do
			local v = frames[i] * tip - socket.Position
			sum += v
			-- (`level`: its free length is what counts. The thick root of it can be in the floor with the body, and to get that
			-- clear the Abyssal Maw's tentacles stood straight up)
			if not level or i > 2 then
				table.insert(points, v)
			end
		end
	end
	if #points == 0 then
		return 0
	end
	local flat = Vector3.new(sum.X, 0, sum.Z) / #points
	if flat.Magnitude < 0.3 then
		local out = socket.RightVector * (name == "Right" and 1 or -1)
		flat = Vector3.new(out.X, 0, out.Z)
	end
	local axis = flat.Magnitude > 0.05 and flat.Unit:Cross(Vector3.yAxis) or frameOf(rig).RightVector
	local floor = floorY - SINK - socket.Position.Y
	if level then
		-- (hung from a shoulder that is down at the floor itself it lies level with it, no higher)
		floor = math.min(floor, -0.05 * links.Reach)
	end
	local function lowest(angle: number): number
		local turn, low = CFrame.fromAxisAngle(axis, angle), math.huge
		for _, v in points do
			low = math.min(low, (turn * v).Y)
		end
		return low
	end
	local want = 0
	if lowest(0) < floor then
		local bestLow, step = -math.huge, REST_MOST / 15
		for i = 1, 15 do
			local low = lowest(i * step)
			if low > bestLow + 1e-3 then
				want, bestLow = i * step, low
			end
			if low >= floor then
				local under, over = (i - 1) * step, i * step
				for _ = 1, 5 do
					local mid = (under + over) / 2
					if lowest(mid) >= floor then over = mid else under = mid end
				end
				want = over
				break
			end
		end
	end
	local rest = fresh and want or limb[slot] or want
	rest = want > rest and want or math.max(want, rest - REST_RATE * dt)
	limb[slot] = rest
	if rest > 1e-3 then
		joint.Transform = CFrame.fromAxisAngle(socket:VectorToObjectSpace(axis), rest) * joint.Transform
	end
	return math.max(floor - lowest(rest), 0)
end

-- where a joint of a limb hangs from now
local function socketOf(rig, limb, to): CFrame
	local frame = frameOf(rig)
	for _, joint in limb.Chain do
		frame = frame * upper(joint) * joint.Transform * lower(joint):Inverse()
	end
	for _, joint in { limb.Joint, limb.Bend, limb.Wrist } do
		if joint == to then
			break
		end
		frame = frame * upper(joint) * joint.Transform * lower(joint):Inverse()
	end
	return frame * upper(to)
end

-- NO HAND GOES THROUGH THE FLOOR: the elbow folds for the arm, and then the wrist turns up what is held in it (a
-- blade: until this counted it, an overhead cut left the Mirror Warden's a stud in the ground). An arm that is all
-- joints, a tentacle of the Abyssal Maw's, lies along the floor instead. `planted` ("Left" | "Right"): this clip means that
-- hand to be down there, a blade stuck in the floor holding its owner up.
-- `def`, `t`: a clip that slams the ground, and where it is in it. The arm it does that with is Reach's.
function FightAim.Clear(rig, floorY: number, dt: number, planted: string?, def, t: number?)
	if not rig.Root then
		return
	end
	for _, name in { "Left", "Right" } do
		local limb = limbOf(rig, name)
		if not limb then
			continue
		end
		if not limb.Bend then
			limb.Outward = limb.Outward or outward(rig, limb.Joint)
			if #limb.Outward > 2 then
				lift(rig, limb, "Rest", name, limb.Joint, socketOf(rig, limb, limb.Joint), limb.Outward, floorY, dt, false, true)
			end
			continue
		end
		local frame = elbowOf(rig, limb)
		local bend, inner = limb.Bend.Transform, lower(limb.Bend):Inverse()
		local fold = limb.Fold or 0
		local want = 0
		if not (def and slamming(def, name, t :: number)) and (frame.Position.Y - limb.Length < floorY or fold > 0) then
			local function lowest(angle: number): number
				local at, low = frame * CFrame.Angles(angle, 0, 0) * bend * inner, math.huge
				for _, tip in limb.Tips do
					low = math.min(low, (at * tip).Y)
				end
				return low
			end
			local floor = floorY - SINK
			if lowest(0) < floor then
				-- the first fold that clears it, else the one that comes nearest to
				local best, bestLow, step = 0, -math.huge, FOLD_MAX / 10
				for i = 1, 10 do
					local low = lowest(i * step)
					if low > bestLow then
						best, bestLow = i * step, low
					end
					if low >= floor then
						local under, over = (i - 1) * step, i * step
						for _ = 1, 5 do
							local mid = (under + over) / 2
							if lowest(mid) >= floor then
								over = mid
							else
								under = mid
							end
						end
						best = over
						break
					end
				end
				want = best
			end
		end
		fold += math.clamp(want - fold, -FOLD_OUT * dt, FOLD_IN * dt)
		limb.Fold = fold
		if fold > 1e-3 then
			limb.Bend.Transform = CFrame.Angles(fold, 0, 0) * bend
		end
		if limb.Wrist and planted ~= name then
			limb.Held = limb.Held or outward(rig, limb.Wrist)
			lift(rig, limb, "Tipped", name, limb.Wrist, socketOf(rig, limb, limb.Wrist), limb.Held, floorY, dt, false)
		end
	end
end

-- A BLOW INTO THE FLOOR ENDS ON IT, whoever's arm it is. Too short for it, where the legs can fold no further (Gait.Room): the
-- elbow straightens, the arm swings down from the shoulder, and what those can't make up the shoulder gives. Too long for it (a
-- low hound with a hammer): it stops on the floor by the shoulder, further out in front. Only for the last bit: a clip that has
-- its fist up in the air again is left alone. (Live, a jelly's fist stopped a whole stud up: its short fat legs are folded right
-- up by then. The hound's elbow had to fold right up in a frame or two, and was late: 0.9 in. Called after Clear: it has the last word.)
local REACH_FAR, REACH_LET, REACH_TURN, REACH_GIVE, REACH_RATE = 2.6, 3.4, 1.3, 0.35, 15
local REACH_LIFT, REACH_BACK = 1.35, 6 -- how far up the floor may push it, and how fast it comes down from there
function FightAim.Reach(def, t: number, rig, floorY: number, dt: number)
	if not rig.Root then
		return
	end
	for _, name in { "Left", "Right" } do
		local limb = limbOf(rig, name)
		if not limb or not limb.Bend then
			continue
		end
		local weight, near = 0, slamming(def, name, t)
		for _, blow in def.Ground do
			local after = t - (blow.T + LAND_HOLD)
			if blow[name] and t >= blow.T - 0.08 and after < LAND_RISE then
				local k = 1 - math.max(after, 0) / LAND_RISE
				weight = math.max(weight, k * k * (3 - 2 * k)) -- (let go of as the body comes back up)
			end
		end
		local reach, give, straight = limb.Reached or 0, limb.Dropped or 0, limb.Straight or 0
		if not near and math.abs(reach) <= 1e-3 and math.abs(give) <= 1e-3 and straight <= 1e-3 then
			limb.Reached, limb.Dropped, limb.Straight = 0, 0, 0
			continue
		end
		limb.Tips = limb.Tips or tips(rig, limb.Bend)
		local socket = socketOf(rig, limb, limb.Joint)
		local elbow, bent, inner = elbowOf(rig, limb), limb.Bend.Transform, lower(limb.Bend):Inverse()
		local points, axis
		local floor = floorY - SINK - socket.Position.Y
		-- the arm with its elbow straightened by `share`; its lowest point
		local function pose(share: number): number
			local at = elbow * bent:Lerp(CFrame.identity, share) * inner
			local low, out = math.huge, Vector3.zero
			points = {}
			for i, tip in limb.Tips do
				points[i] = at * tip - socket.Position
				if points[i].Y < low then
					low, out = points[i].Y, points[i]
				end
			end
			local away = Vector3.new(out.X, 0, out.Z)
			if low < floor then
				-- (up off the floor it goes forward: which way an arm that hangs straight down leans is chance. Live, one of a pair
				-- went inward and got nowhere, half a stud in)
				local ahead = rig.Root.CFrame.LookVector
				away += Vector3.new(ahead.X, 0, ahead.Z).Unit
			end
			axis = away.Magnitude > 0.2 and Vector3.yAxis:Cross(away.Unit) or limb.ReachAxis or socket.RightVector
			return low
		end
		local function lowest(angle: number): number
			local turn, least = CFrame.fromAxisAngle(axis, angle), math.huge
			for _, p in points do
				least = math.min(least, (turn * p).Y)
			end
			return least
		end
		-- the least turn that puts it on the floor (down: over 0; up off it: under 0), and how low that gets it
		local function solve(low: number): (number, number)
			local up = low < floor
			local most, best = 0, low
			local last = up and -REACH_LIFT or REACH_TURN
			for i = 1, 9 do
				local least = lowest(last * i / 9)
				if up and least >= floor or not up and least <= floor then
					local short, past = last * (i - 1) / 9, last * i / 9
					for _ = 1, 5 do
						local mid = (short + past) / 2
						if (lowest(mid) < floor) == up then
							short = mid
						else
							past = mid
						end
					end
					return up and past or short, floor
				elseif not up and least >= best then
					break -- (past straight under the shoulder it would only come up again)
				elseif up == (least > best) then
					most, best = last * i / 9, least
				end
			end
			return most, best
		end
		local low = pose(0)
		local share = weight * math.clamp((REACH_LET - (low - floor)) / (REACH_LET - REACH_FAR), 0, 1)
		local want = 0
		if share > 0 and low > floor then
			local least = math.huge
			for i = 0, 4 do
				local _, best = solve(pose(i / 4))
				if best < least - 0.02 then
					want, least = i / 4, best
				end
				if best <= floor then
					break
				end
			end
		end
		straight += math.clamp(want * share - straight, -REACH_RATE * 0.35 * dt, REACH_RATE * dt)
		low = pose(straight)
		limb.ReachAxis = axis
		local most, best = solve(low)
		-- (eased, so that it neither snaps to the floor nor off it; and never on through it)
		local goal = most > 0 and most * share or most
		reach += math.clamp(goal - reach, -REACH_RATE * 0.35 * dt, (reach < 0 and REACH_BACK or REACH_RATE) * dt)
		reach = math.min(reach, most)
		give += math.clamp(math.clamp(best - floor, 0, REACH_GIVE) * share - give, -REACH_RATE * 0.35 * dt, REACH_RATE * dt)
		give = math.min(math.max(give, 0), lowest(reach) - floor) -- (or up, if it can't be turned out of it)
		limb.Reached, limb.Dropped, limb.Straight = reach, give, straight
		if weight > 0.99 and goal - reach < 0.05 then
			rig.Short = math.max(rig.Short or 0, lowest(reach) - give - floor - 0.03) -- (Land, next frame)
		end
		if straight > 1e-3 then
			limb.Bend.Transform = bent:Lerp(CFrame.identity, straight)
		end
		if math.abs(reach) > 1e-3 or math.abs(give) > 1e-3 then
			limb.Joint.Transform = CFrame.new(socket:VectorToObjectSpace(Vector3.new(0, -give, 0))) * CFrame.fromAxisAngle(socket:VectorToObjectSpace(axis), reach) * limb.Joint.Transform
		end
	end
end

-- What drags behind it lies along the floor too: a tail, the Mirror Warden's length of glass; and (`face`) the head of
-- something lying on its chin, its open jaws.
function FightAim.Trail(rig, floorY: number, dt: number, face: boolean?)
	if not rig.Root then
		return
	end
	for _, name in { "Tail", "Trunk", face and "Face" or nil } do
		local limb = limbOf(rig, name)
		if limb then
			limb.Outward = limb.Outward or outward(rig, limb.Joint)
			lift(rig, limb, "Rest", name, limb.Joint, socketOf(rig, limb, limb.Joint), limb.Outward, floorY, dt, false)
		end
	end
end

-- And the tail as it is really bent (Chains lays its whip on last of all): a tip flicked through the floor is swung up from the
-- root of the tail by as much. Live, a scorpion tail went 0.3 to 0.45 in as its hound reared back.
function FightAim.TrailTip(rig, floorY: number)
	local limb = rig.Root and limbOf(rig, "Tail")
	local first = limb and limb.Joint
	if not first or not childPart(first) then
		return
	end
	if not rig.TailPieces then
		local pieces, joints = {}, { [childPart(first)] = {} }
		-- (each length of it, by the joints from the first one down)
		for _ = 1, 8 do
			for name, joint in rig.Motors do
				local child = childPart(joint)
				local above = joints[parentPart(joint)]
				if name:sub(1, 11) == "Chain_Tail_" and child and above and not joints[child] then
					local path = table.clone(above)
					table.insert(path, joint)
					joints[child] = path
				end
			end
		end
		for _, d in rig.Model:GetDescendants() do
			if (d:IsA("Weld") or d:IsA("WeldConstraint")) and d.Part0 and d.Part1 then
				local block = joints[d.Part0] and d.Part0 or joints[d.Part1] and d.Part1
				local piece = block and (block == d.Part0 and d.Part1 or d.Part0)
				if piece and piece.Transparency < 1 then
					table.insert(pieces, { Path = joints[block], At = block.CFrame:ToObjectSpace(piece.CFrame), Far = piece.Size.Magnitude / 2, Points = Outline.Of(rig.Model, piece) })
				end
			end
		end
		rig.TailPieces = pieces
	end
	local socket = socketOf(rig, limb, first)
	for _ = 1, 2 do -- (the second for what a big swing leaves)
		local root = socket * first.Transform * lower(first):Inverse()
		local deep, out = 0, Vector3.zero
		for _, piece in rig.TailPieces do
			local at = root
			for _, joint in piece.Path do
				at = at * upper(joint) * joint.Transform * lower(joint):Inverse()
			end
			at = at * piece.At
			if at.Position.Y - piece.Far < floorY - SINK - deep then
				for _, p in piece.Points do
					local point = at * p
					if floorY - SINK - point.Y > deep then
						deep, out = floorY - SINK - point.Y, point - socket.Position
					end
				end
			end
		end
		local away = Vector3.new(out.X, 0, out.Z)
		if deep <= 0.01 or away.Magnitude <= 0.3 then
			break
		end
		local axis = away.Unit:Cross(Vector3.yAxis)
		first.Transform = CFrame.fromAxisAngle(socket:VectorToObjectSpace(axis), math.min(deep / away.Magnitude, 0.6)) * first.Transform
	end
end

-- GETTING UP: what it lies on is ON the floor, not in it, whichever side that is. The clips turn the body and
-- are made for one build: live, the Scrap Titan came up off its side with a whole arm (8 studs) under the
-- floor, the Storm Beast off its back with its chest 2.5 under. Returns how far the body must come up.
function FightAim.Prop(rig, floorY: number): number
	local core = rig.Motors.Joint_Core
	local block = core and childPart(core)
	if not block or not rig.Root then
		return 0
	end
	if not rig.Trunk then
		-- (the pieces that make its bulk: not every spike and bolt on it)
		local most, pieces = 0, {}
		local moved = {}
		for _, joint in rig.Motors do
			if joint ~= core and childPart(joint) then
				moved[childPart(joint)] = true
			end
		end
		for _, d in rig.Model:GetDescendants() do
			if (d:IsA("Weld") or d:IsA("WeldConstraint")) and d.Part0 and d.Part1 then
				local piece = d.Part0 == block and d.Part1 or d.Part1 == block and d.Part0
				if piece and not moved[piece] and piece.Transparency < 1 then
					local volume = piece.Size.X * piece.Size.Y * piece.Size.Z
					most = math.max(most, volume)
					table.insert(pieces, { At = block.CFrame:ToObjectSpace(piece.CFrame), Points = Outline.Of(rig.Model, piece), Volume = volume })
				end
			end
		end
		if block.Transparency < 1 then
			most = math.max(most, block.Size.X * block.Size.Y * block.Size.Z)
			table.insert(pieces, { At = CFrame.identity, Points = Outline.Of(rig.Model, block), Volume = block.Size.X * block.Size.Y * block.Size.Z })
		end
		rig.Trunk = {}
		for _, piece in pieces do
			if piece.Volume >= most * 0.04 then
				table.insert(rig.Trunk, piece)
			end
		end
	end
	local at = frameOf(rig) * upper(core) * core.Transform * lower(core):Inverse()
	local low = math.huge
	for _, piece in rig.Trunk do
		-- (its real outline: by the box's corners a belly was held up off the floor, and rounded, a crate rolled its corners 0.9 through it)
		local c = at * piece.At
		local a, b, d, y = c.RightVector.Y, c.UpVector.Y, -c.LookVector.Y, math.huge
		for _, p in piece.Points do
			y = math.min(y, a * p.X + b * p.Y + d * p.Z)
		end
		low = math.min(low, c.Position.Y + y)
	end
	return low < math.huge and math.max(floorY - SINK - low, 0) or 0
end

-- and an arm (or a tail) that would be under the floor lies along it: swung up from the shoulder. Returns how far an arm is
-- in it all the same: one it lies on, that much thicker than its shoulder is high. The body comes up by it, and lies ON the arm.
-- (Live, a hammer was 0.33 in as its owner rolled off its side.)
function FightAim.Rest(rig, floorY: number, dt: number, fresh: boolean): number
	local under = 0
	if not rig.Root then
		return under
	end
	for _, name in { "Left", "Right", "Tail", "Trunk" } do
		local limb = limbOf(rig, name)
		if limb then
			limb.Outward = limb.Outward or outward(rig, limb.Joint)
			local deep = lift(rig, limb, "Rest", name, limb.Joint, socketOf(rig, limb, limb.Joint), limb.Outward, floorY, dt, fresh)
			under = (name == "Left" or name == "Right") and math.max(under, deep) or under
		end
	end
	return under
end

return FightAim
