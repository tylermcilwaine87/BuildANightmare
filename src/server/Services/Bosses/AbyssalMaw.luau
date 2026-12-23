--[[
	AbyssalMaw  (ModuleScript)
	Location: ServerScriptService/Server/Services/Bosses/AbyssalMaw

	BOSS 4: THE ABYSSAL MAW. A colossal worm-like maw rising out of the ground: rings of
	teeth, glowing eyes, two great tentacles. Its theme is BURROWING and DEVOURING: it
	travels underground and erupts under its prey.

	Every attack is telegraphed and leaves a recovery window.
	  Burrow & Erupt    sinks out of reach, red circle under a target,   30 dmg, HEAVY
	                    then bursts up there
	  Tentacle Slam     long red lines toward up to 3 targets             20 dmg
	  Abyssal Inhale    blue ring pulls everyone in, then a bite          32 dmg, HEAVY
	  Ink Spit          globs land around targets                         12 dmg + WEAKEN
	  Abyss Pools       (after the abyss opens) dark pools that keep      6 dmg / pulse
	                    hurting anyone standing in them
	  THE ABYSS OPENS at 50% HP (60% on Nightmare). No healing.

	ctx API (provided by BossService): see BossService "Context" section.
]]

local AbyssalMaw = {}

local RGB = Color3.fromRGB
local Mat = Enum.Material
local V = Vector3.new
local GLOW = RGB(90, 255, 200)
local OPEN = RGB(255, 60, 90)

AbyssalMaw.PreferredRange = 14

