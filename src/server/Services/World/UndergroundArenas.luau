--[[
	UndergroundArenas  (ModuleScript)
	Location: ServerScriptService/Server/Services/World/UndergroundArenas

	NIGHTMARE UNDERGROUND's themed arenas (Config.Underground.Arenas), picked at random for each
	fight by UndergroundService. EVERY arena has the SAME ring: the same 48 x 48 canvas, ropes /
	cage line, invisible walls, corners, starting spots and Handler booths (ring()), so a fight is
	fair wherever it happens. Only what's around the ring changes:

	  ColossusDome      the championship stadium: a seating bowl packed to the roof, a jumbotron
	                    and scoreboard over the ring, moving spotlights, smoke, banners, two
	                    fighter tunnels, LED boards round the floor, a turning championship display
	  UndergroundPit    the secret fight club: a cramped concrete room, a steel cage, the crowd
	                    pressed against it, rusty beams, exposed cables, flickering neon, graffiti,
	                    old fans, hanging chains, haze, posters of old champions
	  IronworksFurnace  a dead factory: furnaces roaring, molten metal behind the rails, a jib
	                    crane swinging, conveyors running, welding sparks, giant fans, hydraulic
	                    rams, steel floors
	  StormbreakSummit  open air on a mountain top in a thunderstorm: a steel deck on a rock peak,
	                    lightning masts, storm crystals, debris and crystals circling in the gale,
	                    rain, mist, a sea of cloud below and peaks all round, storm lifts
	  MirrorChamber     a white octagonal hall of giant infinity mirrors, a black glass floor
	                    with the hall reflected in it, fractured glass, floating shards, a glass
	                    chandelier, holographic projectors, mirror gates for the fighters
	  DrownedVault      a stone island in a flooded cavern: deep water round it, causeways to the
	                    vault gates, a colonnade, drowned statues, a vault of stone tentacles, glowing
	                    growth, mist, and the abyss on one side with things in it

	Build(themeId, origin, seed) -> { Model, Theme, Center, Starts, Booths, Screens }
	  Screens: SurfaceGui-carrying parts named "UGBoard" (UndergroundService writes the fight on
	  them: names, round, clock, score, health).
	Moving set pieces use WorldController's tags (WSpin, WSwing, WBob, WOrbit, WConveyor, WPulse,
	WFlicker); advertising boards use DistrictController's UGScreen.
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local Arenas = {}

local UG = Config.Underground
local V3, CF, ANG, RGB = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local M = Enum.Material
local P, ball, cyl, rod, disc = Kit.P, Kit.Ball, Kit.Cyl, Kit.Rod, Kit.Disc
local glow = { NoCollide = true, Shadow = false }

local CORNER_COLORS = { RGB(255, 60, 70), RGB(70, 140, 255) } -- side 1 red, side 2 blue
local APRON = 3 -- the ring floor's height above the venue floor

------------------------------------------------------------------------------------------
-- The ring (identical in every arena)
------------------------------------------------------------------------------------------
-- style: Canvas, Apron, Rope (colours), Cage (true: a steel cage instead of ropes)
local function ring(a: Instance, c: Vector3, style)
	local half = UG.RingHalf
	local floorY = c.Y + APRON
	P(a, CF(c + V3(0, APRON / 2, 0)), V3(half * 2 + 8, APRON, half * 2 + 8), style.Apron, M.Metal, { Name = "Apron" })
	P(a, CF(c + V3(0, APRON + 0.1, 0)), V3(half * 2 + 6, 0.2, half * 2 + 6), style.Canvas, style.CanvasMaterial or M.Fabric, { Name = "Canvas" })
	Kit.Ring(a, CF(c + V3(0, APRON + 0.22, 0)), 8, 0.05, 0.6, 40, style.Rope, M.Neon, glow)
	Kit.Ring(a, CF(c + V3(0, APRON + 0.22, 0)), half - 1.5, 0.05, 0.3, 64, style.Line or RGB(90, 30, 36), M.SmoothPlastic, glow)

	local corners = { V3(-half, 0, half), V3(half, 0, -half), V3(half, 0, half), V3(-half, 0, -half) }
	local postColors = { CORNER_COLORS[1], CORNER_COLORS[2], RGB(210, 210, 220), RGB(210, 210, 220) }
	for i, corner in corners do
		local base = c + corner + V3(0, APRON, 0)
		local height = style.Cage and 15 or 7
		cyl(a, base, base + V3(0, height, 0), style.Cage and 1.4 or 1.2, style.Cage and RGB(70, 66, 62) or postColors[i], M.Metal)
		cyl(a, base + V3(0, height - 0.4, 0), base + V3(0, height + 0.4, 0), 1.8, postColors[i], M.Neon, glow)
	end
	local around = { corners[1], corners[3], corners[2], corners[4] }
	for i = 1, 4 do
		local from, to = around[i], around[i % 4 + 1]
		if style.Cage then
			-- a steel cage: rails every 2 studs up, uprights every 4 along (see-through for the camera)
			for height = 1, 14, 2.6 do
				cyl(a, c + from + V3(0, APRON + height, 0), c + to + V3(0, APRON + height, 0), 0.22, RGB(96, 92, 86), M.Metal, glow)
			end
			local steps = 12
			for k = 1, steps - 1 do
				local p = c + from:Lerp(to, k / steps)
				cyl(a, p + V3(0, APRON, 0), p + V3(0, APRON + 14.5, 0), 0.3, RGB(80, 76, 70), M.Metal, glow)
			end
		else
			for _, height in { 2.2, 4, 5.8 } do
				cyl(a, c + from + V3(0, APRON + height, 0), c + to + V3(0, APRON + height, 0), 0.35, style.Rope, M.SmoothPlastic, glow)
			end
		end
		-- the fight's boundary: an invisible wall the fighters can't get through or over (the same
		-- in every arena, cage or ropes)
		local mid = c + (from + to) / 2 + V3(0, APRON + 8, 0)
		local along = to - from
		local size = math.abs(along.X) > 0.1 and V3(math.abs(along.X) + 2, 16, 1) or V3(1, 16, math.abs(along.Z) + 2)
		P(a, CF(mid), size, Color3.new(), M.SmoothPlastic, { Transparency = 1, Shadow = false, Name = "RingWall" })
	end

	-- the Handlers' corner booths, outside the red and blue corners
	local booths = {}
	for side = 1, 2 do
		local corner = corners[side]
		local out = V3(math.sign(corner.X), 0, math.sign(corner.Z))
		local spot = c + corner + out * 7
		P(a, CF(spot + V3(0, APRON / 2, 0)), V3(7, APRON, 7), RGB(30, 28, 34), M.Metal, { Name = "Booth" })
		P(a, CF(spot + V3(0, APRON + 0.1, 0)), V3(6.4, 0.2, 6.4), CORNER_COLORS[side], M.Neon, glow)
		for _, edge in { V3(3.3, 0, 0), V3(-3.3, 0, 0), V3(0, 0, 3.3), V3(0, 0, -3.3) } do
			local size = edge.X ~= 0 and V3(0.3, 3, 7) or V3(7, 3, 0.3)
			P(a, CF(spot + edge + V3(0, APRON + 1.5, 0)), size, RGB(70, 68, 76), M.Metal, { Name = "BoothRail" })
		end
		local stand = spot + V3(0, APRON + 3.2, 0)
		booths[side] = CFrame.lookAt(stand, V3(c.X, stand.Y, c.Z))
	end
	-- the fighters' corners (facing the middle)
	local starts = {}
	for side = 1, 2 do
		local corner = corners[side]
		local spot = c + V3(math.sign(corner.X) * UG.CornerInset, APRON, math.sign(corner.Z) * UG.CornerInset)
		starts[side] = CFrame.lookAt(spot, V3(c.X, spot.Y, c.Z))
	end
	return { Center = V3(c.X, floorY, c.Z), Starts = starts, Booths = booths, Corners = corners, Around = around, FloorY = floorY }
end

-- A board the fight is written on (UndergroundService fills "UGBoard" SurfaceGuis).
local function board(a: Instance, cf: CFrame, size: Vector2, frameColor: Color3)
	local panel = P(a, cf, V3(size.X, size.Y, 0.6), RGB(6, 5, 8), M.SmoothPlastic, { Name = "UGBoard" })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Screen"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 16
	gui.LightInfluence = 0
	gui.Parent = panel
	local _, C = Kit.Frame(cf)
	for _, x in { -1, 1 } do
		P(a, C(x * (size.X / 2 + 0.3), 0, 0), V3(0.6, size.Y + 1.2, 1), frameColor, M.Neon, glow)
	end
	return panel
end

-- An advertising board the client cycles (UGScreen, DistrictController).
local function ad(a: Instance, cf: CFrame, size: Vector2, color: Color3)
	local panel = P(a, cf, V3(size.X, size.Y, 0.5), RGB(8, 6, 10), M.SmoothPlastic, { Name = "AdScreen" })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Screen"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Parent = panel
	Kit.Tag(panel, "UGScreen")
	local _, C = Kit.Frame(cf)
	P(a, C(0, -size.Y / 2 - 0.2, 0), V3(size.X + 0.4, 0.4, 0.7), color, M.Neon, glow)
	return panel
end

-- A blocky fan: standing (or sitting) at `cf` (feet), facing -Z. Into `into`.
local SHIRTS = { RGB(150, 30, 40), RGB(30, 30, 36), RGB(60, 60, 70), RGB(40, 60, 120), RGB(200, 200, 205), RGB(110, 40, 120), RGB(200, 160, 40) }
local function fan(into: Instance, cf: CFrame, rng: Random, armsUp: boolean?)
	local shirt = SHIRTS[rng:NextInteger(1, #SHIRTS)]
	P(into, cf * CF(0, 1.3, 0), V3(1.8, 2.6, 1.1), shirt, M.SmoothPlastic, { NoCollide = true, Shadow = false, Name = "Fan" })
	ball(into, (cf * CF(0, 3.2, 0)).Position, 1.3, RGB(rng:NextInteger(90, 200), rng:NextInteger(70, 150), rng:NextInteger(60, 120)), M.SmoothPlastic, { NoCollide = true, Shadow = false })
	if armsUp then
		P(into, cf * CF(-1.1, 3.6, 0) * ANG(0, 0, rad(20)), V3(0.5, 1.8, 0.5), shirt, M.SmoothPlastic, { NoCollide = true, Shadow = false })
		P(into, cf * CF(1.1, 3.6, 0) * ANG(0, 0, rad(-20)), V3(0.5, 1.8, 0.5), shirt, M.SmoothPlastic, { NoCollide = true, Shadow = false })
	end
end

------------------------------------------------------------------------------------------
-- 1. THE COLOSSUS DOME
------------------------------------------------------------------------------------------
local function colossusDome(a: Model, c: Vector3, rng: Random)
	local core = ring(a, c, { Canvas = RGB(30, 34, 60), Apron = RGB(20, 22, 34), Rope = RGB(230, 200, 90), Line = RGB(200, 170, 70) })
	local GOLD = RGB(255, 200, 70)
	local SEAT = RGB(34, 32, 44)
	local OUTER = 150
	-- the arena floor and the barrier round it (LED advertising boards on it)
	disc(a, CF(c + V3(0, -1, 0)), 120, 2, RGB(22, 22, 30), M.Concrete, { Name = "DomeFloor" })
	disc(a, CF(c + V3(0, -2, 0)), OUTER * 2 + 10, 2, RGB(18, 18, 24), M.Concrete)
	Kit.Ring(a, CF(c + V3(0, 0.08, 0)), 40, 0.1, 1.2, 64, RGB(90, 70, 160), M.Neon, glow)
	Kit.Ring(a, CF(c + V3(0, 2, 0)), 58, 4, 1.2, 48, RGB(28, 28, 36), M.Metal)
	for k = 0, 11 do
		local ang = k * 30 + 15
		ad(a, CF(c) * ANG(0, rad(ang), 0) * CF(0, 2.2, -57.2) * ANG(0, pi, 0), Vector2.new(20, 3), k % 2 == 0 and RGB(255, 60, 70) or RGB(80, 150, 255))
	end

	-- THE BOWL: twelve tiers rising to the roof, packed; two gaps for the fighter tunnels
	-- (behind the red and the blue corner)
	local tunnelAngles = {}
	for side = 1, 2 do
		local corner = core.Corners[side]
		-- Kit.Ring's angle: 0 = -Z, turning toward -X (CFrame.Angles about Y)
		tunnelAngles[side] = math.deg(math.atan2(-corner.X, -corner.Z))
	end
	local function inTunnel(deg: number): boolean
		for _, t in tunnelAngles do
			local diff = math.abs(((deg - t) + 180) % 360 - 180)
			if diff < 9 then
				return true
			end
		end
		return false
	end
	local tiers = 12
	for t = 0, tiers - 1 do
		local r = 62 + t * 7
		local top = 3 + t * 4
		local sections = 24
		for s = 0, sections - 1 do
			local from, to = s * 15, s * 15 + 15
			local mid = (from + to) / 2
			if not inTunnel(mid) then
				Kit.Ring(a, CF(c + V3(0, top / 2 - 1, 0)), r, top, 7.2, 3, SEAT, M.Concrete, nil, from, to)
				-- the crowd on this tier's step
				local section = Kit.Model("Crowd", a)
				local count = math.floor(2 * pi * r * (15 / 360) / 5.6)
				local cheering = rng:NextNumber() < 0.35
				for k = 0, count - 1 do
					if rng:NextNumber() < 0.6 then
						local deg = from + (k + 0.5) * 15 / count
						local spot = CF(c) * ANG(0, rad(deg), 0) * CF(rng:NextNumber(-0.6, 0.6), top - 1, -r + rng:NextNumber(-1, 1))
						fan(section, spot, rng, cheering and rng:NextNumber() < 0.6)
					end
				end
				section.WorldPivot = CF(c) * ANG(0, rad(mid), 0) * CF(0, top - 1, -r)
				if cheering then
					Kit.Tag(section, "WBob", { Amp = 0.5, Speed = rng:NextNumber(4, 7) })
				end
			end
		end
	end
	-- the outer wall and the roof: a ring wall, radial girders, a dark ceiling
	local roofY = 3 + tiers * 4 + 18
	Kit.Ring(a, CF(c + V3(0, roofY / 2, 0)), OUTER, roofY + 4, 3, 64, RGB(24, 22, 30), M.Concrete)
	disc(a, CF(c + V3(0, roofY + 2, 0)), OUTER * 2 + 6, 2, RGB(14, 13, 18), M.Concrete, { Name = "DomeRoof" })
	for k = 0, 15 do
		local angle = rad(k * 22.5)
		local out = V3(sin(angle), 0, cos(angle))
		rod(a, c + out * 30 + V3(0, roofY, 0), c + out * (OUTER - 2) + V3(0, roofY - 6, 0), 2, 3, RGB(50, 48, 58), M.DiamondPlate)
	end
	Kit.Ring(a, CF(c + V3(0, roofY, 0)), 30, 3, 2, 32, RGB(50, 48, 58), M.DiamondPlate)

	-- THE TUNNELS: lit arches into the bowl, the corner's colour, its name over them
	for side = 1, 2 do
		local ang = rad(tunnelAngles[side])
		local frame = CF(c) * ANG(0, ang, 0)
		local _, TC = Kit.Frame(frame)
		for _, x in { -9, 9 } do
			P(a, TC(x, 10, -66), V3(3, 20, 3), RGB(40, 38, 48), M.Metal)
			P(a, TC(x, 10, -64.4), V3(0.5, 20, 0.3), CORNER_COLORS[side], M.Neon, glow)
		end
		P(a, TC(0, 21, -66), V3(21, 3, 3), RGB(40, 38, 48), M.Metal)
		Kit.Sign(a, TC(0, 21, -64.4) * ANG(0, rad(180), 0), V3(18, 2.6, 0.2), side == 1 and "RED CORNER" or "BLUE CORNER", CORNER_COLORS[side], { Color = RGB(10, 8, 12) })
		-- the tunnel itself, running out under the stands
		P(a, TC(0, 9, -100), V3(18, 1, 66), RGB(24, 22, 28), M.Concrete) -- roof
		for _, x in { -9.5, 9.5 } do
			P(a, TC(x, 4, -100), V3(1, 10, 66), RGB(30, 28, 34), M.Concrete)
		end
		for z = -72, -128, -14 do
			local lamp = P(a, TC(0, 8.3, z), V3(3, 0.3, 1), CORNER_COLORS[side], M.Neon, glow)
			Kit.Light(lamp, CORNER_COLORS[side], 1.4, 14)
		end
	end

	-- OVER THE RING: the jumbotron (four screens), the scoreboard ring, the spotlights
	local jumbo = c + V3(0, core.FloorY - c.Y + 40, 0)
	P(a, CF(jumbo), V3(26, 14, 26), RGB(16, 15, 20), M.Metal, { Name = "Jumbotron" })
	for k = 0, 3 do
		board(a, CF(jumbo) * ANG(0, rad(k * 90), 0) * CF(0, 0, -13.4), Vector2.new(24, 12), GOLD)
	end
	for _, x in { -10, 10 } do
		cyl(a, jumbo + V3(x, 7, 0), c + V3(x, roofY, 0), 0.6, RGB(60, 58, 66), M.Metal)
	end
	Kit.Ring(a, CF(jumbo + V3(0, -9, 0)), 16, 1.6, 0.6, 40, RGB(255, 60, 70), M.Neon, glow)
	-- the moving spotlights: twelve heads on the roof ring sweeping the ring
	for k = 0, 11 do
		local angle = rad(k * 30)
		local at = c + V3(sin(angle) * 30, roofY - 2, cos(angle) * 30)
		local head = Kit.Model("Spotlight", a)
		local aim = CFrame.lookAt(at, c + V3(0, core.FloorY - c.Y, 0))
		P(head, aim * CF(0, 0, 1.4), V3(3.4, 3.4, 4), RGB(30, 30, 36), M.Metal)
		local lens = P(head, aim * CF(0, 0, -0.65), V3(3, 3, 0.2), RGB(255, 245, 230), M.Neon, glow)
		Kit.Light(lens, k % 3 == 0 and RGB(255, 120, 130) or RGB(255, 240, 220), 4, 90, { Kind = "SpotLight", Face = Enum.NormalId.Front, Angle = 18 })
		head.WorldPivot = aim
		Kit.Tag(head, "WSwing", { Axis = k % 2 == 0 and "X" or "Y", Angle = 9, Speed = 0.5 + (k % 4) * 0.12 })
	end
	local fill = P(a, CF(jumbo + V3(0, -12, 0)), V3(1, 1, 1), Color3.new(), M.SmoothPlastic, { Transparency = 1, NoCollide = true, Shadow = false })
	Kit.Light(fill, RGB(220, 210, 255), 1.4, 80)
	-- smoke machines at the ring's corners
	for _, corner in core.Corners do
		local out = corner * 1.4
		Kit.Emitter(a, CF(c + out + V3(0, 0.5, 0)), V3(3, 1, 3), Kit.TEX.Smoke, {
			Color = ColorSequence.new(RGB(150, 140, 180)),
			Size = NumberSequence.new(4, 14),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.82), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(5, 8),
			Rate = 4,
			Speed = NumberRange.new(1, 3),
			SpreadAngle = Vector2.new(60, 60),
		})
	end
	-- championship banners down from the roof, and the turning championship display
	for k = 0, 7 do
		local angle = rad(k * 45 + 22.5)
		local at = c + V3(sin(angle) * 100, roofY - 14, cos(angle) * 100)
		local banner = Kit.Sign(a, CFrame.lookAt(at, V3(c.X, at.Y, c.Z)), V3(8, 20, 0.3), k % 2 == 0 and "CHAMPIONSHIP\nSERIES" or "THE\nCOLOSSUS", k % 2 == 0 and GOLD or RGB(255, 80, 90), { Color = RGB(30, 12, 18) })
		banner.CanCollide = false
		Kit.Tag(banner, "WSwing", { Axis = "X", Angle = 2, Speed = 0.4 })
	end
	local display = Kit.Model("ChampionshipDisplay", a)
	local dc = c + V3(0, core.FloorY - c.Y + 60, 0)
	Kit.Ring(display, CF(dc) * ANG(rad(90), 0, 0), 9, 1, 1.4, 36, GOLD, M.Neon, glow)
	ball(display, dc, 6, GOLD, M.Metal)
	disc(display, CF(dc + V3(0, -4, 0)), 6, 1, GOLD, M.Metal)
	display.WorldPivot = CF(dc)
	Kit.Tag(display, "WSpin", { Axis = "Y", Speed = 0.5 })
	-- the overhead scoreboards on the roof ring, facing the stands
	for k = 0, 3 do
		board(a, CF(c + V3(0, roofY - 10, 0)) * ANG(0, rad(k * 90 + 45), 0) * CF(0, 0, -128) * ANG(0, pi, 0), Vector2.new(30, 12), RGB(255, 60, 70))
	end
	return core
end

------------------------------------------------------------------------------------------
-- 2. THE UNDERGROUND PIT
------------------------------------------------------------------------------------------
local function undergroundPit(a: Model, c: Vector3, rng: Random)
	local core = ring(a, c, { Canvas = RGB(52, 48, 44), Apron = RGB(40, 36, 32), Rope = RGB(160, 30, 30), Line = RGB(120, 30, 30), Cage = true, CanvasMaterial = M.Concrete })
	local CONCRETE, DARK, RUST = RGB(58, 56, 58), RGB(30, 28, 30), RGB(110, 62, 40)
	local room, ceiling = 56, 26
	P(a, CF(c + V3(0, -0.5, 0)), V3(room * 2, 1, room * 2), CONCRETE, M.Concrete, { Name = "PitFloor" })
	for _, side in { { V3(room, ceiling / 2, 0), V3(2, ceiling, room * 2) }, { V3(-room, ceiling / 2, 0), V3(2, ceiling, room * 2) }, { V3(0, ceiling / 2, room), V3(room * 2, ceiling, 2) }, { V3(0, ceiling / 2, -room), V3(room * 2, ceiling, 2) } } do
		P(a, CF(c + side[1]), side[2], RGB(48, 46, 48), M.Concrete, { Name = "PitWall" })
	end
	P(a, CF(c + V3(0, ceiling, 0)), V3(room * 2, 2, room * 2), DARK, M.Concrete, { Name = "PitCeiling" })
	-- the tunnel in (behind the red corner): a dark corridor out through the wall
	P(a, CF(c + V3(-room, 6, room * 0.4)), V3(3, 12, 14), RGB(10, 9, 10), M.Concrete, { Name = "TunnelMouth" })

	-- rusty support beams and the girders across the ceiling
	for _, x in { -40, -14, 14, 40 } do
		for _, z in { -40, 40 } do
			P(a, CF(c + V3(x, ceiling / 2, z)), V3(2.4, ceiling, 2.4), RUST, M.CorrodedMetal)
		end
		P(a, CF(c + V3(x, ceiling - 1.5, 0)), V3(2, 2.4, room * 2), RUST, M.CorrodedMetal)
	end
	-- exposed cables sagging between the girders, chains hanging down
	for k = 1, 8 do
		local x1, x2 = rng:NextNumber(-50, 50), rng:NextNumber(-50, 50)
		local z = rng:NextNumber(-50, 50)
		Kit.Cable(a, c + V3(x1, ceiling - 2.5, z), c + V3(x2, ceiling - 2.5, z + rng:NextNumber(-10, 10)), rng:NextNumber(2, 5), 0.25, RGB(20, 20, 20), M.Rubber)
	end
	for k = 1, 10 do
		local x, z = rng:NextNumber(-48, 48), rng:NextNumber(-48, 48)
		if math.abs(x) > 30 or math.abs(z) > 30 then
			local chain = Kit.Model("Chain", a)
			local length = rng:NextNumber(5, 12)
			for i = 0, math.floor(length) do
				P(chain, CF(c + V3(x, ceiling - 1 - i, z)) * ANG(0, rad(i * 90), 0), V3(0.3, 0.9, 0.6), RGB(80, 78, 72), M.Metal, glow)
			end
			chain.WorldPivot = CF(c + V3(x, ceiling - 1, z))
			Kit.Tag(chain, "WSwing", { Axis = "X", Angle = 4, Speed = rng:NextNumber(0.6, 1.2) })
		end
	end
	-- the overhead light: one hard lamp over the cage, flickering, and neon along the walls
	local lamp = P(a, CF(c + V3(0, ceiling - 4, 0)), V3(8, 0.6, 8), RGB(255, 245, 225), M.Neon, glow)
	Kit.Tag(Kit.Light(lamp, RGB(255, 235, 210), 4, 50, { Kind = "SpotLight", Face = Enum.NormalId.Bottom, Angle = 80 }), "WFlicker", { Min = 3, Max = 4.4, Speed = 3 })
	P(a, CF(c + V3(0, ceiling - 2, 0)), V3(9, 3, 9), DARK, M.Metal)
	for _, wall in { { V3(room - 1.2, 18, 0), V3(0.3, 0.5, room * 1.6) }, { V3(-room + 1.2, 18, 0), V3(0.3, 0.5, room * 1.6) }, { V3(0, 18, room - 1.2), V3(room * 1.6, 0.5, 0.3) } } do
		local strip = P(a, CF(c + wall[1]), wall[2], rng:NextNumber() < 0.5 and RGB(255, 40, 120) or RGB(40, 220, 255), M.Neon, glow)
		Kit.Tag(strip, "WFlicker", { Min = 0, Max = 0.8, Speed = rng:NextNumber(2, 5) })
		Kit.Light(strip, strip.Color, 0.8, 22)
	end
	-- old industrial fans in the walls
	for _, spot in { V3(room - 1.5, 14, -30), V3(-room + 1.5, 14, 30) } do
		local face = CFrame.lookAt(c + spot, c + V3(0, spot.Y, spot.Z))
		disc(a, face * ANG(rad(90), 0, 0), 10, 1, DARK, M.Metal)
		local blades = Kit.Model("Fan", a)
		for k = 0, 3 do
			P(blades, face * CF(0, 0, -0.8) * ANG(0, 0, rad(k * 90)) * CF(0, 2.2, 0), V3(1.6, 4.2, 0.2), RGB(90, 86, 80), M.Metal, glow)
		end
		blades.WorldPivot = face * CF(0, 0, -0.8)
		Kit.Tag(blades, "WSpin", { Axis = "Z", Speed = 3 })
	end
	-- graffiti, the champions' posters, the metal fencing
	local TAGS = { { "NO RULES", RGB(255, 60, 140) }, { "IRONJAW WAS HERE", RGB(120, 255, 120) }, { "BITE BACK", RGB(255, 200, 40) }, { "PIT LIFE", RGB(80, 200, 255) }, { "DOWN = OUT", RGB(255, 90, 60) } }
	for i, tag in TAGS do
		local onLeft = i % 2 == 0
		local x = onLeft and -room + 1.05 or room - 1.05
		local cf = CFrame.lookAt(c + V3(x, rng:NextNumber(6, 13), rng:NextNumber(-40, 40)), c + V3(0, 8, 0) * V3(1, 0, 1) + V3(0, 8, 0)) * ANG(0, 0, rad(rng:NextNumber(-12, 12)))
		local sign = Kit.Sign(a, cf, V3(rng:NextNumber(12, 18), 4, 0.1), tag[1], tag[2], { Color = RGB(48, 46, 48), Font = Enum.Font.Bangers })
		sign.CanCollide = false
	end
	local LEGENDS = { "IRONJAW · 31-0", "MOTHER MANDIBLE", "KID CHROME", "THE GRAVE BARON" }
	for i, name in LEGENDS do
		local x = -36 + (i - 1) * 24
		Kit.Sign(a, CF(c + V3(x, 11, -room + 1.1)) * ANG(0, pi, 0), V3(8, 10, 0.2), "CHAMPION\n" .. name, RGB(255, 210, 120), { Color = RGB(60, 30, 26), Font = Enum.Font.GothamBold })
	end
	for _, z in { -36, 36 } do
		P(a, CF(c + V3(0, 3.5, z)), V3(room * 1.5, 7, 0.4), RGB(90, 90, 92), M.DiamondPlate, { Transparency = 0.35, Name = "Fence" })
	end
	-- the crowd, pressed right up against the cage on three sides
	for side = 0, 2 do
		local frame = CF(c) * ANG(0, rad(side * 90 + 90), 0)
		local section = Kit.Model("Crowd", a)
		for row = 0, 2 do
			for x = -22, 22, 3.2 do
				if rng:NextNumber() < 0.8 then
					local spot = frame * CF(x + rng:NextNumber(-0.7, 0.7), 0, -(UG.RingHalf + 8 + row * 3.2)) * ANG(0, rad(180 + rng:NextNumber(-20, 20)), 0)
					fan(section, spot, rng, rng:NextNumber() < 0.4)
				end
			end
		end
		section.WorldPivot = frame
		Kit.Tag(section, "WBob", { Amp = 0.35, Speed = 6 })
	end
	-- haze and dust in the air
	Kit.Emitter(a, CF(c + V3(0, 8, 0)), V3(room * 1.6, 6, room * 1.6), Kit.TEX.Smoke, {
		Color = ColorSequence.new(RGB(140, 125, 110)),
		Size = NumberSequence.new(8, 16),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.88), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(8, 12),
		Rate = 6,
		Speed = NumberRange.new(0.2, 0.6),
	})
	Kit.Emitter(a, CF(c + V3(0, 12, 0)), V3(room * 1.4, 10, room * 1.4), Kit.TEX.Spark, Kit.MotesFX(RGB(220, 200, 170), 18, 0.2, 0.12))
	-- the fight's board over the door
	board(a, CF(c + V3(0, 20, room - 1.3)), Vector2.new(24, 8), RGB(255, 60, 140))
	return core
end

------------------------------------------------------------------------------------------
-- 3. IRONWORKS FURNACE
------------------------------------------------------------------------------------------
local function ironworksFurnace(a: Model, c: Vector3, rng: Random)
	local core = ring(a, c, { Canvas = RGB(70, 66, 62), Apron = RGB(40, 38, 36), Rope = RGB(255, 140, 40), Line = RGB(220, 110, 30), CanvasMaterial = M.DiamondPlate })
	local STEEL, DARK, RUST, MOLTEN = RGB(72, 70, 72), RGB(28, 26, 26), RGB(110, 62, 40), RGB(255, 120, 30)
	local hall, height = 110, 70
	P(a, CF(c + V3(0, -0.5, 0)), V3(hall * 2, 1, hall * 2), RGB(56, 54, 54), M.DiamondPlate, { Name = "FactoryFloor" })
	for _, side in { { V3(hall, height / 2, 0), V3(2, height, hall * 2) }, { V3(-hall, height / 2, 0), V3(2, height, hall * 2) }, { V3(0, height / 2, hall), V3(hall * 2, height, 2) }, { V3(0, height / 2, -hall), V3(hall * 2, height, 2) } } do
		P(a, CF(c + side[1]), side[2], RGB(44, 40, 38), M.CorrodedMetal, { Name = "FactoryWall" })
	end
	P(a, CF(c + V3(0, height, 0)), V3(hall * 2, 2, hall * 2), DARK, M.Metal, { Name = "FactoryRoof" })
	-- the steel frame: columns and roof trusses
	for x = -hall + 20, hall - 20, 40 do
		for _, z in { -hall + 8, hall - 8 } do
			P(a, CF(c + V3(x, height / 2, z)), V3(3, height, 3), STEEL, M.Metal)
		end
		Kit.Rod(a, c + V3(x, height - 4, -hall), c + V3(x, height - 4, hall), 2, 4, STEEL, M.DiamondPlate)
	end

	-- THE FURNACES along the back wall: huge, glowing, roaring
	-- (two each side: the middle of the wall is the big screen and the venue sign)
	for _, k in { -2, -1, 1, 2 } do
		local base = c + V3(k * 36, 0, -hall + 18)
		cyl(a, base, base + V3(0, 40, 0), 22, RUST, M.CorrodedMetal)
		cyl(a, base + V3(0, 40, 0), base + V3(0, 64, 0), 8, DARK, M.Metal)
		local mouth = P(a, CF(base + V3(0, 9, 10.6)), V3(10, 10, 0.6), MOLTEN, M.Neon, glow)
		Kit.Light(mouth, RGB(255, 140, 50), 3, 40)
		Kit.Tag(mouth, "WPulse", { Min = 0, Max = 0.35, Speed = 1.5 + k * 0.2 })
		Kit.Emitter(a, CF(base + V3(0, 9, 11)), V3(8, 6, 1), Kit.TEX.Fire, Kit.FireFX(30, 3))
		Kit.Emitter(a, CF(base + V3(0, 64, 0)), V3(5, 1, 5), Kit.TEX.Smoke, Kit.SmokeFX(RGB(60, 50, 46), 4, 6))
	end
	-- molten metal behind the rails, both sides: a channel of glowing slag
	for _, s in { -1, 1 } do
		local channel = P(a, CF(c + V3(s * 82, 0.2, 0)), V3(18, 0.6, hall * 1.6), MOLTEN, M.CrackedLava, { Name = "MoltenChannel" })
		Kit.Light(channel, RGB(255, 120, 40), 2, 30)
		for z = -hall + 20, hall - 20, 6 do
			cyl(a, c + V3(s * 72, 0, z), c + V3(s * 72, 4, z), 0.4, RGB(240, 190, 40), M.Metal)
		end
		cyl(a, c + V3(s * 72, 4, -hall + 20), c + V3(s * 72, 4, hall - 20), 0.4, RGB(240, 190, 40), M.Metal)
		Kit.Emitter(a, CF(c + V3(s * 82, 1, 0)), V3(16, 1, hall * 1.4), Kit.TEX.Spark, Kit.SparkFX(RGB(255, 160, 60), 20))
	end

	-- the JIB CRANE: a column by the ring, its arm swinging over the floor with a hook
	local craneBase = c + V3(-48, 0, 44)
	cyl(a, craneBase, craneBase + V3(0, 46, 0), 3, RGB(240, 190, 40), M.Metal)
	local jib = Kit.Model("Crane", a)
	local pivot = CF(craneBase + V3(0, 46, 0))
	P(jib, pivot * CF(0, 0, -20), V3(2.4, 3, 42), RGB(240, 190, 40), M.Metal)
	P(jib, pivot * CF(0, 0, 4), V3(4, 4, 6), DARK, M.Metal) -- counterweight
	cyl(jib, (pivot * CF(0, -1, -36)).Position, (pivot * CF(0, -18, -36)).Position, 0.3, RGB(30, 30, 30), M.Metal, glow)
	P(jib, pivot * CF(0, -19, -36), V3(3, 2, 3), RGB(60, 58, 60), M.Metal, glow)
	jib.WorldPivot = pivot
	Kit.Tag(jib, "WSwing", { Axis = "Y", Angle = 50, Speed = 0.18 })

	-- CONVEYOR BELTS carrying scrap past the ring, two of them
	for _, x in { 52, 62 } do
		local belt = Kit.Model("Conveyor", a)
		P(a, CF(c + V3(x, 1.2, 0)), V3(7, 2.4, 140), DARK, M.Metal)
		for z = -70, 70, 2 do
			P(belt, CFrame.lookAt(c + V3(x, 2.55, z), c + V3(x, 2.55, z + 10)), V3(6.4, 0.3, 1.4), RGB(36, 34, 34), M.Fabric, glow)
		end
		Kit.Tag(belt, "WConveyor", { Speed = 5, Spacing = 2 })
		for z = -60, 60, 24 do
			P(a, CF(c + V3(x, 4, z + rng:NextNumber(-4, 4))) * ANG(rad(rng:NextNumber(0, 40)), rad(rng:NextNumber(0, 90)), 0), V3(rng:NextNumber(2, 4), rng:NextNumber(1.5, 3), rng:NextNumber(2, 4)), RUST, M.CorrodedMetal, glow)
		end
	end
	-- giant fans in the end walls
	for _, s in { -1, 1 } do
		local face = CFrame.lookAt(c + V3(s * (hall - 1.6), 34, 40), c + V3(0, 34, 40))
		disc(a, face * ANG(rad(90), 0, 0), 30, 2, DARK, M.Metal)
		local blades = Kit.Model("GiantFan", a)
		for k = 0, 4 do
			P(blades, face * CF(0, 0, -1.4) * ANG(0, 0, rad(k * 72)) * CF(0, 6.5, 0), V3(4, 12, 0.4), STEEL, M.Metal, glow)
		end
		blades.WorldPivot = face * CF(0, 0, -1.4)
		Kit.Tag(blades, "WSpin", { Axis = "Z", Speed = 1.4 * s })
	end
	-- hydraulic rams pumping, welding sparks spitting
	for k = 1, 4 do
		local at = c + V3(rng:NextNumber(-60, 60), 0, hall - 26 + rng:NextNumber(-6, 6))
		P(a, CF(at + V3(0, 4, 0)), V3(8, 8, 8), STEEL, M.Metal)
		local ram = Kit.Model("Ram", a)
		cyl(ram, at + V3(0, 8, 0), at + V3(0, 18, 0), 2.4, RGB(200, 200, 205), M.Metal)
		P(ram, CF(at + V3(0, 18.5, 0)), V3(9, 1.6, 9), RGB(240, 190, 40), M.Metal)
		ram.WorldPivot = CF(at + V3(0, 13, 0))
		Kit.Tag(ram, "WBob", { Amp = 3, Speed = 1.2 + k * 0.3 })
	end
	for k = 1, 6 do
		local at = c + V3(rng:NextNumber(-90, 90), rng:NextNumber(6, 20), rng:NextNumber(-90, 90))
		if math.abs(at.X - c.X) > 40 or math.abs(at.Z - c.Z) > 40 then
			local spark = P(a, CF(at), V3(0.6, 0.6, 0.6), RGB(255, 220, 160), M.Neon, glow)
			Kit.Tag(Kit.Light(spark, RGB(180, 220, 255), 2, 16), "WFlicker", { Min = 0, Max = 3, Speed = 8 })
			Kit.Emitter(a, CF(at), V3(0.5, 0.5, 0.5), Kit.TEX.Spark, Kit.SparkFX(RGB(255, 220, 140), 40))
		end
	end
	-- industrial lights hanging over the ring, and the board above the furnaces
	for _, p in { V3(-16, 0, -16), V3(16, 0, -16), V3(-16, 0, 16), V3(16, 0, 16) } do
		local at = c + p + V3(0, 34, 0)
		cyl(a, at, at + V3(0, height - 34, 0), 0.3, RGB(30, 30, 30), M.Metal)
		P(a, CF(at), V3(5, 1.4, 5), DARK, M.Metal)
		local bulb = P(a, CF(at + V3(0, -1, 0)), V3(3, 0.4, 3), RGB(255, 220, 170), M.Neon, glow)
		Kit.Light(bulb, RGB(255, 210, 160), 3.4, 60, { Kind = "SpotLight", Face = Enum.NormalId.Bottom, Angle = 70 })
	end
	board(a, CF(c + V3(0, 46, -hall + 2.4)) * ANG(0, pi, 0), Vector2.new(40, 12), MOLTEN)
	board(a, CF(c + V3(0, 30, hall - 2.4)), Vector2.new(30, 10), MOLTEN)
	Kit.Sign(a, CF(c + V3(0, 58, -hall + 2.2)) * ANG(0, pi, 0), V3(60, 6, 0.4), "IRONWORKS FURNACE", MOLTEN, { Color = RGB(20, 14, 10) })
	return core
end

------------------------------------------------------------------------------------------
-- (the newer venues measure angles round the ring as 0 = +X, 90 = +Z. The red and blue
-- corners' walk-outs run out along their diagonals, 135 and 315, and the spectators' box
-- stands along 45: scenery keeps clear of all three)
------------------------------------------------------------------------------------------
local LANES = { { 135, 22 }, { 315, 22 }, { 45, 14 } }

local function polar(c: Vector3, deg: number, r: number, y: number?): Vector3
	return c + V3(cos(rad(deg)) * r, y or 0, sin(rad(deg)) * r)
end

local function clearOfLanes(deg: number, extra: number?): boolean
	for _, lane in LANES do
		if math.abs(((deg - lane[1]) + 180) % 360 - 180) < lane[2] + (extra or 0) then
			return false
		end
	end
	return true
end

-- at `deg`, `r` out and `y` up, facing the middle (-Z toward the ring, +X to its right)
local function facing(c: Vector3, deg: number, r: number, y: number): CFrame
	local p = polar(c, deg, r, y)
	return CFrame.lookAt(p, V3(c.X, p.Y, c.Z))
end

-- the same, turned so +X points out from the middle (for radial blocks)
local function radial(c: Vector3, deg: number, r: number, y: number): CFrame
	return CF(polar(c, deg, r, y)) * ANG(0, -rad(deg), 0)
end

------------------------------------------------------------------------------------------
-- 4. STORMBREAK SUMMIT
------------------------------------------------------------------------------------------
local function stormbreakSummit(a: Model, c: Vector3, rng: Random)
	local core = ring(a, c, { Canvas = RGB(34, 38, 56), Apron = RGB(24, 26, 36), Rope = RGB(120, 200, 255), Line = RGB(150, 110, 255) })
	local STEEL, DARK, ROCK, COPPER = RGB(72, 76, 88), RGB(30, 32, 40), RGB(50, 48, 58), RGB(180, 110, 66)
	local CYAN, VIOLET = RGB(110, 220, 255), RGB(170, 110, 255)
	local R = 62 -- the deck's radius
	local WIND = V3(1, 0, 0.3).Unit -- the gale: the rain, the mist, the grit all go with it

	-- THE PLATFORM: a reinforced steel deck bolted onto the top of the peak, a hazard band and
	-- plate seams on it, a rail round the edge (and an invisible wall past that: nobody goes over)
	disc(a, CF(c + V3(0, -1.5, 0)), R * 2, 3, STEEL, M.DiamondPlate, { Name = "SummitDeck" })
	Kit.Ring(a, CF(c + V3(0, -1.6, 0)), R + 0.7, 3.8, 1.4, 64, DARK, M.Metal)
	Kit.Ring(a, CF(c + V3(0, 0.03, 0)), R - 3.5, 0.06, 1.6, 80, function(i)
		return i % 2 == 0 and RGB(235, 185, 40) or RGB(22, 22, 26)
	end, M.SmoothPlastic, glow)
	for _, r in { 40, 51 } do
		Kit.Ring(a, CF(c + V3(0, 0.02, 0)), r, 0.05, 0.3, 56, DARK, M.SmoothPlastic, glow)
	end
	for k = 0, 15 do
		local deg = k * 22.5 + 11.25
		rod(a, polar(c, deg, 36, 0.03), polar(c, deg, R - 4.5, 0.03), 0.3, 0.05, DARK, M.SmoothPlastic, glow)
	end
	-- (the rail and the wall open where the two gangways come in, behind the red and blue
	-- corners)
	local function onGangway(deg: number, half: number): boolean
		for _, lane in { 135, 315 } do
			if math.abs(((deg - lane) + 180) % 360 - 180) < half then
				return true
			end
		end
		return false
	end
	for k = 0, 47 do
		local deg, nextDeg = k * 7.5, (k + 1) * 7.5
		if not onGangway(deg, 8) then
			local p = polar(c, deg, R - 1, 0)
			cyl(a, p, p + V3(0, 4.2, 0), 0.45, STEEL, M.Metal)
			if not onGangway(nextDeg, 8) then
				local q = polar(c, nextDeg, R - 1, 0)
				cyl(a, p + V3(0, 2.2, 0), q + V3(0, 2.2, 0), 0.3, STEEL, M.Metal)
				cyl(a, p + V3(0, 4.25, 0), q + V3(0, 4.25, 0), 0.45, CYAN, M.Neon, glow)
			end
		end
	end
	local invisible = { Transparency = 1, Shadow = false, Name = "SummitWall" }
	for k = 0, 39 do
		local deg = k * 9
		if not onGangway(deg, 9) then
			P(a, radial(c, deg, R + 2, 12), V3(1, 26, 11), Color3.new(), M.SmoothPlastic, invisible)
		end
	end
	-- THE GANGWAYS: the fighters ride up the mountain in storm lifts and walk out along these
	for side, deg in { 135, 315 } do
		local color = CORNER_COLORS[side]
		local across = V3(-sin(rad(deg)), 0, cos(rad(deg)))
		rod(a, polar(c, deg, R - 3, -1.5), polar(c, deg, 90, -1.5), 10, 3, STEEL, M.DiamondPlate, { Name = "Gangway" })
		for _, s in { -1, 1 } do
			local edge = across * s * 5.2
			for r = 64, 88, 6 do
				local p = polar(c, deg, r, 0) + edge
				cyl(a, p, p + V3(0, 4.2, 0), 0.4, STEEL, M.Metal)
			end
			rod(a, polar(c, deg, 64, 2.2) + edge, polar(c, deg, 88, 2.2) + edge, 0.3, 0.3, STEEL, M.Metal)
			rod(a, polar(c, deg, 64, 4.25) + edge, polar(c, deg, 88, 4.25) + edge, 0.4, 0.4, color, M.Neon, glow)
			rod(a, polar(c, deg, 63, 12) + across * s * 5.8, polar(c, deg, 98, 12) + across * s * 5.8, 1, 26, Color3.new(), M.SmoothPlastic, invisible)
			rod(a, polar(c, deg, 84, -2.5) + edge * 0.8, polar(c, deg, 36, -34), 1, 1, DARK, M.Metal)
		end
		-- the lift at the end: a steel cage on rails running down the cliff
		local F = facing(c, deg, 94, 0)
		local L, C = Kit.Frame(F)
		P(a, C(0, -0.75, 0), V3(12, 1.5, 10), DARK, M.DiamondPlate)
		for _, x in { -5.6, 5.6 } do
			for _, z in { -4.6, 4.6 } do
				cyl(a, L(x, 0, z), L(x, 13, z), 0.6, STEEL, M.Metal)
			end
			rod(a, L(x * 1.15, 13, 5.6), L(x * 1.15, -120, 5.6), 0.8, 0.8, DARK, M.Metal)
		end
		P(a, C(0, 13.4, 0), V3(12.6, 0.8, 10.6), DARK, M.Metal)
		P(a, C(0, 12.8, -5.1), V3(11, 0.3, 0.3), color, M.Neon, glow)
		P(a, C(0, 6.5, 4.9), V3(11, 13, 0.3), RGB(150, 180, 220), M.Glass, { Transparency = 0.6 })
		Kit.Sign(a, C(0, 15.6, -5.2), V3(12, 2.2, 0.3), side == 1 and "RED CORNER" or "BLUE CORNER", color, { Color = RGB(12, 12, 20) })
		local light = P(a, C(0, 12.6, 0), V3(4, 0.3, 4), RGB(235, 240, 255), M.Neon, glow)
		Kit.Light(light, color, 1.4, 18)
	end
	-- under the deck: radial girders, and struts down onto the rock
	for k = 0, 11 do
		local deg = k * 30
		rod(a, polar(c, deg, 6, -4.5), polar(c, deg, R - 1.5, -4.5), 1.6, 3, DARK, M.Metal)
		rod(a, polar(c, deg + 15, 16, -30), polar(c, deg + 15, R - 5, -3.4), 1.3, 1.3, STEEL, M.Metal)
	end
	Kit.Ring(a, CF(c + V3(0, -4.5, 0)), 36, 3, 1.6, 36, DARK, M.Metal)

	-- THE PEAK: the rock the deck sits on, plunging away into the cloud below
	for _, rock in {
		{ V3(0, -11, 0), V3(76, 18, 72) },
		{ V3(2, -30, -1), V3(66, 38, 60) },
		{ V3(-3, -62, 3), V3(52, 54, 48) },
		{ V3(4, -102, -2), V3(38, 60, 34) },
		{ V3(-2, -144, 1), V3(24, 56, 22) },
	} do
		Kit.Ellipsoid(a, CF(c + rock[1]) * ANG(0, rng:NextNumber(0, pi), 0), rock[2], ROCK, M.Slate)
	end
	for _ = 1, 18 do
		local deg = rng:NextNumber(0, 360)
		local y = rng:NextNumber(-90, -14)
		local r = 30 * math.clamp(1 + y / 160, 0.35, 1) + rng:NextNumber(-3, 2)
		local size = V3(rng:NextNumber(5, 10), rng:NextNumber(14, 34), rng:NextNumber(5, 12))
		P(a, radial(c, deg, r, y) * ANG(rad(rng:NextNumber(-10, 10)), 0, rad(rng:NextNumber(-25, 25))), size, rng:NextNumber() < 0.5 and ROCK or RGB(62, 60, 70), M.Slate)
	end

	-- THE LIGHTNING MASTS: four lattice towers at the deck's edge, copper rods crackling on
	-- top, a floodlight on each (blue and violet) aimed into the ring
	local function mast(deg: number, color: Color3)
		local base = polar(c, deg, 56, 0)
		local H = 44
		P(a, radial(c, deg, 56, 0.3), V3(8, 0.6, 8), DARK, M.Metal)
		local legs = {}
		for k = 0, 2 do
			local ang = rad(deg + k * 120)
			local out = V3(cos(ang), 0, sin(ang))
			legs[k + 1] = { base + out * 3.2, base + out * 0.8 + V3(0, H, 0) }
			cyl(a, legs[k + 1][1], legs[k + 1][2], 0.7, STEEL, M.Metal)
		end
		local function leg(k: number, t: number): Vector3
			return legs[k][1]:Lerp(legs[k][2], t)
		end
		for h = 5, H - 3, 7.5 do
			local t, t2 = h / H, math.min((h + 7.5) / H, 1)
			for k = 1, 3 do
				local n = k % 3 + 1
				cyl(a, leg(k, t), leg(n, t), 0.3, DARK, M.Metal, glow)
				cyl(a, leg(k, t), leg(n, t2), 0.22, DARK, M.Metal, glow)
			end
		end
		local top = base + V3(0, H, 0)
		disc(a, CF(top), 3.4, 0.8, DARK, M.Metal)
		cyl(a, top, top + V3(0, 11, 0), 0.5, COPPER, M.Metal)
		for k = 1, 3 do
			disc(a, CF(top + V3(0, 1.4 + k * 1.3, 0)), 2.2 - k * 0.3, 0.4, RGB(222, 226, 234), M.SmoothPlastic, glow)
		end
		local tip = ball(a, top + V3(0, 11.4, 0), 1.3, color, M.Neon, glow)
		Kit.Tag(Kit.Light(tip, color, 2, 28), "WFlicker", { Min = 0.2, Max = 3.4, Speed = 5 })
		Kit.Emitter(a, CF(top + V3(0, 11.4, 0)), V3(1, 1, 1), Kit.TEX.Spark, {
			Color = ColorSequence.new(RGB(230, 245, 255), color),
			LightEmission = 1,
			LightInfluence = 0,
			Size = NumberSequence.new(0.35, 0),
			Lifetime = NumberRange.new(0.08, 0.22),
			Rate = 26,
			Speed = NumberRange.new(5, 14),
			SpreadAngle = Vector2.new(180, 180),
		})
		-- (the floodlight within a light's 60-stud reach of the far side of the ring)
		local at = base + V3(0, 24, 0) - (base - c).Unit * 2.6
		local aim = CFrame.lookAt(at, c + V3(0, APRON + 2, 0))
		P(a, aim * CF(0, 0, 1.2), V3(3, 3, 3.4), DARK, M.Metal)
		local lens = P(a, aim * CF(0, 0, -0.55), V3(2.6, 2.6, 0.2), RGB(235, 245, 255), M.Neon, glow)
		Kit.Light(lens, color, 3.2, 60, { Kind = "SpotLight", Face = Enum.NormalId.Front, Angle = 40 })
	end
	for k, deg in { 0, 90, 180, 270 } do
		mast(deg, k % 2 == 1 and CYAN or VIOLET)
	end
	-- the fight's boards, bracketed to two of the masts
	for _, deg in { 0, 180 } do
		local cf = facing(c, deg, 52.6, 22)
		board(a, cf, Vector2.new(22, 9), CYAN)
		local L = Kit.Frame(cf)
		for _, x in { -5, 5 } do
			rod(a, L(x, 2, 0.4), polar(c, deg, 56, 24), 0.5, 0.5, DARK, M.Metal)
		end
	end
	-- a cold white fill from high over the ring (the house light: the fight stays readable)
	local fill = P(a, CF(c + V3(0, 44, 0)), V3(1, 1, 1), Color3.new(), M.SmoothPlastic, { Transparency = 1, NoCollide = true, Shadow = false, Name = "StormFill" })
	Kit.Light(fill, RGB(190, 205, 255), 1.1, 60)

	-- STORM CRYSTALS: charged clusters round the deck's edge, more drifting round the peak
	local function crystal(into: Instance, at: CFrame, scale: number, color: Color3, solid: boolean)
		local core
		for k = 1, 5 do
			local main = k == 1
			local h = (main and 9 or rng:NextNumber(3.5, 6.5)) * scale
			local w = (main and 2.2 or rng:NextNumber(1, 1.7)) * scale
			local yaw = main and rng:NextNumber(0, 360) or k * 72 + rng:NextNumber(-20, 20)
			local tilt = main and rng:NextNumber(-6, 6) or rng:NextNumber(20, 40)
			local cf = at * ANG(0, rad(yaw), 0) * ANG(0, 0, rad(tilt)) * CF(0, h / 2 - 0.6 * scale, 0) * ANG(0, rad(45), 0)
			P(into, cf, V3(w, h, w), color, M.Glass, { Transparency = 0.3, Reflect = 0.15, Shadow = false, NoCollide = not solid })
			local inner = P(into, cf, V3(w * 0.4, h * 0.86, w * 0.4), color, M.Neon, glow)
			core = core or inner
		end
		return core
	end
	for i, deg in { 24, 66, 158, 204, 246, 292 } do
		local at = polar(c, deg, 55, 0)
		local color = i % 2 == 0 and CYAN or VIOLET
		disc(a, CF(at + V3(0, 0.3, 0)), 6, 0.6, DARK, M.Metal)
		local core = crystal(a, CF(at), 1, color, true)
		Kit.Tag(Kit.Light(core, color, 1.6, 18), "WPulse", { Min = 0.8, Max = 2.2, Speed = 1.2 + i * 0.1 })
		Kit.Emitter(a, CF(at + V3(0, 4, 0)), V3(3, 6, 3), Kit.TEX.Spark, Kit.MotesFX(color, 6, 1.2, 0.18))
	end
	for k = 1, 10 do
		local m = Kit.Model("FloatingCrystal", a)
		local r, deg, y = rng:NextNumber(104, 126), k * 36 + rng:NextNumber(-10, 10), rng:NextNumber(-6, 18)
		local color = k % 2 == 0 and CYAN or VIOLET
		local at = CF(polar(c, deg, r, y)) * ANG(rad(rng:NextNumber(-30, 30)), 0, rad(rng:NextNumber(-30, 30)))
		local core = crystal(m, at, rng:NextNumber(0.6, 1.1), color, false)
		Kit.Light(core, color, 1.2, 16)
		m.WorldPivot = at
		Kit.Tag(m, "WOrbit", { Center = c + V3(0, y, 0), Radius = r, Speed = rng:NextNumber(0.03, 0.05), Height = rng:NextNumber(2, 4) })
	end

	-- DEBRIS caught in the gale, circling the summit: broken rock, torn plating, girders
	for _ = 1, 26 do
		local m = Kit.Model("Debris", a)
		local r, y = rng:NextNumber(104, 160), rng:NextNumber(-14, 34)
		local at = CF(polar(c, rng:NextNumber(0, 360), r, y)) * ANG(rad(rng:NextNumber(0, 360)), rad(rng:NextNumber(0, 360)), rad(rng:NextNumber(0, 360)))
		local kind, s = rng:NextInteger(1, 4), rng:NextNumber(0.6, 1.6)
		if kind <= 2 then
			P(m, at, V3(4, 3, 3.4) * s, ROCK, M.Slate, glow)
			P(m, at * CF(1.2 * s, 0.8 * s, 0) * ANG(0.5, 0.3, 0), V3(2.6, 2, 2.4) * s, RGB(62, 60, 70), M.Slate, glow)
		elseif kind == 3 then
			P(m, at, V3(5, 0.3, 3.4) * s, STEEL, M.DiamondPlate, glow)
		else
			P(m, at, V3(1.2, 1.6, 9) * s, DARK, M.Metal, glow)
		end
		m.WorldPivot = at
		Kit.Tag(m, "WOrbit", { Center = c + V3(0, y, 0), Radius = r, Speed = rng:NextNumber(0.05, 0.11), Height = rng:NextNumber(2, 6) })
	end

	-- THE GANTRY: a stand cantilevered off the neutral corner's side, the hardiest fans in the
	-- game packed under a storm canopy, the venue's name over them
	local G = facing(c, 225, R + 11, 0)
	local L, GC = Kit.Frame(G)
	P(a, GC(0, -0.6, 0), V3(36, 1.2, 20), STEEL, M.DiamondPlate, { Name = "Gantry" })
	local crowd = Kit.Model("Crowd", a)
	for t = 0, 2 do
		local z, h = -5 + t * 5, 0.8 + t * 1.8
		P(a, GC(0, h / 2, z), V3(34, h, 5), DARK, M.Metal)
		for x = -15.5, 15.5, 2.6 do
			if rng:NextNumber() < 0.78 then
				fan(crowd, GC(x + rng:NextNumber(-0.4, 0.4), h, z + rng:NextNumber(-0.5, 0.5), 0, rng:NextNumber(-15, 15), 0), rng, rng:NextNumber() < 0.4)
			end
		end
	end
	crowd.WorldPivot = G
	Kit.Tag(crowd, "WBob", { Amp = 0.3, Speed = 5 })
	P(a, GC(0, 0.9, -9.6), V3(36, 1.8, 0.2), RGB(150, 180, 220), M.Glass, { Transparency = 0.6 })
	P(a, GC(0, 1.9, -9.6), V3(36, 0.3, 0.4), CYAN, M.Neon, glow)
	for _, x in { -17.5, 17.5 } do
		for _, z in { -9, 9 } do
			cyl(a, L(x, 0, z), L(x, z < 0 and 13.6 or 16, z), 0.7, STEEL, M.Metal)
		end
		rod(a, L(x * 0.8, -1.2, 9), polar(c, 225 + (x > 0 and -6 or 6), 34, -26), 1.2, 1.2, STEEL, M.Metal)
	end
	P(a, GC(0, 14.8, 0, 6, 0, 0), V3(37, 0.8, 21), DARK, M.Metal)
	P(a, GC(0, 13.8, -10.2), V3(37, 0.4, 0.4), VIOLET, M.Neon, glow)
	Kit.Sign(a, GC(0, 12, -10.3), V3(30, 2.8, 0.3), "STORMBREAK SUMMIT", CYAN, { Color = RGB(12, 12, 20) })
	local strip = P(a, GC(0, 13.6, 0), V3(30, 0.3, 1), RGB(210, 220, 255), M.Neon, glow)
	Kit.Light(strip, RGB(200, 210, 255), 1, 20)

	-- THE MOUNTAINS: a ring of dark peaks far off in the storm. Each peak is two ridges crossed
	-- (a ridge: two wedges back to back), so it comes to a point from every side
	local function ridge(cf: CFrame, length: number, height: number, width: number, color: Color3)
		local opts = { Shape = Enum.PartType.Wedge, Shadow = false }
		P(a, cf * CF(0, height / 2, -width / 4), V3(length, height, width / 2), color, M.Slate, opts)
		P(a, cf * CF(0, height / 2, width / 4) * ANG(0, pi, 0), V3(length, height, width / 2), color, M.Slate, opts)
	end
	local function peak(at: Vector3, height: number, width: number, color: Color3)
		local cf = CF(at) * ANG(0, rng:NextNumber(0, pi), 0)
		ridge(cf, width, height, width * 0.9, color)
		ridge(cf * ANG(0, pi / 2, 0), width * 0.85, height * 0.96, width, color)
	end
	for k = 0, 13 do
		local deg = k * (360 / 14) + rng:NextNumber(-8, 8)
		local base = polar(c, deg, rng:NextNumber(215, 240), -150)
		local h = rng:NextNumber(200, 330)
		peak(base, h, rng:NextNumber(120, 170), RGB(52, 54, 70))
		for _ = 1, 2 do
			local side = V3(rng:NextNumber(-70, 70), 0, rng:NextNumber(-70, 70))
			peak(base + side, h * rng:NextNumber(0.5, 0.75), rng:NextNumber(90, 130), RGB(42, 44, 58))
		end
	end

	-- CLOUD: a sea of it below the deck, the storm's ceiling above; mist torn off the edge
	local function cloud(cf: CFrame, size: Vector3, color: Color3, rate: number, scale: number, life: number)
		Kit.Emitter(a, cf, size, Kit.TEX.Smoke, {
			Color = ColorSequence.new(color),
			Size = NumberSequence.new(scale, scale * 1.6),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(0.75, 0.55), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(life * 0.7, life),
			Rate = rate,
			Speed = NumberRange.new(0.5, 2),
			Acceleration = WIND * 1.2,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-6, 6),
		})
	end
	for _, p in { V3(0, 0, 0), V3(150, 0, 0), V3(-150, 0, 0), V3(0, 0, 140), V3(0, 0, -140), V3(110, 0, 110), V3(-110, 0, -110), V3(110, 0, -110), V3(-110, 0, 110) } do
		cloud(CF(c + p + V3(0, -56, 0)), V3(130, 6, 130), RGB(66, 70, 96), 2, 34, 24)
	end
	for _, p in { V3(-110, 0, 0), V3(110, 0, 0), V3(0, 0, 0) } do
		cloud(CF(c + p + V3(0, 105, 0)), V3(200, 8, 300), RGB(34, 36, 54), 1.4, 58, 30)
	end
	for k = 0, 7 do
		Kit.Emitter(a, CF(polar(c, k * 45 + 22.5, 68, -6)), V3(22, 4, 22), Kit.TEX.Smoke, {
			Color = ColorSequence.new(RGB(150, 160, 195)),
			Size = NumberSequence.new(7, 16),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.72), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(5, 7),
			Rate = 3,
			Speed = NumberRange.new(1, 3),
			Acceleration = WIND * 2 + V3(0, 0.3, 0),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-15, 15),
		})
	end
	-- RAIN driven slantwise by the wind, splashing off the deck
	Kit.Emitter(a, CF(c + V3(-24, 70, -6)), V3(220, 1, 200), Kit.TEX.Smoke, {
		Color = ColorSequence.new(RGB(175, 195, 235)),
		LightEmission = 0.7,
		Size = NumberSequence.new(1.1),
		Squash = NumberSequence.new(3),
		Transparency = NumberSequence.new(0.35),
		LightInfluence = 0.4,
		Lifetime = NumberRange.new(0.9, 1.1),
		Rate = 380,
		Speed = NumberRange.new(95, 115),
		EmissionDirection = Enum.NormalId.Bottom,
		Acceleration = WIND * 28,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
	})
	Kit.Emitter(a, CF(c + V3(0, 0.2, 0)), V3(110, 0.2, 110), Kit.TEX.Spark, {
		Color = ColorSequence.new(RGB(200, 220, 255)),
		LightEmission = 0.4,
		Size = NumberSequence.new(0.3, 0),
		Transparency = NumberSequence.new(0.3, 1),
		Lifetime = NumberRange.new(0.15, 0.3),
		Rate = 90,
		Speed = NumberRange.new(3, 6),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = V3(0, -30, 0),
	})
	-- the gale itself: streaks of wind and grit tearing across the summit from upwind
	local gust = CFrame.lookAt(c - WIND * 130 + V3(0, 14, 0), c + V3(0, 14, 0))
	Kit.Emitter(a, gust, V3(200, 40, 2), Kit.TEX.Smoke, {
		Color = ColorSequence.new(RGB(200, 210, 235)),
		LightEmission = 0.2,
		Size = NumberSequence.new(0.7),
		Squash = NumberSequence.new(2.9),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.82), NumberSequenceKeypoint.new(0.8, 0.82), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(3, 3.6),
		Rate = 16,
		Speed = NumberRange.new(70, 90),
		EmissionDirection = Enum.NormalId.Front,
		SpreadAngle = Vector2.new(4, 4),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
	})
	Kit.Emitter(a, gust, V3(200, 40, 2), Kit.TEX.Spark, {
		Color = ColorSequence.new(RGB(80, 80, 92)),
		Size = NumberSequence.new(0.16),
		Lifetime = NumberRange.new(3, 3.6),
		Rate = 20,
		Speed = NumberRange.new(50, 70),
		EmissionDirection = Enum.NormalId.Front,
		SpreadAngle = Vector2.new(8, 8),
		Acceleration = V3(0, -3, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-300, 300),
	})
	core.EntranceReach = 56 -- (out along the gangways)
	return core
