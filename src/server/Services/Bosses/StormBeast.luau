--[[
	StormBeast  (ModuleScript)
	Location: ServerScriptService/Server/Services/Bosses/StormBeast

	BOSS 3: THE STORM BEAST. A huge four-legged beast of living lightning: crackling
	mane, spiked back plates, forked tail. Fast and aggressive; its theme is LIGHTNING
	and MOBILITY. Its legs use Sub_Legs_FL/FR/BL/BR motors, so the client animator
	trots it like a Quadruped Nightmare.

	Every attack is telegraphed and leaves a recovery window.
	  Thunder Pounce   red circle under the target, then it LANDS there   24 dmg, HEAVY
	                   (2 pounces once supercharged, +1 on Nightmare)
	  Chain Lightning  bolts hop between up to 3 targets                  14 dmg + SHOCK
	  Thunderstorm     bolts strike all over the plateau                  12 dmg each
	  Claw Swipe       a wide swipe in front                              18 dmg
	  Static Nova      (supercharged) a ring blast around itself          22 dmg + SHOCK
	  SUPERCHARGED at 50% HP (60% on Nightmare). No healing.

	ctx API (provided by BossService): see BossService "Context" section.
]]

local StormBeast = {}

local RGB = Color3.fromRGB
local Mat = Enum.Material
local V = Vector3.new
local BOLT = RGB(140, 220, 255)
local SUPERCHARGED = RGB(255, 245, 120)