------------------------------------------------------------------------------------------
-- Model
------------------------------------------------------------------------------------------
local function helper(model, name, cframe)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = V(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = cframe
	p.Parent = model
	return p
end

local function motor(name, part0, part1, jointWorld)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = part0.CFrame:ToObjectSpace(jointWorld)
	m.C1 = part1.CFrame:ToObjectSpace(jointWorld)
	m.Parent = part0
end

local function piece(model, attachTo, name, size, cframe, color, material, shape)
	local p = Instance.new(shape == "Wedge" and "WedgePart" or "Part")
	p.Name = name
	if shape and shape ~= "Wedge" then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Mat.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	local w = Instance.new("Weld")
	w.Part0 = attachTo
	w.Part1 = p
	w.C0 = attachTo.CFrame:ToObjectSpace(cframe)
	w.Parent = p
	return p
end

-- groundCF: a CFrame on the arena floor facing the way the boss should face.
-- Returns model, hipHeight. Its lower body sinks into the floor (it lives below).
function AbyssalMaw.BuildModel(groundCF: CFrame, hitboxSize: Vector3)
	local hipHeight = 0.5
	local rootCF = groundCF * CFrame.new(0, hipHeight + hitboxSize.Y / 2, 0)

	local model = Instance.new("Model")
	model.Name = "AbyssalMaw"
	model:SetAttribute("Archetype", "Floating") -- slow sway
	model:SetAttribute("Rooted", true) -- (it goes down into the floor: never thrown off its feet as a ragdoll)
	model:SetAttribute("OwnDeath", true) -- (BossService stands the body for its Death clip)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = hitboxSize
	root.CFrame = rootCF
	root.Transparency = 1
	root.CanCollide = true
	root.CustomPhysicalProperties = PhysicalProperties.new(6, 0.3, 0)
	root.Parent = model
	model.PrimaryPart = root

	local hide, plate, gum, tooth = RGB(40, 46, 52), RGB(62, 74, 70), RGB(120, 40, 60), RGB(230, 225, 205)
	local core = helper(model, "Core_Root", rootCF)
	motor("Joint_Core", root, core, rootCF)
	local function at(x, y, z)
		return rootCF * CFrame.new(x, y, z)
	end

	-- THE BODY: a spine of three joints rising out of the floor (Sub_Body_1 at the floor, then 2 and 3), so
	-- it bends like a worm instead of tipping like a post. What is under the floor stays there, long enough
	-- that it can rear up without its end showing.
	local ROUND = CFrame.Angles(0, 0, math.rad(90))
	local function ring(parent, y, width, colour)
		piece(model, parent, "Segment", V(4, width, width), at(0, y, 0) * ROUND, colour, Mat.Slate, Enum.PartType.Cylinder)
		piece(model, parent, "SegmentRidge", V(0.6, width + 0.6, width + 0.6), at(0, y + 1.7, 0) * ROUND, GLOW, Mat.Neon, Enum.PartType.Cylinder)
	end
	ring(core, -18, 13, hide)
	ring(core, -14, 13, plate)
	ring(core, -10, 12.6, hide)
	local below = core
	for i, segment in { { -8, 12 }, { -4, 11.2 }, { 0, 10.6 } } do
		local y, width = segment[1], segment[2]
		local joint = helper(model, "Body_Root" .. i, at(0, y, 0))
		motor("Sub_Body_" .. i, below, joint, at(0, y, 0))
		-- (muscle in the bend, so it never opens up)
		piece(model, joint, "Muscle", V(width - 0.6, width - 0.6, width - 0.6), at(0, y, 0), gum, Mat.Slate, Enum.PartType.Ball)
		ring(joint, y + 2, width, i % 2 == 0 and hide or plate)
		below = joint
	end

	-- THE HEAD: a round maw facing forward, ringed with teeth.
	local neck = at(0, 5, 0)
	local head = helper(model, "Head_Root", neck)
	motor("Joint_Head", below, head, neck)
	piece(model, head, "Muscle", V(9.6, 9.6, 9.6), neck, gum, Mat.Slate, Enum.PartType.Ball)
	local mouth = neck * CFrame.new(0, 1.5, -1.2)
	piece(model, head, "Head", V(12, 11, 9), neck * CFrame.new(0, 1.5, 1), hide, Mat.Slate)
	piece(model, head, "Maw", V(1, 8.5, 8.5), mouth * CFrame.new(0, 0, -2.2) * CFrame.Angles(0, math.rad(90), 0), gum, Mat.SmoothPlastic, Enum.PartType.Cylinder)
	piece(model, head, "Throat", V(1.1, 5.4, 5.4), mouth * CFrame.new(0, 0, -2.3) * CFrame.Angles(0, math.rad(90), 0), RGB(10, 5, 12), Mat.SmoothPlastic, Enum.PartType.Cylinder)
	for i = 1, 12 do
		local angle = (i / 12) * math.pi * 2
		local radius = 3.3
		piece(model, head, "Tooth", V(0.6, 1.6, 0.6), mouth * CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, -2.9) * CFrame.Angles(0, 0, angle + math.rad(90)), tooth, Mat.SmoothPlastic, "Wedge")
	end
	-- THE JAWS: four of them round the maw, shut over it like a bud, opening like a flower (Sub_Petal_U /
	-- D / L / R: +X opens, 0 shut, about 115 wide open), teeth down the inside of each.
	for name, turn in { U = 0, L = 90, D = 180, R = 270 } do
		local hinge = mouth * CFrame.Angles(0, 0, math.rad(turn)) * CFrame.new(0, 4.3, -2.2)
		local jaw = helper(model, "Petal_" .. name, hinge)
		motor("Sub_Petal_" .. name, head, jaw, hinge)
		local shut = hinge * CFrame.Angles(math.rad(-46), 0, 0) -- (from its hinge toward the middle, and forward)
		piece(model, jaw, "Petal", V(5.8, 1, 3.2), shut * CFrame.new(0, 0.2, -1.6), hide, Mat.Slate)
		piece(model, jaw, "PetalTip", V(3.4, 0.8, 2.8), shut * CFrame.new(0, 0.1, -4.3), plate, Mat.Slate)
		piece(model, jaw, "PetalGum", V(4.6, 0.4, 4.6), shut * CFrame.new(0, -0.4, -2.5), gum, Mat.SmoothPlastic)
		for i = -1, 1 do
			piece(model, jaw, "Tooth", V(0.6, 1.5, 0.6), shut * CFrame.new(1.7 * i, -1.1, -2.4 - 1.4 * (1 - math.abs(i))) * CFrame.Angles(math.rad(180), 0, 0), tooth, Mat.SmoothPlastic, "Wedge")
		end
		piece(model, jaw, "Fang", V(0.7, 0.8, 2), shut * CFrame.new(0, -0.1, -6.2) * CFrame.Angles(math.rad(-24), 0, 0), tooth, Mat.SmoothPlastic)
	end
	-- Eyes: a cluster of glowing dots on a brow over the maw.
	piece(model, head, "Brow", V(10, 1.6, 3), neck * CFrame.new(0, 7.2, -1.6), plate, Mat.Slate)
	for _, offset in { V(-4, 7), V(4, 7), V(-2.1, 7.5), V(2.1, 7.5), V(0, 7.2) } do
		piece(model, head, "Eye", V(1.1, 1.1, 1.1), neck * CFrame.new(offset.X, offset.Y, -3.1), GLOW, Mat.Neon, Enum.PartType.Ball)
	end

	-- THE TENTACLES: six joints each (Joint_<side>Arm, then Sub_<side>Arm_2 to _6), eighteen studs of them,
	-- hung from the top of the body: they coil, whip and lie along the floor.
	for _, side in { -1, 1 } do
		local arm = side < 0 and "LeftArm" or "RightArm"
		local from = at(5.6 * side, 2, -1)
		local onto, thick = below, 2.7
		for i = 1, 6 do
			local joint = helper(model, arm .. "_Root" .. (i > 1 and i or ""), from)
			motor(i == 1 and "Joint_" .. arm or "Sub_" .. arm .. "_" .. i, onto, joint, from)
			piece(model, joint, "TentacleJoint", V(thick, thick, thick), from, i % 2 == 0 and hide or plate, Mat.Slate, Enum.PartType.Ball)
			piece(model, joint, i == 6 and "TentacleTip" or "Tentacle", V(3, thick * 0.92, thick * 0.92), from * CFrame.new(0, -1.5, 0) * ROUND, i == 6 and GLOW or (i % 2 == 0 and plate or hide), i == 6 and Mat.Neon or Mat.Slate, Enum.PartType.Cylinder)
			if i < 6 then
				piece(model, joint, "Sucker", V(0.9, 0.9, 0.9), from * CFrame.new(0, -1.5, thick * 0.42), GLOW, Mat.Neon, Enum.PartType.Ball)
			end
			onto, from, thick = joint, from * CFrame.new(0, -3, 0), thick - 0.32
		end
	end

	local light = Instance.new("PointLight")
	light.Name = "MawGlow"
	light.Color = GLOW
	light.Range = 26
	light.Brightness = 2
	light.Parent = root
	return model, hipHeight
