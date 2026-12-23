--[[
	MotionProfiles  (ModuleScript, data only)
	Location: ReplicatedStorage/Shared/MotionProfiles

	HOW A NIGHTMARE'S BODY CARRIES ITSELF, by what it's built from. Read by the client's
	Gait (locomotion, idle, follow-through) and available to anything else that needs to
	know how heavy a body feels.

	  PartBulk      how much mass each part puts on the body, 0 (featherweight) .. 1 (massive)
	  SlotWeight    how much each slot counts toward the whole body's bulk
	  Gaits         per body plan: the gaits it moves in, by ground speed (blended between)
	  Idle          breathing and fidgeting, from light (Bulk 0) to heavy (Bulk 1)
	  Wings         how fast each pair of wings beats

	A body's Bulk changes everything about how it moves: a heavy one breathes slow and deep,
	plants its feet hard, leans less, swings its arms less and takes longer to settle; a light
	one is quick, twitchy and springy.

	Angles in degrees, distances in studs, speeds in studs per second.
]]

local MotionProfiles = {}

MotionProfiles.PartBulk = {
	-- Cores
	WoodenBody = 0.45,
	PeeperOrb = 0.2,
	ReinforcedCore = 0.75,
	ReactorHeart = 0.65,
	CrystalShell = 0.6,
	ObsidianHeart = 0.85,
	-- Heads
	CrackedSkull = 0.35,
	ElectricJaw = 0.5,
	FrostHorns = 0.55,
	ScrapVisor = 0.5,
	DragonSkull = 0.6,
	-- Arms
	RustyClaw = 0.45,
	ShadowTentacle = 0.25,
	DemonicClaws = 0.5,
	MagneticClaw = 0.55,
	TitanHammerArm = 0.95,
	InfernoGauntlet = 0.9,
	-- Legs
	JellyLegs = 0.25,
	DriftingWisp = 0.1,
	PhantomLegs = 0.3,
	ScrapLegs = 0.7,
	MangyHoundLegs = 0.4,
	VenomousSpiderLegs = 0.3,
	-- Back / Tail
	TinyBatWings = 0.15,
	VoidWings = 0.3,
	PhoenixWings = 0.35,
	BentMetalTail = 0.5,
	ScorpionTail = 0.45,
}

MotionProfiles.SlotWeight = { Core = 3, Legs = 2, RightArm = 1.2, LeftArm = 1.2, Head = 1, Back = 0.5, Tail = 0.6 }

-- Each gait: Speed (where it's fully in), Swing (each leg's swing each way at a full stride),
-- Duty (the share of the cycle a foot is on the ground: over 0.5 walks, under 0.5 has a
-- moment in the air), Lift (how high a swinging foot clears the floor), Lean (forward lean
-- of the body), ArmSwing / Elbow (arm drive, biped), Twist (shoulders counter-turning the
-- hips), Bank (leaning into a turn), Offsets (when in the cycle each leg comes down).
-- A heavy body takes the lower end of everything (Gait scales by Bulk).
MotionProfiles.Gaits = {
	Biped = {
		{ Name = "Walk", Speed = 6, Swing = 24, Duty = 0.62, Lift = 0.22, Lean = 4, ArmSwing = 20, Elbow = 12, Twist = 6, Bank = 6, Offsets = { R = 0, L = 0.5 } },
		{ Name = "Run", Speed = 15, Swing = 34, Duty = 0.4, Lift = 0.45, Lean = 11, ArmSwing = 46, Elbow = 70, Twist = 9, Bank = 12, Offsets = { R = 0, L = 0.5 } },
		{ Name = "Sprint", Speed = 22, Swing = 42, Duty = 0.32, Lift = 0.6, Lean = 17, ArmSwing = 60, Elbow = 85, Twist = 11, Bank = 16, Offsets = { R = 0, L = 0.5 } },
	},
	-- four legs: a walk puts each foot down in turn (hind, fore, hind, fore), a trot moves the
	-- diagonal pairs together, a gallop brings the hind pair down close together and then the
	-- fore pair, the back flexing between them
	Quadruped = {
		{ Name = "Walk", Speed = 6, Swing = 22, Duty = 0.72, Lift = 0.2, Lean = 2, Spine = 2, Bank = 5, Offsets = { BL = 0, FL = 0.25, BR = 0.5, FR = 0.75 } },
		{ Name = "Trot", Speed = 13, Swing = 30, Duty = 0.46, Lift = 0.35, Lean = 4, Spine = 3, Bank = 9, Offsets = { BL = 0, FR = 1.0, BR = 0.5, FL = 0.5 } },
		{ Name = "Gallop", Speed = 21, Swing = 40, Duty = 0.3, Lift = 0.5, Lean = 6, Spine = 9, Bank = 13, Offsets = { BL = 0, BR = 0.12, FL = 0.55, FR = 0.67 } },
	},
	-- legs splayed out to the side (a spider: Gait.luau foreAft): alternating diagonal pairs, the way a
	-- real one walks, each foot down only as long as its short room fore and aft lasts. (On the hound's
	-- one-foot-at-a-time walk it was down 72% of the cycle and got dragged: 13-30% slips circling.)
	Splayed = {
		{ Name = "Walk", Speed = 6, Swing = 22, Duty = 0.56, Lift = 0.22, Lean = 1, Spine = 1, Bank = 4, Offsets = { BL = 0, FR = 0.04, BR = 0.5, FL = 0.54 } },
		{ Name = "Trot", Speed = 13, Swing = 30, Duty = 0.46, Lift = 0.35, Lean = 3, Spine = 2, Bank = 7, Offsets = { BL = 0, FR = 0.04, BR = 0.5, FL = 0.54 } },
		{ Name = "Gallop", Speed = 21, Swing = 40, Duty = 0.36, Lift = 0.45, Lean = 4, Spine = 4, Bank = 9, Offsets = { BL = 0, FR = 0.04, BR = 0.5, FL = 0.54 } },
	},
}