StormBeast.PreferredRange = 10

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
-- Returns model, hipHeight.
function StormBeast.BuildModel(groundCF: CFrame, hitboxSize: Vector3)
	local hipHeight = 4
	local rootCF = groundCF * CFrame.new(0, hipHeight + hitboxSize.Y / 2, 0)

	local model = Instance.new("Model")
	model.Name = "StormBeast"
	model:SetAttribute("Archetype", "Quadruped")
	-- (its legs are the gait's: planted paws, bending knees; MotionProfiles.Bosses. Where the joints are,
	-- from the hip)
	model:SetAttribute("KneeOffset", V(0, -3, 0))
	model:SetAttribute("AnkleOffset", V(0, -5.6, 0))
	model:SetAttribute("FootOffset", V(0, -6.5, 0))
	model:SetAttribute("LegLength", 6.5)
	model:SetAttribute("ToeLength", 2.7) -- (to the tips of the claws)
	model:SetAttribute("HeelLength", 1.2)
	model:SetAttribute("FootSide", 1.35)
	model:SetAttribute("GetUpLow", 2.6)
	model:SetAttribute("OwnDeath", true) -- (BossService stands the body for its Death clip)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = hitboxSize
	root.CFrame = rootCF
	root.Transparency = 1
	root.CanCollide = true
	root.CustomPhysicalProperties = PhysicalProperties.new(4, 0.3, 0)
	root.Parent = model
	model.PrimaryPart = root

	local fur, dark, belly = RGB(38, 44, 70), RGB(22, 24, 38), RGB(70, 80, 110)
	local core = helper(model, "Core_Root", rootCF)
	motor("Joint_Core", root, core, rootCF)
	local function at(x, y, z)
		return rootCF * CFrame.new(x, y, z)
	end

	-- Body: a long, low torso with a deep chest.
	piece(model, core, "Torso", V(8, 6.5, 12), at(0, 1, 0.5), fur, Mat.Slate)
	piece(model, core, "Chest", V(7.5, 7, 4.5), at(0, 0.6, -5), fur, Mat.Slate)
	piece(model, core, "Belly", V(6, 1.2, 10), at(0, -2.4, 0.5), belly, Mat.Slate)
	-- Spiked back plates (lightning-yellow) along the spine.
	for i, z in { -5, -2.5, 0, 2.5, 5 } do
		local height = (i == 2 or i == 3) and 3.6 or 2.6
		piece(model, core, "BackSpike", V(1.2, height, 2.4), at(0, 4.2 + height / 2 - 0.6, z) * CFrame.Angles(math.rad(-25), 0, 0), RGB(255, 225, 80), Mat.Neon, "Wedge")
	end
	-- Crackling mane around the neck, on a joint of its own: it bristles (Sub_Mane, -X = up).
	local maneCF = at(0, 2.4, -5.2)
	local mane = helper(model, "Mane_Root", maneCF)
	motor("Sub_Mane", core, mane, maneCF)
	for _, offset in { V(-3.4, 3, -6), V(3.4, 3, -6), V(-2.4, 4.6, -5.5), V(2.4, 4.6, -5.5), V(0, 5.4, -5) } do
		piece(model, mane, "Mane", V(1.6, 3.2, 1.6), at(offset.X, offset.Y, offset.Z) * CFrame.Angles(math.rad(-30), 0, math.rad(offset.X * 8)), BOLT, Mat.Neon)
	end

	-- Head: wolf-like snout, glowing eyes, lightning horns.
	local neck = at(0, 2.5, -7)
	local head = helper(model, "Head_Root", neck)
	motor("Joint_Head", core, head, neck)
	piece(model, head, "Head", V(5, 4.2, 5), neck * CFrame.new(0, 0.6, -2.4), fur, Mat.Slate)
	piece(model, head, "Snout", V(3.4, 2.4, 3.4), neck * CFrame.new(0, -0.4, -5.6), fur, Mat.Slate)
	-- (the jaw hangs on a hinge at the back of the skull: Sub_Head_Jaw, -X drops it open)
	local jawCF = neck * CFrame.new(0, -1.2, -2.8)
	local jaw = helper(model, "Head_Jaw", jawCF)
	motor("Sub_Head_Jaw", head, jaw, jawCF)
	piece(model, jaw, "Jaw", V(3.2, 1, 3.9), neck * CFrame.new(0, -1.9, -5), dark, Mat.Slate)
	for _, side in { -1, 1 } do
		piece(model, jaw, "FangLow", V(0.4, 0.9, 0.4), neck * CFrame.new(0.8 * side, -1.1, -6.6), RGB(240, 240, 220), Mat.SmoothPlastic)
	end
	piece(model, head, "Fang", V(0.5, 1.2, 0.5), neck * CFrame.new(-1.1, -1.4, -7.2), RGB(240, 240, 220), Mat.SmoothPlastic)
	piece(model, head, "Fang", V(0.5, 1.2, 0.5), neck * CFrame.new(1.1, -1.4, -7.2), RGB(240, 240, 220), Mat.SmoothPlastic)
	for _, side in { -1, 1 } do
		piece(model, head, "Eye", V(1, 0.6, 0.3), neck * CFrame.new(1.4 * side, 1.4, -4.95), BOLT, Mat.Neon)
		piece(model, head, "Horn", V(0.8, 3.6, 0.8), neck * CFrame.new(1.8 * side, 3.6, -1.8) * CFrame.Angles(math.rad(-35), 0, math.rad(-20 * side)), BOLT, Mat.Neon)
		piece(model, head, "HornFork", V(0.6, 1.8, 0.6), neck * CFrame.new(2.6 * side, 4.4, -1) * CFrame.Angles(math.rad(-10), 0, math.rad(-55 * side)), BOLT, Mat.Neon)
	end

	-- Four legs, each jointed at the hip (Sub_Legs_*), the knee (Knee_*) and the ankle (Ankle_*): the
	-- client plants its paws and bends its legs over them (Gait).
	local legs = { FL = V(-3.2, -2, -4.2), FR = V(3.2, -2, -4.2), BL = V(-3.2, -2, 4.4), BR = V(3.2, -2, 4.4) }
	for name, offset in legs do
		local hip = at(offset.X, offset.Y, offset.Z)
		local legRoot = helper(model, "Leg_" .. name, hip)
		motor("Sub_Legs_" .. name, core, legRoot, hip)
		local hind = name:sub(1, 1) == "B"
		piece(model, legRoot, "Thigh", V(2.5, 3.8, hind and 3.8 or 3), hip * CFrame.new(0, -1.2, 0), fur, Mat.Slate)
		local kneeCF = hip * CFrame.new(0, -3, 0)
		local shin = helper(model, "Shin_" .. name, kneeCF)
		motor("Knee_" .. name, legRoot, shin, kneeCF)
		piece(model, shin, "Knee", V(2.1, 2.1, 2.1), kneeCF, fur, Mat.Slate, "Ball")
		piece(model, shin, "Shin", V(1.7, 2.8, 1.9), kneeCF * CFrame.new(0, -1.3, 0), dark, Mat.Slate)
		local ankleCF = hip * CFrame.new(0, -5.6, 0)
		local paw = helper(model, "Paw_" .. name, ankleCF)
		motor("Ankle_" .. name, shin, paw, ankleCF)
		piece(model, paw, "Paw", V(2.7, 1.2, 3.3), ankleCF * CFrame.new(0, -0.3, -0.5), dark, Mat.Slate)
		piece(model, paw, "Claws", V(2.4, 0.4, 0.8), ankleCF * CFrame.new(0, -0.6, -2.3), BOLT, Mat.Neon)
	end

	-- Forked lightning tail, in three joints (Joint_Tail, Sub_Tail_2, Sub_Tail_3): a whip (BossMotion).
	local tailBase = at(0, 2.5, 6.6)
	local tail = helper(model, "Tail_Root", tailBase)
	motor("Joint_Tail", core, tail, tailBase)
	piece(model, tail, "Tail", V(1.7, 1.7, 3), tailBase * CFrame.new(0, 0, 1.3), fur, Mat.Slate)
	local part, from = tail, tailBase
	for i = 2, 3 do
		from = from * CFrame.new(0, 0, 2.6)
		local nextPart = helper(model, "Tail_Root" .. i, from)
		motor("Sub_Tail_" .. i, part, nextPart, from)
		piece(model, nextPart, "Tail", i == 2 and V(1.35, 1.35, 3) or V(1, 1, 2.6), from * CFrame.new(0, 0, 1.2), i == 2 and fur or dark, Mat.Slate)
		part = nextPart
	end
	for _, side in { -1, 1 } do
		piece(model, part, "TailFork", V(0.8, 0.8, 3), from * CFrame.new(0.7 * side, 0.4, 3.4) * CFrame.Angles(math.rad(12), math.rad(25 * side), 0), BOLT, Mat.Neon)
	end

	local light = Instance.new("PointLight")
	light.Name = "StormGlow"
	light.Color = BOLT
	light.Range = 24
	light.Brightness = 2
	light.Parent = root
	return model, hipHeight