end

------------------------------------------------------------------------------------------
-- Spawn / phases
------------------------------------------------------------------------------------------
local function recolourGlow(model: Model, color: Color3)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Mat.Neon then
			d.Color = color
		end
	end
	local light = model.PrimaryPart and model.PrimaryPart:FindFirstChild("MawGlow")
	if light then
		light.Color = color
	end
end

local MODE_COLOUR = { Hard = RGB(255, 140, 60), Nightmare = RGB(190, 90, 255) }

function AbyssalMaw.OnSpawn(ctx)
	local color = MODE_COLOUR[ctx.Encounter.Mode]
	if color then
		recolourGlow(ctx.Model, color)
	end
end

local Attacks = {}

function AbyssalMaw.OnPhase(ctx, phase: number)
	if phase ~= 2 then
		return
	end
	ctx:Stop()
	ctx:Banner("THE ABYSS OPENS!", "Dark pools spread across the floor...")
	ctx:Action("Roar", 0.3, 2)
	recolourGlow(ctx.Model, OPEN)
	if not ctx:Wait(1) then
		return
	end
	Attacks.AbyssPools.Run(ctx)
end

------------------------------------------------------------------------------------------
-- Attacks
------------------------------------------------------------------------------------------
-- Sinks out of reach, then bursts up under a target. Always comes back up, even if the
-- fight ends or it's staggered mid-burrow.
Attacks.BurrowErupt = {
	Weight = function(_, distance)
		return distance > 16 and 40 or 25
	end,
	Run = function(ctx, target)
		ctx:Action("Burrow", 0.3, 1)
		if not ctx:Wait(0.85) then -- (long enough to see it go under)
			return
		end
		local home = ctx:GroundPosition(ctx.Model)
		ctx.Root.Anchored = true
		ctx.Model:PivotTo(ctx.Root.CFrame - Vector3.new(0, 45, 0)) -- underground: can't be hit
		local function emerge(position: Vector3)
			ctx.Root.Anchored = false
			ctx:PlaceAt(position)
		end
		if not ctx:Wait(0.25) then
			emerge(home)
			return
		end
		local victim = ctx:PickTarget() or target
		local position = ctx:GroundPosition(victim)
		local windup = ctx:WindupTime(1.3)
		ctx:Circle(position, 10, windup)
		if not ctx:Wait(windup) then
			emerge(home)
			return
		end
		emerge(position)
		ctx:Action("Erupt", 0.05, 1.4)
		ctx:Impact(position, 10)
		ctx:DamageCircle(position, 10, 30, { Heavy = true, Knockback = 50 })
		ctx:Wait(1.5) -- recovery: the punish window
	end,
}