end

------------------------------------------------------------------------------------------
-- 5. THE MIRROR CHAMBER
------------------------------------------------------------------------------------------
-- THE MIRROR FLOOR: Roblox only reflects the sky, so the hall is built twice: everything in
-- `src` again, upside down under the floor's plane (y0), seen through the dark glass floor.
-- Static parts only (no lights, screens, particles); the ring stands on solid stone, so
-- nothing is reflected under the fight.
local function reflectBelow(src: Instance, into: Instance, y0: number)
	for _, d in src:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local p = d:Clone()
			for _, child in p:GetChildren() do
				if not child:IsA("DataModelMesh") then
					child:Destroy()
				end
			end
			-- (a part's mirror image is a left-handed frame: flipped along its own X too, which
			-- blocks, cylinders and balls don't show)
			local cf = d.CFrame
			local up = cf.UpVector * V3(1, -1, 1)
			local back = -cf.LookVector * V3(1, -1, 1)
			p.CFrame = CFrame.fromMatrix(V3(cf.X, 2 * y0 - cf.Y, cf.Z), up:Cross(back), up, back)
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Name = "Reflection"
			p.Parent = into
		end
	end
end

local function mirrorChamber(a: Model, c: Vector3, rng: Random)
	local core = ring(a, c, { Canvas = RGB(58, 62, 84), Apron = RGB(36, 38, 50), Rope = RGB(140, 230, 255), Line = RGB(170, 130, 255), CanvasMaterial = M.Fabric }) -- (a dark canvas: the light rig on a pale one is glare)
	local SILVER, PEARL, SLATE = RGB(196, 202, 214), RGB(232, 234, 240), RGB(24, 26, 36)
	local CYAN, VIOLET, WHITE = RGB(120, 235, 255), RGB(176, 120, 255), RGB(245, 248, 255)
	local APO, H = 96, 62 -- the hall: an octagon (its walls' distance from the middle), its height
	local SIDE = 2 * APO * math.tan(rad(22.5)) + 1
	local hall = Kit.Model("Hall", a) -- (all of this is reflected in the floor)

	-- THE FLOOR: polished pearl stone under the ring, black mirror-glass out to the walls
	disc(a, CF(c + V3(0, -0.6, 0)), 100, 1.2, RGB(186, 190, 204), M.Marble, { Name = "ChamberFloor" })
	Kit.Ring(a, CF(c + V3(0, 0.03, 0)), 49.6, 0.08, 0.8, 80, CYAN, M.Neon, glow)
	Kit.Ring(a, CF(c + V3(0, 0.03, 0)), 47.6, 0.06, 0.3, 80, SILVER, M.Neon, glow)
	P(a, CF(c + V3(0, -0.65, 0)), V3(APO * 2 + 24, 1.2, APO * 2 + 24), RGB(12, 14, 22), M.SmoothPlastic, { Transparency = 0.42, Reflect = 0.25, Name = "MirrorFloor" })

	-- THE WALLS: eight sides. Six hold a GIANT MIRROR (an infinity mirror: lit frames going
	-- back and back behind the glass); the red and blue sides hold the fighters' MIRROR GATES
	local function wallWithOpening(F: CFrame, w: number, bottom: number, top: number, depth: number, color: Color3)
		local _, C = Kit.Frame(F)
		local side = (SIDE - w) / 2
		for _, s in { -1, 1 } do
			P(hall, C(s * (w / 2 + side / 2), H / 2, 0), V3(side, H, 3), SLATE, M.SmoothPlastic)
		end
		P(hall, C(0, (top + H) / 2, 0), V3(w, H - top, 3), SLATE, M.SmoothPlastic)
		if bottom > 0 then
			P(hall, C(0, bottom / 2, 0), V3(w, bottom, 3), SLATE, M.SmoothPlastic)
		end
		-- the recess behind it
		local h, mid = top - bottom, (top + bottom) / 2
		P(hall, C(0, mid, depth + 1.5), V3(w + 2, h + 2, 1), RGB(8, 8, 14), M.SmoothPlastic)
		for _, s in { -1, 1 } do
			P(hall, C(s * (w / 2 + 0.5), mid, depth / 2 + 1.5), V3(1, h, depth), RGB(14, 14, 22), M.SmoothPlastic)
		end
		P(hall, C(0, top + 0.5, depth / 2 + 1.5), V3(w + 2, 1, depth), RGB(14, 14, 22), M.SmoothPlastic)
		if bottom > 0 then
			P(hall, C(0, bottom - 0.5, depth / 2 + 1.5), V3(w + 2, 1, depth), RGB(14, 14, 22), M.SmoothPlastic)
		end
		-- the frame round it: pearl, with a lit edge
		for _, s in { -1, 1 } do
			P(hall, C(s * (w / 2 + 0.8), mid, -1.8), V3(1.6, h + 3.2, 0.8), PEARL, M.Marble)
			P(hall, C(s * (w / 2 + 0.15), mid, -2.25), V3(0.25, h, 0.2), color, M.Neon, glow)
		end
		P(hall, C(0, top + 0.8, -1.8), V3(w + 3.2, 1.6, 0.8), PEARL, M.Marble)
		P(hall, C(0, top + 0.15, -2.25), V3(w, 0.25, 0.2), color, M.Neon, glow)
		return C, mid, h
	end
	for k = 0, 7 do
		local deg = k * 45
		local F = facing(c, deg, APO + 1.5, 0)
		local gate = deg == 135 or deg == 315
		if gate then
			-- a MIRROR GATE: a tall arch in the corner's colour, its surface shimmering, a lit
			-- corridor running back behind it
			local color = deg == 135 and CORNER_COLORS[1] or CORNER_COLORS[2]
			local C, mid, h = wallWithOpening(F, 20, 0, 28, 24, color)
			local veil = P(a, C(0, mid, -0.4), V3(20, h, 0.2), color, M.Glass, { Transparency = 0.55, Reflect = 0.3, NoCollide = true, Shadow = false })
			Kit.Tag(veil, "WPulse", { Min = 0.45, Max = 0.75, Speed = 1.4 })
			Kit.Light(veil, color, 2, 30)
			Kit.Emitter(a, C(0, mid, -0.6), V3(18, h - 2, 0.2), Kit.TEX.Spark, Kit.MotesFX(color, 14, 0.6, 0.22))
			for z = 4, 22, 6 do
				for _, s in { -1, 1 } do
					P(hall, C(s * 9.6, 14, z), V3(0.25, 26, 0.25), color, M.Neon, glow)
				end
				P(hall, C(0, 27.6, z), V3(19.4, 0.25, 0.25), color, M.Neon, glow)
			end
			-- the fight's board over the gate (seen behind each fighter as it walks out)
			board(a, C(0, 40, -2), Vector2.new(28, 10), color)
		else
			local color = k % 2 == 0 and CYAN or VIOLET
			local C, mid, h = wallWithOpening(F, 38, 9, 49, 10, color)
			P(hall, C(0, mid, 0), V3(38, h, 0.3), SILVER, M.Glass, { Transparency = 0.6, Reflect = 0.35 })
			for i = 0, 5 do
				local s, z = 0.94 ^ i, 1.5 + i * 1.6
				local fw, fh = 35 * s, 37 * s
				local opts = { NoCollide = true, Shadow = false, Transparency = i * 0.13 }
				for _, x in { -1, 1 } do
					P(hall, C(x * fw / 2, mid, z), V3(0.35, fh, 0.35), color, M.Neon, opts)
				end
				for _, y in { -1, 1 } do
					P(hall, C(0, mid + y * fh / 2, z), V3(fw, 0.35, 0.35), color, M.Neon, opts)
				end
			end
			-- an uplight washing the mirror from below
			local up = P(a, C(0, 8.2, -3), V3(6, 0.4, 1.2), WHITE, M.Neon, glow)
			Kit.Light(up, color, 1.4, 26, { Kind = "SpotLight", Face = Enum.NormalId.Top, Angle = 60 })
		end
	end
	-- the pillars in the octagon's corners: pearl, ringed, lit up the inside face
	local corner = APO / math.cos(rad(22.5)) - 3
	for k = 0, 7 do
		local deg = k * 45 + 22.5
		local foot = polar(c, deg, corner, 0)
		cyl(hall, foot, foot + V3(0, H, 0), 7, PEARL, M.Marble)
		for _, y in { 1, 9, H - 1 } do
			disc(hall, CF(foot + V3(0, y, 0)), 8.6, y == 1 and 2 or 1, SILVER, M.Metal)
		end
		P(hall, facing(c, deg, corner - 3.6, H / 2 + 4), V3(0.5, H - 18, 0.3), k % 2 == 0 and CYAN or VIOLET, M.Neon, glow)
	end
	-- THE CEILING: dark, three rings of light, ribs out to the walls
	P(hall, CF(c + V3(0, H + 1, 0)), V3(APO * 2 + 24, 2, APO * 2 + 24), SLATE, M.SmoothPlastic)
	for i, r in { 34, 52, 70 } do
		Kit.Ring(hall, CF(c + V3(0, H - 0.2, 0)), r, 0.4, 1.4, 48 + i * 8, ({ WHITE, CYAN, VIOLET })[i], M.Neon, glow)
	end
	for k = 0, 7 do
		local deg = k * 45 + 22.5
		rod(hall, polar(c, deg, 20, H - 1), polar(c, deg, corner, H - 1), 2, 2, PEARL, M.Marble)
	end

	-- THE AUDIENCE: three tiers of seats under each of the six mirrors, lit at the front
	local crowds = Kit.Folder("Audience", a)
	for _, deg in { 0, 45, 90, 180, 225, 270 } do
		local F = CFrame.lookAt(c, polar(c, deg, 1, 0)) -- (-Z out toward the wall)
		local _, C = Kit.Frame(F)
		local section = Kit.Model("Crowd", crowds)
		for t = 0, 2 do
			local r, h = 74 + t * 5, 0.6 + t * 1.6
			local w = 2 * r * math.tan(rad(22.5)) - 10
			P(hall, C(0, h / 2, -r), V3(w, h, 5), SLATE, M.Marble)
			P(hall, C(0, h - 0.1, -r + 2.6), V3(w, 0.2, 0.2), t == 0 and CYAN or SILVER, M.Neon, glow)
			for x = -w / 2 + 1.6, w / 2 - 1.6, 2.8 do
				if rng:NextNumber() < 0.55 then
					fan(section, C(x + rng:NextNumber(-0.4, 0.4), h, -r + rng:NextNumber(-0.5, 0.5), 0, 180 + rng:NextNumber(-15, 15), 0), rng, rng:NextNumber() < 0.3)
				end
			end
		end
		section.WorldPivot = F
		Kit.Tag(section, "WBob", { Amp = 0.25, Speed = 4 })
	end

	-- FRACTURED GLASS: broken mirror shards driven into the floor round the ring
	for _, deg in { 20, 70, 100, 165, 200, 250, 285 } do
		local at = polar(c, deg + rng:NextNumber(-4, 4), rng:NextNumber(58, 64), 0)
		local base = CF(at) * ANG(0, rng:NextNumber(0, 2 * pi), 0)
		for k = 1, rng:NextInteger(4, 6) do
			local h = k == 1 and rng:NextNumber(12, 17) or rng:NextNumber(4, 10)
			local w = k == 1 and rng:NextNumber(4, 6) or rng:NextNumber(1.5, 3.5)
			local cf = base * ANG(0, rad(k * 67), 0) * CF(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5)) * ANG(rad(rng:NextNumber(-22, 22)), 0, rad(rng:NextNumber(-22, 22))) * CF(0, h / 2 - 0.8, 0)
			P(hall, cf, V3(w, h, 0.35), RGB(210, 235, 255), M.Glass, { Transparency = 0.3, Reflect = 0.4 })
			if k == 1 then
				P(hall, cf * CF(w * 0.12, 0, 0) * ANG(0, 0, rad(14)), V3(0.12, h * 0.8, 0.4), WHITE, M.Neon, glow)
			end
		end
		for _ = 1, 5 do
			P(hall, CF(at + V3(rng:NextNumber(-5, 5), 0.1, rng:NextNumber(-5, 5))) * ANG(0, rng:NextNumber(0, 6), 0), V3(rng:NextNumber(0.6, 1.8), 0.15, rng:NextNumber(0.6, 1.8)), RGB(210, 235, 255), M.Glass, { Transparency = 0.3, Reflect = 0.4, NoCollide = true })
		end
		local glint = P(a, CF(at + V3(0, 1, 0)), V3(1, 1, 1), Color3.new(), M.SmoothPlastic, { Transparency = 1, NoCollide = true, Shadow = false })
		Kit.Light(glint, deg % 2 == 0 and CYAN or VIOLET, 1.2, 16)
	end

	-- HOLOGRAPHIC DISPLAYS: two projectors on the floor throwing the Underground's emblem up
	-- into the air, turning
	for _, deg in { 0, 180 } do
		local foot = polar(c, deg, 62, 0)
		disc(hall, CF(foot + V3(0, 0.4, 0)), 6, 0.8, SLATE, M.Metal)
		disc(a, CF(foot + V3(0, 0.85, 0)), 4.6, 0.1, CYAN, M.Neon, glow)
		for i = 1, 4 do
			disc(a, CF(foot + V3(0, 2 + i * 3.6, 0)), 3 + i * 2.4, 0.12, CYAN, M.Neon, { NoCollide = true, Shadow = false, Transparency = 0.82 + i * 0.03 })
		end
		local emblem = Kit.Model("Hologram", a)
		local at = foot + V3(0, 22, 0)
		local holo = { NoCollide = true, Shadow = false, Transparency = 0.35 }
		Kit.Ring(emblem, CF(at) * ANG(rad(90), 0, 0), 6, 0.5, 0.5, 28, CYAN, M.Neon, holo)
		for _, s in { -1, 1 } do
			-- two crossed claws
			Kit.Curve(emblem, at + V3(s * 3.4, -4.4, 0), at + V3(-s * 3.4, 4.4, 0), V3(s * 1.6, 0, 0), 1.2, 0.2, s > 0 and CYAN or VIOLET, M.Neon, 6, holo)
		end
		ball(emblem, at, 2.2, WHITE, M.Neon, holo)
		Kit.Light(emblem:FindFirstChildWhichIsA("BasePart"), CYAN, 1.2, 20)
		emblem.WorldPivot = CF(at)
		Kit.Tag(emblem, "WSpin", { Axis = "Y", Speed = 0.6 })
	end
	-- the ads, holographic panels hung on the pillars
	for k = 0, 7 do
		local deg = k * 45 + 22.5
		ad(a, facing(c, deg, corner - 4.3, 20), Vector2.new(12, 4), k % 2 == 0 and CYAN or VIOLET)
	end

	-- THE LIGHT RIG: a pearl halo over the ring, spotlights round it (white, cyan, violet)
	local rig = c + V3(0, 44, 0)
	Kit.Ring(hall, CF(rig), 30, 1.4, 1.4, 48, PEARL, M.Marble)
	Kit.Ring(a, CF(rig + V3(0, -0.8, 0)), 30, 0.2, 0.8, 48, WHITE, M.Neon, glow)
	for k = 0, 7 do
		cyl(hall, polar(c, k * 45, 30, 44.7), polar(c, k * 45, 30, H), 0.3, SILVER, M.Metal)
		local aim = CFrame.lookAt(polar(c, k * 45 + 22.5, 30, 43), c + V3(0, APRON + 1, 0))
		P(hall, aim * CF(0, 0, 1.2), V3(2.6, 2.6, 3), SLATE, M.Metal)
		local lens = P(a, aim * CF(0, 0, -0.4), V3(2.2, 2.2, 0.2), WHITE, M.Neon, glow)
		Kit.Light(lens, ({ WHITE, CYAN, WHITE, VIOLET })[k % 4 + 1], 2.6, 60, { Kind = "SpotLight", Face = Enum.NormalId.Front, Angle = 34 })
	end
	-- the glass chandelier high above it all, slowly turning
	local chandelier = Kit.Model("Chandelier", a)
	local top = c + V3(0, H - 2, 0)
	Kit.Ring(chandelier, CF(top), 12, 0.6, 0.6, 32, SILVER, M.Metal, glow)
	for k = 1, 28 do
		local r = 3 + (k % 4) * 3
		local deg = k * 360 / 28 * 3 + rng:NextNumber(-6, 6)
		local len = rng:NextNumber(5, 14)
		local hang = polar(top, deg, r, -6 - rng:NextNumber(0, 8))
		cyl(chandelier, polar(top, deg, r, 0), hang, 0.08, SILVER, M.Metal, glow)
		P(chandelier, CF(hang - V3(0, len / 2, 0)) * ANG(0, rad(deg), 0), V3(0.8, len, 0.15), k % 3 == 0 and RGB(220, 200, 255) or RGB(215, 240, 255), M.Glass, { NoCollide = true, Shadow = false, Transparency = 0.25, Reflect = 0.5 })
	end
	chandelier.WorldPivot = CF(top)
	Kit.Tag(chandelier, "WSpin", { Axis = "Y", Speed = 0.08 })

	-- FLOATING SHARDS: mirror fragments hanging in the air, all of them well outside the ring
	-- and above head height (nothing between the camera and the fight)
	for k = 1, 22 do
		local m = Kit.Model("Shard", a)
		local deg = k * (360 / 22) + rng:NextNumber(-6, 6)
		local r, y = rng:NextNumber(46, 72), rng:NextNumber(18, 38)
		local at = CF(polar(c, deg, r, y)) * ANG(rad(rng:NextNumber(-40, 40)), rad(rng:NextNumber(0, 360)), rad(rng:NextNumber(-40, 40)))
		local w, h = rng:NextNumber(1.6, 4.5), rng:NextNumber(3, 8)
		P(m, at, V3(w, h, 0.2), RGB(215, 235, 255), M.Glass, { NoCollide = true, Shadow = false, Transparency = 0.25, Reflect = 0.5 })
		P(m, at * CF(-w / 2, 0, 0), V3(0.1, h, 0.25), k % 2 == 0 and CYAN or VIOLET, M.Neon, glow)
		m.WorldPivot = at
		if k % 3 == 0 then
			Kit.Tag(m, "WOrbit", { Center = c + V3(0, y, 0), Radius = r, Speed = rng:NextNumber(0.03, 0.06), Height = 1.5 })
		else
			Kit.Tag(m, "WBob", { Amp = rng:NextNumber(0.8, 1.6), Speed = rng:NextNumber(0.4, 0.9) })
		end
	end
	-- glitter in the air, the venue's name on two walls
	Kit.Emitter(a, CF(c + V3(0, 22, 0)), V3(160, 30, 160), Kit.TEX.Spark, Kit.MotesFX(RGB(220, 240, 255), 12, 0.1, 0.15))
	for _, deg in { 45, 225 } do
		Kit.Sign(a, facing(c, deg, APO - 0.4, 55), V3(46, 5, 0.3), "THE MIRROR CHAMBER", WHITE, { Color = SLATE })
	end

	reflectBelow(hall, Kit.Model("Reflection", a), c.Y)
	core.EntranceReach = 56 -- (out from the mirror gates)
	return core
end

------------------------------------------------------------------------------------------
-- 6. THE DROWNED VAULT
------------------------------------------------------------------------------------------
local function drownedVault(a: Model, c: Vector3, rng: Random)
	local core = ring(a, c, { Canvas = RGB(58, 72, 74), Apron = RGB(32, 40, 42), Rope = RGB(80, 230, 200), Line = RGB(60, 170, 160), CanvasMaterial = M.Slate })
	local STONE, DARK, MOSS, DEEP = RGB(78, 90, 92), RGB(40, 48, 52), RGB(52, 80, 68), RGB(8, 14, 18)
	local TEAL, GREEN, VIOLET = RGB(60, 255, 220), RGB(130, 255, 160), RGB(170, 110, 255)
	local ISLE, POOL, ROOF = 52, 165, 128 -- the island's radius, the water's, the cavern roof's height
	local WY = -3 -- the water's surface (from the venue floor)
	local ABYSS = 225 -- the side where the cavern floor falls away
	local function inAbyss(deg: number, extra: number?): boolean
		return math.abs(((deg - ABYSS) + 180) % 360 - 180) < 28 + (extra or 0)
	end
	local function lamp(at: Vector3, color: Color3, brightness: number, range: number)
		local p = P(a, CF(at), V3(1, 1, 1), Color3.new(), M.SmoothPlastic, { Transparency = 1, NoCollide = true, Shadow = false, Name = "Glow" })
		return Kit.Light(p, color, brightness, range)
	end

	-- THE WATER: deep and still all round the island (terrain water, never in the ring), a
	-- stone bed under it
	Kit.TCyl(CF(V3(c.X, c.Y + WY - 14, c.Z)), 28, POOL, M.Water)
	Kit.TCyl(CF(V3(c.X, c.Y + WY - 32, c.Z)), 8, POOL + 10, M.Slate)

	-- THE ISLAND: an old stone fighting floor with rune rings cut in it, a worn rim, a ledge
	-- down at the water
	disc(a, CF(c + V3(0, -1, 0)), ISLE * 2, 2, STONE, M.Slate, { Name = "VaultFloor" })
	disc(a, CF(c + V3(0, -17, 0)), ISLE * 2 + 2, 30, DARK, M.Basalt)
	Kit.Ring(a, CF(c + V3(0, -3.2, 0)), ISLE + 2.4, 2.4, 4, 72, DARK, M.Slate)
	Kit.Ring(a, CF(c + V3(0, 0.03, 0)), 44, 0.06, 0.4, 72, TEAL, M.Neon, glow)
	for k = 0, 35 do
		P(a, radial(c, k * 10, 47.5, 0.03) * ANG(0, rad((k % 3) * 30), 0), V3(1.6, 0.06, k % 2 == 0 and 0.4 or 1.2), TEAL, M.Neon, glow)
	end
	for k = 0, 23 do
		local deg = k * 15 + 7.5
		rod(a, polar(c, deg, 36, 0.02), polar(c, deg, ISLE - 3.6, 0.02), 0.25, 0.04, DARK, M.SmoothPlastic, glow)
	end
	for k = 0, 39 do
		P(a, radial(c, k * 9, ISLE - 1.8, -0.5) * ANG(rad(rng:NextNumber(-2, 2)), 0, rad(rng:NextNumber(-2, 2))), V3(3.6, 1.6, 7.6), k % 3 == 0 and MOSS or STONE, M.Slate)
	end
	-- light coming up through the water round it
	for k = 0, 5 do
		lamp(polar(c, k * 60 + 30, 60, WY - 2), TEAL, 1.4, 22)
	end

	-- BIOLUMINESCENT PLANTS: clusters of glowing stalks and caps
	local function plants(at: Vector3, color: Color3, s: number, lit: boolean)
		for k = 1, rng:NextInteger(3, 5) do
			local root = at + V3(rng:NextNumber(-1.4, 1.4), 0, rng:NextNumber(-1.4, 1.4)) * s
			local tip = root + V3(rng:NextNumber(-0.8, 0.8) * s, rng:NextNumber(1.5, 4.5) * s, rng:NextNumber(-0.8, 0.8) * s)
			cyl(a, root, tip, 0.3 * s, RGB(30, 64, 56), M.SmoothPlastic, glow)
			if k % 2 == 0 then
				Kit.Ellipsoid(a, CF(tip) * ANG(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3)), V3(1.9, 0.6, 1.9) * s, color, M.Neon, glow)
			else
				ball(a, tip, 0.75 * s, color, M.Neon, glow)
			end
		end
		if lit then
			lamp(at + V3(0, 2 * s, 0), color, 1.1, 14)
		end
	end

	-- THE COLONNADE round the island's edge: old pillars, a few standing, most broken off,
	-- their rune bands still glowing, the fallen pieces lying in the shallows
	for k = 0, 15 do
		local deg = k * 22.5 + 11.25
		if clearOfLanes(deg, 6) then
			local foot = polar(c, deg, 49, 0)
			local intact = k % 3 == 0
			local h = intact and 26 or rng:NextNumber(7, 17)
			P(a, radial(c, deg, 49, 0.8), V3(5.6, 1.6, 5.6), DARK, M.Slate)
			cyl(a, foot + V3(0, 1.6, 0), foot + V3(0, h, 0), 3.8, STONE, M.Slate)
			disc(a, CF(foot + V3(0, math.min(h - 2, 6), 0)), 4.1, 0.5, TEAL, M.Neon, glow)
			if intact then
				P(a, radial(c, deg, 49, h + 0.8), V3(5.6, 1.6, 5.6), DARK, M.Slate)
			else
				for _ = 1, 3 do
					P(a, CF(foot + V3(rng:NextNumber(-0.8, 0.8), h + 0.3, rng:NextNumber(-0.8, 0.8))) * ANG(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6), rng:NextNumber(-0.5, 0.5)), V3(1.6, rng:NextNumber(1, 2.4), 1.4), STONE, M.Slate)
				end
				local lie = polar(c, deg + rng:NextNumber(-5, 5), rng:NextNumber(60, 68), WY - 0.4)
				local t = rng:NextNumber(0, 2 * pi)
				cyl(a, lie, lie + V3(cos(t), 0, sin(t)) * rng:NextNumber(7, 12), 3.8, MOSS, M.Slate)
			end
			plants(polar(c, deg + 5, 50.6, 0.2), k % 2 == 0 and TEAL or GREEN, 0.9, k % 2 == 0)
		end
	end

	-- THE CAUSEWAYS: out along the red and blue corners' diagonals to the vault gates (the
	-- fighters walk out along them), piers under them, lanterns along them
	for side, deg in { 135, 315 } do
		local color = CORNER_COLORS[side]
		local across = V3(-sin(rad(deg)), 0, cos(rad(deg)))
		rod(a, polar(c, deg, ISLE - 6, -1), polar(c, deg, 134, -1), 13, 2, STONE, M.Slate, { Name = "Causeway" })
		for _, s in { -1, 1 } do
			rod(a, polar(c, deg, ISLE + 2, 0.4) + across * s * 6.1, polar(c, deg, 134, 0.4) + across * s * 6.1, 0.8, 0.8, DARK, M.Slate)
		end
		for r = 64, 132, 17 do
			P(a, radial(c, deg, r, WY - 11), V3(4, 24, 11), DARK, M.Slate)
		end
		for i, r in { 62, 80, 98, 116 } do
			for _, s in { -1, 1 } do
				local foot = polar(c, deg, r, 0) + across * s * 5.4
				cyl(a, foot, foot + V3(0, 4.6, 0), 0.6, DARK, M.Metal)
				P(a, CF(foot + V3(0, 5.2, 0)), V3(1.4, 1.4, 1.4), DARK, M.CorrodedMetal)
				local flame = ball(a, foot + V3(0, 5.2, 0), 0.9, i % 2 == 0 and color or TEAL, M.Neon, glow)
				if s == 1 and i % 2 == 1 then
					Kit.Light(flame, TEAL, 1.2, 18)
				end
			end
		end
		-- THE VAULT GATE at the causeway's end: two great pillars with stone tentacles coiled
		-- up them, a lintel carved with the venue's name, the round vault door hanging open and
		-- light pouring out of the vault behind
		local G = facing(c, deg, 140, 0)
		local L, GC, Vt = Kit.Frame(G)
		P(a, GC(0, -1, 0), V3(30, 2, 16), STONE, M.Slate)
		P(a, GC(0, -13, 0), V3(28, 22, 14), DARK, M.Slate)
		for _, x in { -11, 11 } do
			P(a, GC(x, 1, 0), V3(8, 2, 8), DARK, M.Slate)
			P(a, GC(x, 16, 0), V3(6, 30, 6), STONE, M.Slate)
			P(a, GC(x, 31.8, 0), V3(8, 1.6, 8), DARK, M.Slate)
			local turn = x > 0 and 1 or -1
			Kit.Tube(a, Kit.CurvePts(L(x, 0, 0), L(x, 29, 0), function(t)
				return Vt(cos(t * 3 * pi) * 3.6 * turn, 0, sin(t * 3 * pi) * 3.6)
			end, 16), 2.4, 0.7, MOSS, M.Slate, glow)
		end
		P(a, GC(0, 35, 0), V3(32, 5, 7), STONE, M.Slate)
		Kit.Sign(a, GC(0, 35, -3.6), V3(24, 2.6, 0.3), "THE DROWNED VAULT", TEAL, { Color = DARK, Material = M.Slate })
		local inside = P(a, GC(0, 14, 6), V3(20, 26, 0.4), TEAL, M.Neon, { NoCollide = true, Shadow = false, Transparency = 0.35 })
		Kit.Tag(inside, "WPulse", { Min = 0.25, Max = 0.55, Speed = 0.8 })
		Kit.Light(inside, TEAL, 2, 40, { Kind = "SpotLight", Face = Enum.NormalId.Front, Angle = 70 })
		Kit.Emitter(a, GC(0, 14, 4.5), V3(18, 24, 1), Kit.TEX.Spark, Kit.MotesFX(TEAL, 10, 0.8, 0.25))
		disc(a, GC(10, 14, 3) * ANG(0, rad(-55), 0) * CF(-11, 0, 0) * ANG(rad(90), 0, 0), 22, 2.4, RGB(54, 66, 66), M.CorrodedMetal)
		disc(a, GC(10, 14, 3) * ANG(0, rad(-55), 0) * CF(-11, 0, -1.3) * ANG(rad(90), 0, 0), 12, 0.4, color, M.Neon, glow)
	end

	-- THE VAULT: six colossal stone tentacles rising out of the water and arching in over the
	-- ring, glowing suckers down their undersides; a great eye where their tips meet
	for k = 0, 5 do
		local deg = k * 60
		local foot, tip = polar(c, deg, 142, WY - 6), polar(c, deg, 9, 96)
		local out = (foot - c) * V3(1, 0, 1)
		out = out.Unit
		local pts = Kit.CurvePts(foot, tip, function(t)
			return (V3(0, 46, 0) + out * 26) * sin(pi * t)
		end, 14)
		Kit.Tube(a, pts, 13, 4, DARK, M.Slate)
		for i = 3, 13, 2 do
			local along = (pts[i + 1] - pts[i]).Unit
			local down = V3(0, -1, 0) - along * along:Dot(V3(0, -1, 0))
			if down.Magnitude > 0.05 then
				local radius = (13 + (4 - 13) * (i - 1) / 14) / 2
				Kit.DiscAlong(a, pts[i] + down.Unit * (radius - 0.05), down.Unit, radius * 0.75, 0.3, k % 2 == 0 and VIOLET or TEAL, M.Neon, glow)
			end
		end
	end
	local apex = c + V3(0, 101, 0)
	ball(a, apex, 16, DARK, M.Slate)
	Kit.Ellipsoid(a, CF(apex - V3(0, 7.4, 0)), V3(8, 2.4, 8), RGB(150, 255, 200), M.Neon, glow)
	Kit.Ellipsoid(a, CF(apex - V3(0, 7.9, 0)), V3(1.4, 2, 5.4), DEEP, M.SmoothPlastic, glow)
	Kit.Tag(lamp(apex - V3(0, 10, 0), RGB(150, 255, 200), 1.5, 40), "WPulse", { Min = 0.8, Max = 2, Speed = 0.5 })

	-- THE STATUES: hooded colossi standing in the water, worn, one headless, tentacles where
	-- their beards should be, their eyes still lit
	local function statue(deg: number, r: number, s: number, headless: boolean)
		local F = facing(c, deg, r, WY)
		local L, C, Vt = Kit.Frame(F)
		P(a, C(0, -8, 0), V3(20, 26, 18), DARK, M.Slate)
		P(a, C(0, 4 + 4 * s, 0), V3(10, 8, 8) * s, STONE, M.Slate)
		P(a, C(0, 4 + 12 * s, 0), V3(8.6, 8, 6.6) * s, STONE, M.Slate)
		P(a, C(0, 4 + 19.5 * s, 0), V3(8, 7, 5.2) * s, STONE, M.Slate)
		P(a, C(0, 4 + 23 * s, 0), V3(10.6, 2.4, 5.6) * s, MOSS, M.Slate)
		-- the right arm raised with a broken trident, the left hanging (or broken off)
		rod(a, L(5.4 * s, 4 + 23 * s, 0), L(7 * s, 4 + 28 * s, -1 * s), 2.2 * s, 2.2 * s, STONE, M.Slate)
		rod(a, L(7 * s, 4 + 28 * s, -1 * s), L(7.4 * s, 4 + 33 * s, -1.6 * s), 1.9 * s, 1.9 * s, STONE, M.Slate)
		cyl(a, L(7.6 * s, 4 + 18 * s, -2 * s), L(7.6 * s, 4 + 40 * s, -2 * s), 0.8 * s, RGB(70, 84, 80), M.CorrodedMetal)
		for _, x in { -1.4, 0, 1.4 } do
			cyl(a, L((7.6 + x) * s, 4 + 39 * s, -2 * s), L((7.6 + x * 1.2) * s, 4 + (x == 0 and 44 or 42.5) * s, -2 * s), 0.4 * s, RGB(70, 84, 80), M.CorrodedMetal)
		end
		local lower = headless and 18 or 13
		rod(a, L(-5.4 * s, 4 + 23 * s, 0), L(-6.3 * s, 4 + lower * s, -0.6 * s), 2.2 * s, 2.2 * s, STONE, M.Slate)
		if not headless then
			Kit.Ellipsoid(a, C(0, 4 + 27.4 * s, 0.4 * s), V3(5.6, 6.4, 6) * s, MOSS, M.Slate)
			P(a, C(0, 4 + 27 * s, -2.1 * s), V3(3.6, 4, 1.4) * s, DEEP, M.SmoothPlastic) -- (the hood's shadow)
			for _, x in { -0.8, 0.8 } do
				ball(a, L(x * s, 4 + 27.6 * s, -2.7 * s), 0.55 * s, TEAL, M.Neon, glow)
			end
			lamp(L(0, 4 + 27.6 * s, -4 * s), TEAL, 1.2, 18)
			for _, x in { -1.2, -0.4, 0.4, 1.2 } do
				Kit.Curve(a, L(x * s, 4 + 25 * s, -2.4 * s), L(x * 1.5 * s, 4 + 18 * s, -3.4 * s), Vt(0, 0, -1.2 * s), 0.9 * s, 0.25 * s, MOSS, M.Slate, 4, glow)
			end
		else
			-- (a broken neck, the stone jagged)
			for _ = 1, 3 do
				P(a, C(rng:NextNumber(-1.5, 1.5) * s, 4 + 24.6 * s, rng:NextNumber(-1, 1) * s, rng:NextNumber(-20, 20), rng:NextNumber(0, 90), rng:NextNumber(-20, 20)), V3(1.6, 1.8, 1.4) * s, STONE, M.Slate)
			end
		end
		plants(L(-7, 4.4, -7), GREEN, 1.2, false)
	end
	statue(30, 114, 1.6, false)
	statue(90, 112, 1.5, true)
	statue(270, 114, 1.6, false)
	-- a fallen head, half sunk
	local head = CF(polar(c, 333, 94, WY - 1)) * ANG(rad(-20), rad(40), rad(70))
	Kit.Ellipsoid(a, head, V3(12, 14, 13), MOSS, M.Slate)
	ball(a, (head * CF(-1.6, 2, -5.6)).Position, 1.2, TEAL, M.Neon, glow)

	-- THE BOARDS on two stone steles standing in the water
	for _, deg in { 0, 180 } do
		local F = facing(c, deg, 64, 0)
		local _, C = Kit.Frame(F)
		P(a, C(0, 8.5, 1), V3(26, 43, 3), STONE, M.Slate)
		P(a, C(0, 30, 1, 0, 0, 45), V3(18.4, 18.4, 3), STONE, M.Slate)
		board(a, C(0, 20, -1.2), Vector2.new(22, 9), TEAL)
		for _, x in { -12.2, 12.2 } do
			P(a, C(x, 8, -0.6), V3(0.3, 34, 0.2), TEAL, M.Neon, glow)
		end
	end

	-- THE CAVERN: a rock shore round the water, walls up into the dark, a roof hung with
	-- stalactites; on the abyss side a broken weir, the water spilling over into nothing
	for k = 0, 47 do
		local deg = k * 7.5
		if not inAbyss(deg) then
			P(a, radial(c, deg, POOL + 18, WY - 13), V3(40, 30, 27), DARK, M.Slate)
		elseif k % 4 ~= 0 then
			P(a, radial(c, deg, POOL + 3, WY - 14.2), V3(8, 29, 22), STONE, M.Slate)
		else
			-- (a gap in the weir: the water pours out)
			Kit.Emitter(a, radial(c, deg, POOL + 5, WY + 0.3), V3(2, 0.6, 14), Kit.TEX.Smoke, {
				Color = ColorSequence.new(RGB(190, 240, 235), RGB(90, 160, 160)),
				Size = NumberSequence.new(3, 9),
				Transparency = NumberSequence.new(0.3, 1),
				Lifetime = NumberRange.new(2.5, 3.5),
				Rate = 18,
				Speed = NumberRange.new(4, 7),
				EmissionDirection = Enum.NormalId.Right,
				SpreadAngle = Vector2.new(6, 12),
				Acceleration = V3(0, -40, 0),
			})
		end
	end
	for k = 0, 29 do
		local deg = k * 12 + rng:NextNumber(-3, 3)
		if not inAbyss(deg, -4) then
			local h = ROOF + 44
			P(a, radial(c, deg, rng:NextNumber(190, 200), h / 2 - 40) * ANG(rad(rng:NextNumber(-6, 6)), rad(rng:NextNumber(-8, 8)), rad(rng:NextNumber(-8, 4))), V3(rng:NextNumber(26, 40), h, rng:NextNumber(46, 60)), k % 2 == 0 and DARK or RGB(34, 42, 46), M.Slate)
		end
	end
	disc(a, CF(c + V3(0, ROOF + 4, 0)), 530, 8, DARK, M.Slate)
	for k = 1, 34 do
		local r, deg, len = rng:NextNumber(62, 188), rng:NextNumber(0, 360), rng:NextNumber(12, 44)
		local top = polar(c, deg, r, ROOF + 2)
		Kit.Ellipsoid(a, CF(top - V3(0, len / 2, 0)), V3(rng:NextNumber(5, 10), len, rng:NextNumber(5, 10)), DARK, M.Slate, { Shadow = false })
		if k <= 6 then
			-- water dripping off it, and the splash where it lands
			Kit.Emitter(a, CF(top - V3(0, len - 1, 0)), V3(0.5, 0.5, 0.5), Kit.TEX.Spark, {
				Color = ColorSequence.new(RGB(180, 255, 240)),
				LightEmission = 0.6,
				Size = NumberSequence.new(0.22),
				Lifetime = NumberRange.new(1.6, 1.8),
				Rate = 1.6,
				Speed = NumberRange.new(0, 0),
				Acceleration = V3(0, -80, 0),
			})
		end
	end
	-- the abyss: sheer sides, a far wall lost in the murk, a faint glow a long way down and
	-- spores drifting up out of it
	for _, deg in { ABYSS - 29, ABYSS + 29 } do
		rod(a, polar(c, deg, 160, (ROOF - 260) / 2), polar(c, deg, 266, (ROOF - 260) / 2), 30, ROOF + 260, DARK, M.Slate)
	end
	for deg = ABYSS - 27, ABYSS + 27, 9 do
		P(a, radial(c, deg, 262, (ROOF - 260) / 2), V3(16, ROOF + 260, 46), RGB(26, 32, 36), M.Slate)
	end
	Kit.Emitter(a, CF(polar(c, ABYSS, 212, -80)), V3(80, 4, 80), Kit.TEX.Spark, Kit.MotesFX(TEAL, 20, 4, 0.3))

	-- THE THINGS IN THE DEEP: a leviathan's head risen out of the abyss right behind the weir,
	-- watching the fight; tentacles the size of towers swaying behind it, all of it dark against
	-- a glow far down in the abyss; a great back breaking the water on the other side
	Kit.Ellipsoid(a, CF(polar(c, ABYSS, 212, -240)), V3(150, 10, 150), RGB(20, 90, 90), M.Neon, { NoCollide = true, Shadow = false, Transparency = 0.55 })
	-- (the glow deep in the abyss, behind everything in it: nested ellipses of faint light,
	-- brightest in the middle and fading out, so the things in front stand out dark against it)
	for i, size in { V3(2, 300, 250), V3(2, 220, 185), V3(2, 150, 125), V3(2, 90, 76) } do
		Kit.Ellipsoid(a, radial(c, ABYSS, 252 - i * 2, -30), size, RGB(28, 130, 126), M.Neon, { NoCollide = true, Shadow = false, Transparency = 0.82, Name = "AbyssGlow" })
	end
	local levi = Kit.Model("Leviathan", a)
	local at = polar(c, ABYSS, 206, 14)
	local face = CFrame.lookAt(at, c + V3(0, 10, 0)) * ANG(rad(16), 0, 0)
	local dark = { NoCollide = true, Shadow = false }
	local S = 1.4
	Kit.Ellipsoid(levi, face, V3(46, 38, 74) * S, DEEP, M.SmoothPlastic, dark)
	Kit.Ellipsoid(levi, face * CF(0, -16 * S, -10 * S) * ANG(rad(-22), 0, 0), V3(36, 14, 62) * S, DEEP, M.SmoothPlastic, dark)
	Kit.Ellipsoid(levi, face * CF(0, -46 * S, 26 * S), V3(42, 130, 48) * S, DEEP, M.SmoothPlastic, dark)
	for i = -3, 3 do
		P(levi, face * CF(i * 3.6 * S, -9 * S, (-30 + math.abs(i) * 2.4) * S) * ANG(rad(180), 0, 0), V3(1.2, 5, 1.2) * S, RGB(170, 180, 160), M.SmoothPlastic, dark)
	end
	for i = 0, 5 do
		P(levi, face * CF(0, (18 - i * 1.5) * S, (6 + i * 9) * S) * ANG(rad(-30), 0, 0), V3(1.6, 14 - i, 6) * S, DEEP, M.SmoothPlastic, dark)
	end
	for _, x in { -1, 1 } do
		local eye = Kit.Ellipsoid(levi, face * CF(x * 16 * S, 7 * S, -26 * S) * ANG(0, rad(x * 25), 0), V3(5, 3.4, 6) * S, RGB(210, 255, 120), M.Neon, glow)
		Kit.Tag(Kit.Light(eye, RGB(200, 255, 140), 3, 60), "WPulse", { Min = 2, Max = 4.5, Speed = 0.35 })
	end
	levi.WorldPivot = CF(at)
	Kit.Tag(levi, "WBob", { Amp = 3, Speed = 0.15 })
	for i, spot in { { ABYSS - 19, 214 }, { ABYSS + 18, 210 }, { ABYSS + 5, 238 } } do
		local m = Kit.Model("GiantTentacle", a)
		local foot = polar(c, spot[1], spot[2], -160)
		local sway = V3(-sin(rad(spot[1])), 0, cos(rad(spot[1])))
		Kit.Tube(m, Kit.CurvePts(foot, foot + V3(0, 230 + i * 16, 0), function(t)
			return sway * 26 * sin(2 * pi * t) * (i % 2 == 0 and -1 or 1) + (c - foot) * V3(1, 0, 1) * 0.12 * t * t
		end, 12), 20, 3, DEEP, M.SmoothPlastic, dark)
		m.WorldPivot = CF(foot)
		Kit.Tag(m, "WSwing", { Axis = i % 2 == 0 and "X" or "Z", Angle = 3, Speed = 0.12 + i * 0.03 })
	end
	local back = Kit.Model("Leviathan", a)
	local bf = facing(c, 348, 118, WY)
	for i = -1, 1 do
		Kit.Ellipsoid(back, bf * CF(i * 15, -1 + math.abs(i) * -1.5, 0), V3(16, 7, 10), DEEP, M.SmoothPlastic, dark)
		for j = -1, 1 do
			P(back, bf * CF(i * 15 + j * 4, 3.2 - math.abs(i) * 1.4, 0) * ANG(0, 0, rad(-j * 12)), V3(0.6, 4 - math.abs(j), 1.4), DEEP, M.SmoothPlastic, dark)
		end
	end
	back.WorldPivot = bf
	Kit.Tag(back, "WBob", { Amp = 1, Speed = 0.25 })

	-- GLOWING GROWTH: egg pods and fleshy stalks on the shore, glowing kelp rising out of the
	-- water, glowing veins down the cavern walls
	for k = 0, 11 do
		local deg = k * 30 + 15 + rng:NextNumber(-6, 6)
		if not inAbyss(deg, 4) then
			local at = polar(c, deg, POOL + rng:NextNumber(2, 8), WY + 2)
			local color = k % 2 == 0 and VIOLET or TEAL
			for _ = 1, rng:NextInteger(3, 5) do
				local s = rng:NextNumber(2, 5)
				Kit.Ellipsoid(a, CF(at + V3(rng:NextNumber(-4, 4), s * 0.4, rng:NextNumber(-4, 4))) * ANG(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), 0), V3(s, s * 1.3, s), color, M.Neon, { NoCollide = true, Shadow = false, Transparency = 0.25 })
			end
			if k % 2 == 0 then
				lamp(at + V3(0, 4, 0), color, 1.4, 26)
			end
			plants(at + V3(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6)), GREEN, 1.6, false)
			-- a vein up the wall behind
			local wall = polar(c, deg, 174, 0)
			local p = wall + V3(0, WY + 2, 0)
			for _ = 1, 4 do
				local q = p + V3(rng:NextNumber(-4, 4), rng:NextNumber(8, 16), rng:NextNumber(-4, 4))
				cyl(a, p, q, 0.6, color, M.Neon, glow)
				p = q
			end
		end
	end
	for _ = 1, 16 do
		local deg = rng:NextNumber(0, 360)
		if clearOfLanes(deg, 8) and not inAbyss(deg) then
			local m = Kit.Model("Kelp", a)
			local foot = polar(c, deg, rng:NextNumber(64, 148), WY - 8)
			local h = rng:NextNumber(14, 30)
			local lean = V3(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
			local tip = foot + V3(0, h, 0) + lean
			Kit.Curve(m, foot, tip, lean * 0.5 + V3(1.2, 0, 0), 0.9, 0.3, RGB(30, 90, 70), M.SmoothPlastic, 3, glow)
			for j = 1, 3 do
				ball(m, foot:Lerp(tip, 0.45 + j * 0.16) + V3(0.6, 0, 0), 0.8, GREEN, M.Neon, glow)
			end
			m.WorldPivot = CF(foot)
			Kit.Tag(m, "WSwing", { Axis = rng:NextNumber() < 0.5 and "X" or "Z", Angle = 5, Speed = rng:NextNumber(0.3, 0.6) })
		end
	end

	-- THE LIGHT on the fight: spirit lanterns hung on long chains over the ring's corners
	for _, corner in core.Corners do
		local at = c + corner * 0.9 + V3(0, 32, 0)
		cyl(a, at + V3(0, 1.2, 0), at + V3(0, ROOF - 32, 0), 0.25, DARK, M.Metal, glow)
		P(a, CF(at), V3(2.6, 2.4, 2.6), DARK, M.CorrodedMetal)
		local flame = ball(a, at - V3(0, 0.8, 0), 1.6, RGB(170, 255, 235), M.Neon, glow)
		Kit.Light(flame, RGB(170, 255, 235), 2.4, 56, { Kind = "SpotLight", Face = Enum.NormalId.Bottom, Angle = 80 })
	end
	lamp(c + V3(0, 46, 0), RGB(150, 230, 220), 1.1, 60)

	-- MIST lying on the water, spores in the air
	for k = 0, 9 do
		Kit.Emitter(a, CF(polar(c, k * 36 + 18, rng:NextNumber(80, 140), WY + 1)), V3(60, 2, 60), Kit.TEX.Smoke, {
			Color = ColorSequence.new(RGB(110, 180, 180)),
			LightEmission = 0.2,
			Size = NumberSequence.new(10, 22),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.78), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(10, 14),
			Rate = 2.5,
			Speed = NumberRange.new(0.3, 1),
			Acceleration = V3(0.4, 0.05, 0.2),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-6, 6),
		})
	end
	Kit.Emitter(a, CF(c + V3(0, 30, 0)), V3(260, 50, 260), Kit.TEX.Spark, Kit.MotesFX(TEAL, 18, 0.3, 0.18))
	core.EntranceReach = 56 -- (along the causeways)
	return core