end

------------------------------------------------------------------------------------------
-- Spawn / phases
------------------------------------------------------------------------------------------
local function recolourNeon(model: Model, color: Color3)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Mat.Neon and d.Name ~= "BackSpike" then
			d.Color = color
		end
	end
	local light = model.PrimaryPart and model.PrimaryPart:FindFirstChild("StormGlow")
	if light then
		light.Color = color
	end
end

local MODE_COLOUR = { Hard = RGB(255, 90, 80), Nightmare = RGB(190, 110, 255) }

function StormBeast.OnSpawn(ctx)
	local color = MODE_COLOUR[ctx.Encounter.Mode]
	if color then
		recolourNeon(ctx.Model, color)
	end
end

local function supercharged(ctx): boolean
	return ctx.Overdrive
end

-- A ring blast around the beast (also used when it supercharges).
local function staticNova(ctx, radius: number, damage: number)
	local center = ctx:GroundPosition(ctx.Model)
	local windup = ctx:WindupTime(1.1)
	ctx:Circle(center, radius, windup)
	ctx:Action("StaticNova", windup, windup + 0.8)
	if not ctx:Wait(windup) then
		return false
	end
	ctx:Impact(center, radius)
	ctx:DamageCircle(center, radius, damage, { Knockback = 40, Status = "Shock" })
	return true
end