-- Long lines lashing toward up to three targets.
Attacks.TentacleSlam = {
	Weight = function()
		return 30
	end,
	Run = function(ctx)
		local targets = ctx:Targets()
		if #targets == 0 then
			return
		end
		local origin = ctx:GroundPosition(ctx.Model)
		local boxes = {}
		for i = 1, math.min(3, #targets) do
			local toward = ctx:GroundPosition(targets[i]) - origin
			local direction = toward.Magnitude > 0.1 and toward.Unit or ctx.Root.CFrame.LookVector
			local length = 32
			local middle = origin + direction * (length / 2 + 3)
			table.insert(boxes, { CFrame = CFrame.lookAt(middle, middle + direction), Size = Vector3.new(6, 1, length) })
		end
		local windup = ctx:WindupTime(1.1)
		for _, box in boxes do
			ctx:Box(box.CFrame, box.Size, windup)
		end
		ctx:Action("TentacleSlam", windup, windup + 0.8)
		if not ctx:Wait(windup) then
			return
		end
		ctx:DamageBoxes(boxes, 20, { Knockback = 25 })
		ctx:Wait(1.1)
	end,
}

-- Pulls everyone in, then bites.
Attacks.AbyssalInhale = {
	Weight = function(_, distance)
		return distance > 12 and 25 or 15
	end,
	Run = function(ctx)
		local windup = ctx:WindupTime(1.2)
		local center = ctx:GroundPosition(ctx.Model)
		ctx:Circle(center, 32, windup, "Pull")
		ctx:Circle(center, 9, windup + 0.7, "Hostile")
		ctx:Action("Inhale", windup, windup + 1.4)
		if not ctx:Wait(windup) then
			return
		end
		ctx:Pull(32, 55)
		if not ctx:Wait(0.7) then
			return
		end
		ctx:Impact(center, 9)
		ctx:DamageCircle(center, 9, 32, { Heavy = true, Knockback = 40 })
		ctx:Wait(1.2)
	end,
}

-- Ink globs land around targets and WEAKEN.
Attacks.InkSpit = {
	Weight = function()
		return 25
	end,
	Run = function(ctx)
		local targets = ctx:Targets()
		if #targets == 0 then
			return
		end
		local windup = ctx:WindupTime(1.0)
		local count = (ctx.Overdrive and 6 or 4) + (ctx.ModeConfig.BarrageBonus or 0)
		ctx:Action("InkSpit", windup, windup + 0.8)
		local mouth = ctx.Root.Position + Vector3.new(0, 8, 0)
		for i = 1, count do
			local victim = targets[ctx.Random:NextInteger(1, #targets)]
			local position = ctx:ClampToArena(ctx:GroundPosition(victim) + Vector3.new(ctx.Random:NextNumber(-7, 7), 0, ctx.Random:NextNumber(-7, 7)))
			local impactTime = windup + (i - 1) * 0.2
			ctx:Circle(position, 6, impactTime)
			task.delay(math.max(impactTime - 0.5, 0), function()
				if ctx:Alive() then
					ctx:Projectile(mouth, position, 0.5)
				end
			end)
			task.delay(impactTime, function()
				if ctx:Alive() then
					ctx:Impact(position, 6)
					ctx:DamageCircle(position, 6, 12, { Knockback = 10, Status = "Weaken" })
				end
			end)
		end
		ctx:Wait(windup + count * 0.2 + 0.8)
	end,
}

-- After the abyss opens: dark pools that keep hurting anyone standing in them.
Attacks.AbyssPools = {
	Weight = function(ctx)
		return ctx.Overdrive and 25 or 0
	end,
	Run = function(ctx)
		local targets = ctx:Targets()
		if #targets == 0 then
			return
		end
		local big = ctx.ModeConfig.BigPools == true
		local radius = big and 9 or 7
		local count = big and 5 or 3
		local points = {}
		for i = 1, count do
			local position
			if i <= #targets then
				position = ctx:GroundPosition(targets[i])
			else
				local angle = ctx.Random:NextNumber(0, math.pi * 2)
				position = ctx.Arena.Center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * ctx.Random:NextNumber(8, ctx.Arena.Radius - 8)
			end
			table.insert(points, ctx:ClampToArena(position))
		end
		local windup = ctx:WindupTime(1.0)
		local pulses, interval = 4, 0.75
		ctx:Action("AbyssPools", windup, windup + 0.6)
		for _, point in points do
			ctx:Circle(point, radius, windup + pulses * interval) -- stays up while it hurts
		end
		if not ctx:Wait(windup) then
			return
		end
		for _ = 1, pulses do
			for _, point in points do
				ctx:Impact(point, radius)
			end
			ctx:DamageCircles(points, radius, 6, { Ground = true }) -- (a hovering Nightmare floats over the pools)
			if not ctx:Wait(interval) then
				return
			end
		end
		ctx:Wait(0.5)
	end,
}

AbyssalMaw.Attacks = Attacks

------------------------------------------------------------------------------------------
-- SIGNATURE COMBOS (ctx:Combo; BossPoses.AbyssalMaw.<name>)
------------------------------------------------------------------------------------------
local function frontPoint(ctx, distance: number): Vector3
	local look = (ctx.Root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	return ctx:ClampToArena(ctx:GroundPosition(ctx.Model) + look * (ctx.Root.Size.Z / 2 + distance))
end
local function boxBeat(at: number, length: number, width: number, damage: number, opts)
	return {
		At = at,
		Telegraph = function(ctx, lead)
			local cf, size = ctx:FrontBox(length, width)
			ctx:Box(cf, size, lead)
			return { cf, size }
		end,
		Strike = function(ctx, box)
			ctx:DamageBox(box[1], box[2], damage, opts)
		end,
	}
end
local function biteBeat(at: number, warn: number?)
	return {
		At = at,
		Warn = warn,
		Telegraph = function(ctx, lead)
			local point = frontPoint(ctx, 6)
			ctx:Circle(point, 7, lead)
			return point
		end,
		Strike = function(ctx, point)
			ctx:Impact(point, 7)
			ctx:DamageCircle(point, 7, 22, { Heavy = true, Knockback = 30, Radial = point })
		end,
	}
end

-- ABYSSAL LASH: the right tentacle sweeps across, then the left, then both come down in a
-- long slam in front of it.
Attacks.AbyssalLash = {
	Weight = function(_, distance)
		return distance < 22 and 22 or 8
	end,
	Run = function(ctx, target)
		ctx:Face(ctx:Position(target))
		ctx:Combo("AbyssalLash", 2.4, {
			boxBeat(0.7, 22, 16, 18, { Knockback = 30 }),
			boxBeat(1.1, 22, 16, 18, { Knockback = 30 }),
			{
				At = 1.7,
				Warn = 0.6,
				Telegraph = function(c, lead)
					local cf, size = c:FrontBox(30, 8)
					c:Box(cf, size, lead)
					return { cf, size }
				end,
				Strike = function(c, box)
					c:Impact(box[1].Position, 6)
					c:DamageBox(box[1], box[2], 26, { Heavy = true, Knockback = 30 })
				end,
			},
		}, 1.3)
	end,
}

-- DEVOUR: two lunging bites in front of it, then it spits the dark straight out.
Attacks.Devour = {
	Weight = function(_, distance)
		return distance < 18 and 22 or 6
	end,
	Run = function(ctx, target)
		ctx:Face(ctx:Position(target))
		ctx:Combo("Devour", 2.6, {
			biteBeat(0.8),
			biteBeat(1.4, 0.5),
			boxBeat(2.0, 20, 14, 16, { Knockback = 35, Status = "Weaken" }),
		}, 1.3)
	end,
}

-- UNDERTOW: it sinks into the floor, erupts under one of them, sinks again and erupts under
-- another, then thrashes its tentacles round where it came up.
Attacks.Undertow = {
	Weight = function(_, distance)
		return distance > 14 and 22 or 10
	end,
	Run = function(ctx, target)
		local home = ctx:GroundPosition(ctx.Model)
		local function sink(): boolean
			ctx:Action("Burrow", 0.3, 1)
			if not ctx:Wait(0.8) then
				return false
			end
			ctx.Root.Anchored = true
			ctx.Model:PivotTo(ctx.Root.CFrame - Vector3.new(0, 45, 0)) -- underground: can't be hit
			return true
		end
		local function erupt(victim): boolean
			local position = ctx:GroundPosition(victim)
			local windup = ctx:WindupTime(1.0)
			ctx:Circle(position, 9, windup)
			if not ctx:Wait(windup) then
				ctx.Root.Anchored = false
				ctx:PlaceAt(home)
				return false
			end
			ctx.Root.Anchored = false
			ctx:PlaceAt(position)
			ctx:Action("Erupt", 0.05, 0.8)
			ctx:Impact(position, 9)
			ctx:DamageCircle(position, 9, 24, { Heavy = true, Knockback = 45, Radial = position })
			return ctx:Wait(0.6)
		end
		if not sink() or not erupt(target) then
			return
		end
		if not sink() or not erupt(ctx:PickTarget() or target) then
			return
		end
		ctx:Combo("Undertow", 1.6, {
			{
				At = 0.6,
				Telegraph = function(c, lead)
					local center = c:GroundPosition(c.Model)
					c:Circle(center, 13, lead)
					return center
				end,
				Strike = function(c, center)
					c:DamageCircle(center, 13, 18, { Knockback = 40, Radial = center })
				end,
			},
		}, 1.4)
	end,
}

-- INK TIDE (after the abyss opens): ink spat out in a fan, the tentacles sweeping flat
-- round it, then geysers of the dark under every one of them.
Attacks.InkTide = {
	Weight = function(ctx, _distance)
		return ctx.Overdrive and 26 or 0
	end,
	Run = function(ctx, target)
		ctx:Face(ctx:Position(target))
		ctx:Combo("InkTide", 2.8, {
			{
				At = 1.0,
				Telegraph = function(c, lead)
					local base = c:GroundPosition(c.Model)
					local look = (c.Root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
					local spots = {}
					for _, angle in { -25, 0, 25 } do
						local spot = c:ClampToArena(base + CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(look) * (c.Root.Size.Z / 2 + 12))
						table.insert(spots, spot)
						c:Circle(spot, 6, lead)
					end
					return spots
				end,
				Strike = function(c, spots)
					for _, spot in spots do
						c:Impact(spot, 6)
					end
					c:DamageCircles(spots, 6, 12, { Knockback = 10, Status = "Weaken" })
				end,
			},
			{
				At = 1.6,
				Telegraph = function(c, lead)
					local center = c:GroundPosition(c.Model)
					c:Circle(center, 14, lead)
					return center
				end,
				Strike = function(c, center)
					c:DamageCircle(center, 14, 18, { Knockback = 40, Radial = center })
				end,
			},
			{
				At = 2.2,
				Warn = 0.8,
				Telegraph = function(c, lead)
					local spots = {}
					for _, victim in c:Targets() do
						local spot = c:GroundPosition(victim)
						table.insert(spots, spot)
						c:Circle(spot, 6, lead)
					end
					return spots
				end,
				Strike = function(c, spots)
					for _, spot in spots do
						c:Impact(spot, 6)
					end
					c:DamageCircles(spots, 6, 20, { Heavy = true, Knockback = 30, Ground = true })
				end,
			},
		}, 1.4)
	end,
}

function AbyssalMaw.ChooseAttack(ctx, distance: number)
	local forced = game:GetService("RunService"):IsStudio() and workspace:GetAttribute("ForceBossAttack")
	if forced and Attacks[forced] then
		return forced, Attacks[forced]
	end
	local total = 0
	local weights = {}
	for name, attack in Attacks do
		local weight = attack.Weight(ctx, distance)
		if name == ctx.LastAttack then
			weight *= 0.35 -- avoid repeating the same attack
		end
		weights[name] = weight
		total += weight
	end
	local roll = ctx.Random:NextNumber(0, total)
	for name, weight in weights do
		roll -= weight
		if roll <= 0 and weight > 0 then
			return name, Attacks[name]
		end
	end
	return "BurrowErupt", Attacks.BurrowErupt
end

return AbyssalMaw