end

------------------------------------------------------------------------------------------
Arenas.Builders = {
	ColossusDome = colossusDome,
	UndergroundPit = undergroundPit,
	IronworksFurnace = ironworksFurnace,
	StormbreakSummit = stormbreakSummit,
	MirrorChamber = mirrorChamber,
	DrownedVault = drownedVault,
}

function Arenas.Build(themeId: string, origin: Vector3, seed: number)
	local builder = Arenas.Builders[themeId]
	assert(builder, "unknown Underground arena " .. tostring(themeId))
	local root = Workspace:FindFirstChild("UndergroundArenas") or Kit.Folder("UndergroundArenas", Workspace)
	local a = Kit.Model(themeId .. "_" .. seed, root)
	local core = builder(a, origin, Random.new(seed))
	local screens = {}
	for _, d in a:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "UGBoard" then
			table.insert(screens, d)
		end
	end
	local entrances = { Arenas.FindEntrance(a, origin, core, 1), Arenas.FindEntrance(a, origin, core, 2) }
	local spectators = Arenas.SpectatorBox(a, origin, core)
	return { Model = a, Theme = themeId, Center = core.Center, Starts = core.Starts, Booths = core.Booths, Screens = screens, Entrances = entrances, SpectatorSpots = spectators }
end

-- THE SPECTATORS' BOX (UndergroundService:Spectate): a raised glass-floored platform off the
-- neutral corner, over the crowd, where anyone watching a fight from the district stands.
-- Returns the spots to stand them on (feet level, facing the ring).
function Arenas.SpectatorBox(a: Model, c: Vector3, core)
	local m = Kit.Model("SpectatorBox", a)
	local corner = core.Corners[3]
	local out = V3(corner.X, 0, corner.Z).Unit
	local at = c + out * (corner.Magnitude + 12) + V3(0, 13, 0)
	local face = CFrame.lookAt(at, V3(c.X, at.Y, c.Z))
	local L, C = Kit.Frame(face)
	P(m, C(0, -0.25, 0), V3(12, 0.5, 9), RGB(170, 200, 230), M.Glass, { Transparency = 0.55, Name = "BoxFloor" })
	for _, x in { -5.8, 5.8 } do
		for _, z in { -4.3, 4.3 } do
			cyl(m, L(x, -13.5, z), L(x, -0.5, z), 0.6, RGB(50, 48, 56), M.Metal)
		end
	end
	-- the rail on three sides (open at the back where you'd come up)
	for _, rail in { { V3(0, 1.6, -4.4), V3(12, 0.3, 0.3) }, { V3(-5.9, 1.6, 0), V3(0.3, 0.3, 9) }, { V3(5.9, 1.6, 0), V3(0.3, 0.3, 9) } } do
		P(m, C(rail[1].X, rail[1].Y, rail[1].Z), rail[2], RGB(255, 200, 80), M.Neon, glow)
	end
	P(m, C(0, 0.8, -4.4), V3(12, 1.6, 0.2), RGB(150, 190, 230), M.Glass, { Transparency = 0.6 })
	Kit.Sign(m, C(0, 6.5, 4.4), V3(10, 1.6, 0.2), "SPECTATORS", RGB(255, 210, 90), { Color = RGB(14, 10, 14) })
	local lamp = P(m, C(0, 5.8, 3.8), V3(6, 0.3, 1), RGB(255, 235, 200), M.Neon, glow)
	Kit.Light(lamp, RGB(255, 230, 190), 1.2, 14)
	local spots = {}
	for _, x in { -3.5, 3.5, -1.2, 1.2 } do
		table.insert(spots, CFrame.lookAt(L(x, 0, 1.5), V3(c.X, at.Y, c.Z)))
	end
	return spots
end

-- THE WALK-OUT: for the cinematic entrance (UndergroundService:RunEntrance), a straight walk
-- on the venue floor that ends at ringside behind this side's corner. Found by testing the
-- built arena rather than written per venue: candidate lines fanning out from the corner's
-- diagonal, each checked for floor all the way along and for nothing solid at body height.
-- Returns { From, To } (floor-level CFrames: From faces the walk, To faces the ring), or the
-- corner itself (no walk) when nothing fits.
local ENTRANCE = { Ends = { 44, 50, 56, 62, 68, 74 }, Angles = { 0, 18, -18, 32, -32, 46, -46, 60, -60, 72, -72 }, Lengths = { 26, 21, 16, 12 } }

function Arenas.FindEntrance(a: Model, c: Vector3, core, side: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { a }
	local corner = core.Corners[side]
	local diagonal = V3(corner.X, 0, corner.Z).Unit
	-- (a venue built round its walk-outs names how far out they start: that is tried first)
	local ends = ENTRANCE.Ends
	if core.EntranceReach then
		ends = table.clone(ENTRANCE.Ends)
		table.insert(ends, 1, core.EntranceReach)
	end
	-- the venue floor under a point (nil: no floor, or something other than floor there)
	local function floorAt(p: Vector3): number?
		local hit = Workspace:Raycast(V3(p.X, c.Y + 7, p.Z), V3(0, -12, 0), params)
		if not hit or hit.Position.Y > c.Y + 1.2 or hit.Position.Y < c.Y - 2.5 then
			return nil
		end
		return hit.Position.Y
	end
	for _, reach in ends do
		for _, angle in ENTRANCE.Angles do
			local dir = (CFrame.Angles(0, rad(angle), 0) * CFrame.new(diagonal)).Position.Unit
			local stop = c + dir * reach
			local stopY = floorAt(stop)
			if stopY then
				for _, length in ENTRANCE.Lengths do
					local start = stop + dir * length
					local ok = true
					for k = 0, length, 3 do
						local y = floorAt(stop + dir * k)
						if not y or math.abs(y - stopY) > 1.6 then
							ok = false
							break
						end
					end
					-- (a body-sized box swept down the walk: walls, crowd, machinery all stop it)
					-- (both ways: a cast can't see a part it starts inside)
					if ok then
						local a1, b1 = V3(start.X, stopY + 3.6, start.Z) + dir, V3(stop.X, stopY + 3.6, stop.Z) - dir * 2
						local inward = Workspace:Blockcast(CFrame.lookAt(a1, b1), V3(5, 5, 1), b1 - a1, params)
						local outward = Workspace:Blockcast(CFrame.lookAt(b1, a1), V3(5, 5, 1), a1 - b1, params)
						ok = inward == nil and outward == nil
					end
					if ok then
						local floorStop = V3(stop.X, stopY, stop.Z)
						local floorStart = V3(start.X, stopY, start.Z)
						return { From = CFrame.lookAt(floorStart, floorStop), To = CFrame.lookAt(floorStop, floorStop - dir), Dir = -dir }
					end
				end
			end
		end
	end
	-- (a tight venue with nothing clear outside the ring: the walk is inside it instead, from
	-- the corner post out to the fighter's mark)
	warn(("[UndergroundArenas] no walk-out outside the ring for side %d in %s: walking out from the corner post"):format(side, a.Name))
	local mark = core.Starts[side]
	local post = V3(c.X, core.FloorY, c.Z) + V3(corner.X, 0, corner.Z) * 0.9
	return { From = CFrame.lookAt(post, mark.Position), To = mark, Dir = mark.LookVector }
end

return Arenas