function StormBeast.OnPhase(ctx, phase: number)
	if phase ~= 2 then
		return
	end
	ctx:Stop()
	ctx:Banner("SUPERCHARGED!", "The Storm Beast crackles with power!")
	recolourNeon(ctx.Model, SUPERCHARGED)
	local light = ctx.Root:FindFirstChild("StormGlow")
	if light then
		light.Brightness = 4
		light.Range = 32
	end
	ctx.Humanoid.WalkSpeed = ctx.Definition.WalkSpeed * 1.3
	if staticNova(ctx, 12, 14) then
		ctx:Wait(0.8)
	end
end

------------------------------------------------------------------------------------------
-- Attacks
------------------------------------------------------------------------------------------
local Attacks = {}

-- Leaps onto a target's spot (more than once when supercharged / on Nightmare).
Attacks.ThunderPounce = {
	Weight = function(_, distance)
		return distance > 14 and 40 or 20
	end,
	Run = function(ctx, target)
		local pounces = 1 + (supercharged(ctx) and 1 or 0) + (ctx.ModeConfig.ExtraPounces or 0)
		for i = 1, math.min(pounces, 3) do
			local victim = i == 1 and target or (ctx:PickTarget() or target)
			local position = ctx:GroundPosition(victim)
			ctx:Face(position)
			local windup = ctx:WindupTime(i == 1 and 1.0 or 0.8)
			ctx:Circle(position, 8, windup)
			ctx:Action("ThunderPounce", windup, windup + 0.4)
			-- (it gathers for half of it, then really flies there, landing as the windup ends)
			if not ctx:Wait(windup * 0.5) then
				return
			end
			ctx:Leap(ctx:ClampToArena(position), windup * 0.5)
			if not ctx:Wait(windup * 0.5) then
				return
			end
			ctx:Impact(position, 8)
			ctx:DamageCircle(position, 8, 24, { Heavy = true, Knockback = 40 })
			if i < pounces and not ctx:Wait(0.35) then
				return
			end
		end
		ctx:Wait(1.2) -- recovery: the punish window
	end,
}