-- BOSSES THAT WALK ON THE GAIT'S PLANTED FEET, each with a stride of its own (what the rest of its
-- body does over them is its own too: BossMotion). MaxStride / SettleStep / Bulk as below;
-- Impact: how hard each footfall drops the body (studs per second); Ride: how much lower than
-- full height it carries itself, of its leg's length.
MotionProfiles.Bosses = {
	-- tons of scrap on short thick legs: long slow strides, each foot hauled up high and dropped
	ScrapTitan = {
		Archetype = "Biped", Bulk = 1, MaxStride = 0.58, SettleStep = 0.9, Impact = 5.5, Ride = 0.05,
		Gaits = {
			{ Name = "Trudge", Speed = 9, Swing = 40, Duty = 0.6, Lift = 1.7, Lean = 5, Twist = 9, Bank = 5, Offsets = { R = 0, L = 0.5 } },
			{ Name = "Overdrive", Speed = 13, Swing = 46, Duty = 0.54, Lift = 2.1, Lean = 12, Twist = 13, Bank = 8, Offsets = { R = 0, L = 0.5 } },
		},
	},
	-- a big hunting cat of lightning: it stalks low, one silent paw at a time, breaks into a loping
	-- run and, supercharged, a full bound, hind paws landing past where the front ones were
	StormBeast = {
		Archetype = "Quadruped", Bulk = 0.5, MaxStride = 0.5, SettleStep = 0.7, Impact = 1.6, Ride = 0.1,
		Gaits = {
			{ Name = "Stalk", Speed = 7, Swing = 26, Duty = 0.68, Lift = 0.7, Lean = 1, Spine = 2, Bank = 4, Offsets = { BL = 0, FL = 0.25, BR = 0.5, FR = 0.75 } },
			{ Name = "Lope", Speed = 15, Swing = 34, Duty = 0.42, Lift = 1.1, Lean = 3, Spine = 6, Bank = 9, Offsets = { BL = 0, BR = 0.18, FL = 0.5, FR = 0.68 } },
			{ Name = "Bound", Speed = 20, Swing = 42, Duty = 0.32, Lift = 1.5, Lean = 5, Spine = 10, Bank = 12, Offsets = { BL = 0, BR = 0.1, FL = 0.52, FR = 0.62 } },
		},
	},
}

-- How far the gait's stride really carries the body: when it's turning on the spot or just
-- shuffling, its feet still step (MinSpeed: below this it stands and only steps to settle).
MotionProfiles.MinSpeed = 0.8
MotionProfiles.SettleStep = 0.45 -- a planted foot this far from where it should stand gets a step
MotionProfiles.MaxReach = 0.92 -- of the leg's length: a planted foot past this has to come up
MotionProfiles.MaxGive = 0.2 -- of the leg's length: how far a hip can ride up into the body (a rigid leg's "knee")
MotionProfiles.MaxStride = 0.42 -- of the leg's length: the furthest a foot travels either side of the hip per stance

-- IDLE: light (Bulk 0) -> heavy (Bulk 1)
MotionProfiles.Idle = {
	BreathRate = { 0.42, 0.17 }, -- breaths per second
	BreathDepth = { 0.035, 0.09 }, -- studs the body rises
	BreathPitch = { 1.2, 2.6 }, -- degrees the chest opens
	Sway = { 0.05, 0.12 }, -- studs of slow weight shift from foot to foot
	SwayRate = { 0.23, 0.09 },
	GlanceEvery = { { 0.8, 2.2 }, { 2.5, 5.5 } }, -- seconds between head turns
	GlanceSize = { 28, 16 }, -- degrees
	GlanceSpeed = { 14, 4 }, -- how fast the head gets there (spring rate)
}

MotionProfiles.Wings = {
	TinyBatWings = { Rate = 10, Spread = 18 },
	VoidWings = { Rate = 5.5, Spread = 26 },
	PhoenixWings = { Rate = 4.2, Spread = 32 },
}

-- The whole body's bulk (0..1) from its parts ({ [slot] = partId }).
function MotionProfiles.BulkOf(parts): number
	local total, weight = 0, 0
	for slot, w in MotionProfiles.SlotWeight do
		local id = parts[slot]
		local bulk = id and MotionProfiles.PartBulk[id]
		if bulk then
			total += bulk * w
			weight += w
		end
	end
	return weight > 0 and total / weight or 0.45
end

-- "Core=WoodenBody,Head=CrackedSkull,..." (the model's BodyParts attribute) -> { [slot] = id }
function MotionProfiles.ParseParts(text: string?)
	local parts = {}
	for slot, id in string.gmatch(text or "", "(%w+)=(%w+)") do
		parts[slot] = id
	end
	return parts
end

function MotionProfiles.Lerp(range, t: number): number
	return range[1] + (range[2] - range[1]) * t
end

return MotionProfiles