-- Bolts hop between up to three targets, one after another.
Attacks.ChainLightning = {
	Weight = function()
		return 25
	end,
	Run = function(ctx)
		local targets = ctx:Targets()
		if #targets == 0 then
			return
		end
		local windup = ctx:WindupTime(0.9)
		ctx:Action("ChainLightning", windup, windup + 0.9)
		local from = ctx.Root.Position + Vector3.new(0, 6, 0)
		local hops = math.min(3, #targets)
		for i = 1, hops do
			local position = ctx:GroundPosition(targets[ctx.Random:NextInteger(1, #targets)])
			local impactTime = windup + (i - 1) * 0.35
			ctx:Circle(position, 5, impactTime)
			local source = from
			task.delay(math.max(impactTime - 0.3, 0), function()
				if ctx:Alive() then
					ctx:Projectile(source, position, 0.3)
				end
			end)
			task.delay(impactTime, function()
				if ctx:Alive() then
					ctx:Impact(position, 5)
					ctx:DamageCircle(position, 5, 14, { Knockback = 10, Status = "Shock" })
				end
			end)
			from = position + Vector3.new(0, 2, 0)
		end
		ctx:Wait(windup + hops * 0.35 + 0.8)
	end,
}

-- Lightning strikes all over the plateau (near players and at random).
Attacks.Thunderstorm = {
	Weight = function(_, distance)
		return distance > 14 and 30 or 15
	end,
	Run = function(ctx)
		local windup = ctx:WindupTime(1.0)
		local count = (supercharged(ctx) and 12 or 8) + (ctx.ModeConfig.BarrageBonus or 0)
		ctx:Action("Thunderstorm", windup, windup + 0.8)
		local targets = ctx:Targets()
		if #targets == 0 then
			return
		end
		for i = 1, count do
			local position
			if i % 2 == 1 then
				local victim = targets[ctx.Random:NextInteger(1, #targets)]
				position = ctx:ClampToArena(ctx:GroundPosition(victim) + Vector3.new(ctx.Random:NextNumber(-8, 8), 0, ctx.Random:NextNumber(-8, 8)))
			else
				local angle = ctx.Random:NextNumber(0, math.pi * 2)
				local distance = ctx.Random:NextNumber(0, ctx.Arena.Radius)
				position = ctx:ClampToArena(ctx.Arena.Center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance))
			end
			local impactTime = windup + (i - 1) * 0.12
			ctx:Circle(position, 5, impactTime)
			task.delay(math.max(impactTime - 0.3, 0), function()
				if ctx:Alive() then
					ctx:Projectile(position + Vector3.new(0, 45, 0), position, 0.3)
				end
			end)
			task.delay(impactTime, function()
				if ctx:Alive() then
					ctx:Impact(position, 5)
					ctx:DamageCircle(position, 5, 12, { Knockback = 15 })
				end
			end)
		end
		ctx:Wait(windup + count * 0.12 + 0.8)
	end,
}

-- A wide claw swipe in front.
Attacks.ClawSwipe = {
	Weight = function(_, distance)
		return distance < 14 and 40 or 0
	end,
	Run = function(ctx, target)
		ctx:Face(ctx:Position(target))
		local windup = ctx:WindupTime(0.8)
		local boxCF, boxSize = ctx:FrontBox(12, 14)
		ctx:Box(boxCF, boxSize, windup)
		ctx:Action("Swipe", windup, windup + 0.7)
		if not ctx:Wait(windup) then
			return
		end
		ctx:DamageBox(boxCF, boxSize, 18, { Knockback = 30 })
		ctx:Wait(0.9)
	end,
}

-- Supercharged only: a shocking ring around itself (punishes hugging it).
Attacks.StaticNova = {
	Weight = function(ctx, distance)
		return supercharged(ctx) and (distance < 16 and 30 or 10) or 0
	end,
	Run = function(ctx)
		if staticNova(ctx, 15, 22) then
			ctx:Wait(1.1)
		end
	end,
}

------------------------------------------------------------------------------------------
-- SIGNATURE COMBOS (ctx:Combo; BossPoses.StormBeast.<name>)
------------------------------------------------------------------------------------------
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
local function aroundBeat(at: number, radius: number, damage: number, opts, warn: number?)
	return {
		At = at,
		Warn = warn,
		Telegraph = function(ctx, lead)
			local center = ctx:GroundPosition(ctx.Model)
			ctx:Circle(center, radius, lead)
			return center
		end,
		Strike = function(ctx, center)
			ctx:Impact(center, radius)
			opts.Radial = center
			ctx:DamageCircle(center, radius, damage, opts)
		end,
	}
end
-- lightning on every target's spot
local function boltsBeat(at: number, radius: number, damage: number, warn: number)
	return {
		At = at,
		Warn = warn,
		Telegraph = function(ctx, lead)
			local spots = {}
			for _, victim in ctx:Targets() do
				local spot = ctx:GroundPosition(victim)
				table.insert(spots, spot)
				ctx:Circle(spot, radius, lead)
			end
			return spots
		end,
		Strike = function(ctx, spots)
			for _, spot in spots do
				ctx:Impact(spot, radius)
			end
			ctx:DamageCircles(spots, radius, damage, { Heavy = true, Knockback = 20, Status = "Shock" })
		end,
	}
end

-- THUNDER MAUL: left paw, right paw, a lunging bite, then it whips round and the tail scythes
-- through everything around it.
Attacks.ThunderMaul = {
	Weight = function(_, distance)
		return distance < 16 and 24 or 0
	end,
	Run = function(ctx, target)
		ctx:Face(ctx:Position(target))
		ctx:Combo("ThunderMaul", 2.4, {
			boxBeat(0.6, 14, 12, 14, { Knockback = 15 }),
			boxBeat(1.0, 14, 12, 14, { Knockback = 15 }),
			boxBeat(1.25, 18, 7, 18, { Knockback = 25, Status = "Shock" }),
			aroundBeat(1.8, 11, 18, { Knockback = 35 }),
		}, 1.3)
	end,
}

-- STORM CHARGE: it lowers its head and charges straight through them, crackling, rears and
-- slams a static burst where it stops, then howls bolts down on everyone.
Attacks.StormCharge = {
	Weight = function(_, distance)
		return distance > 12 and 26 or 10
	end,
	Run = function(ctx, target)
		ctx:Face(ctx:Position(target))
		local from = ctx:GroundPosition(ctx.Model)
		ctx:Combo("StormCharge", 2.8, {
			{
				At = 0.8,
				Telegraph = function(c, lead)
					local aim = c:GroundPosition(target)
					local direction = (aim - from) * Vector3.new(1, 0, 1)
					direction = direction.Magnitude > 0.1 and direction.Unit or (c.Root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
					local stop = c:ClampToArena(aim + direction * 8)
					local length = (stop - from).Magnitude
					local mid = (from + stop) / 2
					local cf = CFrame.lookAt(mid, mid + direction)
					c:Box(cf, Vector3.new(10, 1, length), lead)
					return { Stop = stop, CF = cf, Size = Vector3.new(10, 1, length) }
				end,
				Strike = function(c, data)
					c:Dash(data.Stop, 0.3)
					c:DamageBox(data.CF, data.Size, 22, { Heavy = true, Knockback = 40, Status = "Shock" })
				end,
			},
			aroundBeat(1.75, 10, 20, { Knockback = 35, Status = "Shock" }, 0.6),
			boltsBeat(2.1, 5, 14, 0.75),
		}, 1.3)
	end,
}

-- ROLLING THUNDER: three bounding leaps at them, each landing a shock, and a nova at the end.
Attacks.RollingThunder = {
	Weight = function(_, distance)
		return distance > 10 and 22 or 8
	end,
	Run = function(ctx, target)
		local function bound(at: number)
			return {
				At = at,
				Warn = 0.45,
				Telegraph = function(c, lead)
					local aim = c:GroundPosition(target)
					local here = c:GroundPosition(c.Model)
					local step = (aim - here) * Vector3.new(1, 0, 1)
					local landing = step.Magnitude > 12 and c:ClampToArena(here + step.Unit * 12) or aim
					c:Face(landing)
					c:Leap(landing, lead)
					c:Circle(landing, 7, lead)
					return landing
				end,
				Strike = function(c, landing)
					c:Impact(landing, 7)
					c:SlamFX(landing, 7, 0.6)
					c:DamageCircle(landing, 7, 16, { Knockback = 25, Status = "Shock", Radial = landing })
				end,
			}
		end
		ctx:Combo("RollingThunder", 2.6, {
			bound(0.7),
			bound(1.25),
			bound(1.8),
			aroundBeat(2.3, 13, 20, { Knockback = 40, Status = "Shock" }, 0.5),
		}, 1.4)
	end,
}

-- SKY SPLITTER (supercharged only): it rears up and slams down three forks of lightning
-- across the ground in front, then calls a bolt down on every one of them.
Attacks.SkySplitter = {
	Weight = function(ctx, _distance)
		return supercharged(ctx) and 26 or 0
	end,
	Run = function(ctx, target)
		ctx:Face(ctx:Position(target))
		ctx:Combo("SkySplitter", 2.8, {
			{
				At = 1.2,
				Telegraph = function(c, lead)
					local base = c:GroundPosition(c.Model)
					local look = (c.Root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
					local boxes = {}
					for _, angle in { -30, 0, 30 } do
						local direction = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(look)
						local mid = base + direction * (c.Root.Size.Z / 2 + 12)
						local box = { CFrame = CFrame.lookAt(mid, mid + direction), Size = Vector3.new(5, 1, 24) }
						table.insert(boxes, box)
						c:Box(box.CFrame, box.Size, lead)
					end
					return boxes
				end,
				Strike = function(c, boxes)
					c:DamageBoxes(boxes, 18, { Knockback = 25, Status = "Shock" })
				end,
			},
			boltsBeat(2.0, 6, 20, 0.8),
		}, 1.4)
	end,
}

StormBeast.Attacks = Attacks

function StormBeast.ChooseAttack(ctx, distance: number)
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
	return "ThunderPounce", Attacks.ThunderPounce
end

return StormBeast
