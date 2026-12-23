--[[
	MawPoses  (ModuleScript, data only)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/MawPoses

	THE ABYSSAL MAW's own animations: its attacks, how it takes a hit, breaks and dies. A worm: it has no
	feet to stand on and nothing to brace with, so everything it does is a wave that starts at the floor and
	arrives at the mouth. It coils before it strikes, it strikes with its whole length, and the
	tentacles come after the body like whips after a hand. The four jaws are its face: shut, it is thinking;
	open, it is hungry. Read by BossPoses (as BossPoses.AbyssalMaw), played by NightmareAnimator at the speed
	that lands each "Hit" marker on the server's impact.

	Rig (Services/Bosses/AbyssalMaw.BuildModel): Joint_Core (+ Joint_CorePos), Sub_Body_1 (at the floor),
	Sub_Body_2, Sub_Body_3, Joint_Head, Sub_Petal_U / D / L / R (the jaws: +X opens, 115 wide open), and two
	tentacles of six joints: Joint_<side>Arm then Sub_<side>Arm_2 .. _6 (+X curls forward and up).

	It is written in whole-body terms (m() below) and turned into joints here, so the clips are plain keys
	like every other's.
]]

local Maw = {}

local SHARE = { 0.28, 0.34, 0.38 } -- (how a bend is spread up the body)
local CURL = { 0.14, 0.18, 0.21, 0.23, 0.24 } -- (and along a tentacle: tightest at the end)

-- One key. `rise` studs up out of the floor; `lean` degrees the whole body bends (+ back, - forward);
-- `turn` (+ left) and `roll` (+ left); `head` { up, left, tilt } ON TOP of the bend, or `look`: how far up it faces
-- whatever the body does; `open` the jaws; R / L the tentacles { up, out, curl, sway }: `up` in the world (0 hanging, 90
-- straight ahead, 180 overhead), whatever the body does; `curl` and `sway` in all, over the length.
local function m(t: number, o)
	local lean, roll = o.lean or 0, o.roll or 0
	local head = o.head or { (o.look or 0) - lean, 0, 0 }
	local key = {
		T = t, Joint_CorePos = { 0, o.rise or 0, o.back or 0 }, Joint_Core = { 0, o.turn or 0, 0 },
		Joint_Head = { math.clamp(head[1], -60, 78), head[2], head[3] },
	}
	for i, share in SHARE do
		key["Sub_Body_" .. i] = { lean * share, (o.twist or 0) * share, roll * share }
	end
	local open = o.open or 18
	key.Sub_Petal_U, key.Sub_Petal_D = { open, 0, 0 }, { open * (o.gape or 1), 0, 0 }
	key.Sub_Petal_L, key.Sub_Petal_R = { open, 0, 0 }, { open, 0, 0 }
	for side, a in { RightArm = o.R or o.both, LeftArm = o.L or o.both } do
		local s = side == "RightArm" and 1 or -1
		key["Joint_" .. side] = { a[1] - lean, 0, a[2] * s }
		for i, share in CURL do
			key["Sub_" .. side .. "_" .. (i + 1)] = { a[3] * share, 0, (a[4] or 0) * share * s }
		end
	end
	return key
end
local function clip(duration: number, markers, keys)
	return { Duration = duration, Curve = "Spline", Punched = true, Markers = markers, Keys = keys }
end

-- How it holds itself (BossMotion.AbyssalMaw moves about this): leaning out over you, tentacles coiled
-- up in front of it.
local COILED = { 42, 28, 175, 0 }
Maw.REST = { lean = -10, look = 0, open = 18, both = COILED }
local function rest(t: number)
	return m(t, Maw.REST)
end

-- (shared moments)
local REARED = { rise = 2, lean = 20, look = 28, open = 60, both = { 172, 16, 80 } } -- tentacles thrown back over it
local SLAMMED = { rise = -1, lean = -50, look = -8, open = 95, both = { 58, 6, 22 } } -- and laid out along the floor
local BITE = { rise = -0.7, lean = -78, look = -48, open = 2, both = { 40, 44, 70 } }
local function with(base, changes)
	local o = table.clone(base)
	for k, v in changes do
		o[k] = v
	end
	return o
end

------------------------------------------------------------------------------------------
-- ATTACKS
------------------------------------------------------------------------------------------
-- BURROW: it rears up, arches right over and goes down head first where it stood, its body pouring down
-- after it, the tentacles last. (The server takes it away at 0.85.)
Maw.Burrow = clip(1.0, { { 0.3, "Hit" }, { 0.42, "Whoosh" }, { 0.55, "Land" } }, {
	rest(0),
	m(0.24, { rise = 3, lean = 20, look = 40, open = 70, both = { 150, 34, 60 } }),
	m(0.36, { rise = 2.5, lean = -40, look = -60, open = 20, both = { 150, 24, 50 } }),
	m(0.52, { rise = -2, lean = -135, look = -170, open = 0, both = { 120, 20, 40 } }),
	m(0.7, { rise = -12, lean = -150, look = -178, open = 0, both = { 165, 14, 10 } }),
	m(0.86, { rise = -27, lean = -150, look = -178, open = 0, both = { 178, 6, 0 } }),
	m(1.0, { rise = -30, lean = -150, look = -178, open = 0, both = { 178, 6, 0 } }),
})
-- ERUPT: straight up out of the floor under them, all its length at once, jaws thrown wide, tentacles
-- dragged up after it; it hangs there, then the weight of it comes down.
Maw.Erupt = clip(1.4, { { 0.05, "Hit" }, { 0.05, "Land" }, { 0.62, "Land" } }, {
	m(0, { rise = -18, lean = 0, look = 80, open = 40, both = { 20, 10, 0 } }),
	m(0.05, { rise = -4, lean = 4, look = 86, open = 100, both = { 40, 14, -20 } }),
	m(0.17, { rise = 7, lean = 10, look = 84, open = 118, both = { 120, 40, -70 } }),
	m(0.32, { rise = 6, lean = 13, look = 70, open = 112, both = { 165, 56, 20 } }),
	m(0.62, { rise = -1.8, lean = -26, look = -14, open = 50, both = { 70, 62, 40 } }),
	m(0.8, { rise = -0.4, lean = -16, look = 2, open = 34, both = { 48, 46, 120 } }),
	rest(1.4),
})
-- TENTACLE SLAM: it draws down into itself, throws both tentacles back over its head, and the body comes
-- down first, the tentacles cracking down after it along the floor.
Maw.TentacleSlam = clip(1.9, { { 0.92, "Whoosh" }, { 1.1, "Hit" }, { 1.1, "Land" } }, {
	rest(0),
	m(0.32, { rise = -1.6, lean = -22, look = 6, open = 6, both = { 26, 40, 150 } }),
	m(0.76, REARED),
	m(0.9, with(REARED, { rise = 2.3, lean = 23, both = { 176, 14, 100 } })),
	m(1.0, { rise = 0.6, lean = -22, look = 8, open = 80, both = { 128, 9, 100 } }),
	m(1.1, SLAMMED),
	m(1.18, with(SLAMMED, { rise = -1.4, lean = -54, both = { 62, 8, 12 } })),
	m(1.42, with(SLAMMED, { lean = -46, open = 50, both = { 56, 12, 34 } })),
	rest(1.9),
})
-- ABYSSAL INHALE: it leans out over them and BLOOMS, all four jaws laid back, tentacles spread to gather
-- them in; the whole throat pulses as it draws; then it goes down over whatever came, and shuts.
Maw.Inhale = clip(2.6, { { 1.2, "Hit" }, { 1.72, "Whoosh" }, { 1.9, "JawSnap" }, { 1.9, "Land" } }, {
	rest(0),
	m(0.4, { rise = -1, lean = -20, look = 0, open = 0, both = { 40, 34, 160 } }),
	m(0.9, { rise = 1.6, lean = 14, look = 0, open = 104, both = { 92, 78, 24, 20 } }),
	m(1.2, { rise = 2.2, lean = 20, look = 4, open = 118, both = { 96, 84, 10, 30 } }),
	m(1.34, { rise = 1.8, lean = 15, look = 0, open = 100, both = { 88, 66, 24, 0 } }),
	m(1.48, { rise = 2.2, lean = 20, look = 4, open = 118, both = { 84, 44, 40, -20 } }),
	m(1.7, { rise = 2.6, lean = 24, look = 14, open = 118, both = { 76, 24, 70, -30 } }),
	m(1.9, BITE),
	m(1.98, with(BITE, { rise = -0.8, lean = -81, open = 0 })),
	m(2.16, with(BITE, { rise = -0.6, lean = -66, open = 12 })),
	rest(2.6),
})
-- INK SPIT: it swallows back, jaws shut over it, the bulge of it going up the neck; and coughs it out,
-- three times, each at someone else.
Maw.InkSpit = clip(1.8, { { 0.85, "Whoosh" }, { 1.0, "Hit" } }, {
	rest(0),
	m(0.45, { rise = -0.8, lean = 6, look = -26, open = 0, both = { 36, 34, 165 } }),
	m(0.84, { rise = 1.2, lean = 26, look = 26, open = 4, both = { 44, 44, 150 } }),
	m(1.0, { rise = 0.4, lean = -26, look = 8, open = 88, both = { 30, 38, 140 } }),
	m(1.1, { rise = 0.8, lean = 4, look = 14, open = 10, turn = 8, both = { 40, 36, 160 } }),
	m(1.2, { rise = 0.4, lean = -24, look = 8, open = 84, turn = 14, both = { 30, 38, 140 } }),
	m(1.3, { rise = 0.8, lean = 4, look = 14, open = 10, turn = -6, both = { 40, 36, 160 } }),
	m(1.4, { rise = 0.4, lean = -24, look = 8, open = 84, turn = -14, both = { 30, 38, 140 } }),
	rest(1.8),
})
-- ABYSS POOLS: up, over, and its whole face driven into the floor; braced on both tentacles it heaves the
-- dark out into the ground, twice.
Maw.AbyssPools = clip(1.6, { { 0.8, "Whoosh" }, { 1.0, "Hit" }, { 1.0, "Land" } }, {
	rest(0),
	m(0.3, { rise = -0.8, lean = 4, look = -10, open = 4, both = { 60, 40, 130 } }),
	m(0.66, { rise = 2.6, lean = 22, look = 40, open = 50, both = { 128, 48, 60 } }),
	m(1.0, { rise = -1.5, lean = -112, look = -88, open = 70, both = { 46, 58, 44 } }),
	m(1.1, { rise = -2.2, lean = -114, look = -90, open = 40, both = { 52, 62, 34 } }),
	m(1.2, { rise = -1.2, lean = -108, look = -86, open = 74, both = { 44, 58, 48 } }),
	m(1.32, { rise = -2, lean = -112, look = -88, open = 44, both = { 50, 60, 38 } }),
	rest(1.6),
})
-- THE ABYSS OPENS: it goes down into the floor as if it had been hurt, and comes up to its full height,
-- everything open, screaming at the roof, the tentacles tearing at the air.
Maw.Roar = clip(2.0, { { 0.3, "Hit" }, { 0.4, "Roar" } }, {
	rest(0),
	m(0.15, { rise = -3, lean = -28, look = -30, open = 0, both = { 40, 30, 180 } }),
	m(0.34, { rise = 5, lean = 12, look = 70, open = 118, both = { 160, 50, -40 } }),
	m(0.62, { rise = 5.4, lean = 14, look = 74, open = 108, roll = 16, R = { 172, 34, 60, -40 }, L = { 128, 70, -60, 40 } }),
	m(0.9, { rise = 5, lean = 14, look = 74, open = 118, roll = -16, R = { 128, 70, -60, 40 }, L = { 172, 34, 60, -40 } }),
	m(1.18, { rise = 5.4, lean = 14, look = 74, open = 108, roll = 13, R = { 168, 34, 60, -40 }, L = { 124, 66, -50, 40 } }),
	m(1.5, { rise = 2, lean = 2, look = 24, open = 80, both = { 90, 50, 60 } }),
	rest(2.0),
})
-- ABYSSAL LASH: wound right round to one side and let go: the right one across, the left one back through
-- where it was, and then both of them over the top.
local WOUND, LOOSE, ACROSS, PAST = { 74, 100, 16, 80 }, { 70, 54, 6, 110 }, { 66, -4, 0, 24 }, { 62, -52, 6, -50 }
Maw.AbyssalLash = clip(2.4, { { 0.55, "Whoosh" }, { 0.7, "Hit" }, { 0.95, "Whoosh" }, { 1.1, "Strike" }, { 1.55, "Whoosh" }, { 1.7, "Land" } }, {
	rest(0),
	m(0.4, { lean = 4, look = 4, head = { -2, 24, 0 }, turn = -40, open = 34, R = WOUND, L = { 48, 30, 150 } }),
	m(0.58, { lean = -8, head = { 6, 6, 0 }, turn = -8, roll = -5, open = 60, R = LOOSE, L = { 50, 34, 140 } }),
	m(0.7, { rise = -0.5, lean = -22, head = { 18, -14, 0 }, turn = 26, roll = 4, open = 84, R = ACROSS, L = { 62, 60, 80 } }),
	m(0.84, { rise = -0.4, lean = -14, head = { 12, -24, 0 }, turn = 42, open = 40, R = PAST, L = WOUND }),
	m(0.98, { lean = -8, head = { 6, -6, 0 }, turn = 8, roll = 5, open = 60, R = { 64, -20, 40, -20 }, L = LOOSE }),
	m(1.1, { rise = -0.5, lean = -22, head = { 18, 14, 0 }, turn = -26, roll = -4, open = 84, R = { 80, 30, 70 }, L = ACROSS }),
	m(1.2, { rise = -0.2, lean = -14, head = { 12, 12, 0 }, turn = -30, open = 50, R = { 120, 30, 80 }, L = PAST }),
	m(1.45, with(REARED, { turn = -4 })),
	m(1.6, { rise = 0.6, lean = -22, look = 8, open = 80, both = { 128, 9, 100 } }),
	m(1.7, SLAMMED),
	m(1.78, with(SLAMMED, { rise = -1.4, lean = -54, both = { 62, 8, 12 } })),
	m(2.0, with(SLAMMED, { lean = -46, open = 50, both = { 56, 12, 34 } })),
	rest(2.4),
})
-- DEVOUR: down on them, up with its mouth full, down again further; and what it didn't want, spat back.
Maw.Devour = clip(2.6, { { 0.6, "Whoosh" }, { 0.8, "Hit" }, { 0.8, "JawSnap" }, { 1.4, "JawSnap" }, { 2.0, "Strike" } }, {
	rest(0),
	m(0.3, { rise = -1, lean = -4, look = -10, open = 0, both = { 44, 36, 160 } }),
	m(0.6, { rise = 2.4, lean = 24, look = 20, open = 112, both = { 96, 66, 40 } }),
	m(0.8, BITE),
	m(0.87, with(BITE, { rise = -0.8, lean = -82, open = 0 })),
	-- (it wrenches it about)
	m(1.0, with(BITE, { rise = 0, lean = -40, look = -10, roll = 16, open = 0, both = { 50, 50, 90 } })),
	m(1.2, { rise = 2.2, lean = 20, look = 24, roll = -8, open = 112, both = { 92, 60, 50 } }),
	m(1.4, with(BITE, { back = -1.5 })),
	m(1.47, with(BITE, { back = -1.5, rise = -0.4, lean = -81, open = 0 })),
	m(1.76, { rise = 1.6, lean = 27, look = 30, open = 2, both = { 46, 46, 140 } }),
	m(2.0, { rise = 0.4, lean = -30, look = 0, open = 100, both = { 30, 60, 60 } }),
	m(2.2, { rise = 0.2, lean = -24, look = 2, open = 70, both = { 32, 52, 90 } }),
	rest(2.6),
})
-- UNDERTOW's finish: up out of the second eruption it goes round like a mill, both tentacles out flat and
-- trailing.
Maw.Undertow = clip(1.6, { { 0.35, "Whoosh" }, { 0.6, "Hit" }, { 0.85, "Whoosh" } }, {
	rest(0),
	m(0.28, { rise = -0.8, lean = -6, look = 0, turn = 44, twist = 24, open = 30, R = { 62, 40, 70, 30 }, L = { 62, 70, 40, 60 } }),
	m(0.6, { rise = 0.4, lean = -12, look = 2, turn = -70, twist = -10, open = 84, R = { 70, 88, 4, -50 }, L = { 70, 88, 4, 40 } }),
	m(0.82, { rise = 0.4, lean = -12, look = 2, turn = -190, twist = -14, open = 84, R = { 70, 90, 4, -60 }, L = { 70, 90, 4, 50 } }),
	m(1.08, { rise = 0, lean = -10, look = 0, turn = -310, twist = -6, open = 50, R = { 60, 70, 50, -40 }, L = { 60, 70, 50, 40 } }),
	m(1.3, { lean = -10, look = 0, turn = -362, open = 24, both = { 46, 40, 140 } }),
	(function()
		local key = rest(1.6)
		key.Joint_Core = { 0, -360, 0 }
		return key
	end)(),
})
-- INK TIDE (the abyss open): the ink coughed out in a fan, both tentacles scythed flat round the front of
-- it, and its face driven into the floor for the geysers.
Maw.InkTide = clip(2.8, { { 0.85, "Whoosh" }, { 1.0, "Hit" }, { 1.45, "Whoosh" }, { 1.6, "Strike" }, { 2.2, "Land" } }, {
	rest(0),
	m(0.4, { rise = -0.8, lean = 6, look = -26, open = 0, both = { 36, 34, 165 } }),
	m(0.8, { rise = 1.4, lean = 26, look = 26, turn = 24, open = 4, both = { 44, 46, 150 } }),
	m(0.92, { rise = 0.4, lean = -20, look = 6, turn = 22, open = 92, both = { 40, 60, 110 } }),
	m(1.08, { rise = 0.4, lean = -24, look = 4, turn = -24, open = 92, both = { 56, 84, 60 } }),
	m(1.36, { rise = 0.8, lean = 8, look = 6, open = 30, both = { 74, 102, 14, 70 } }),
	m(1.5, { rise = 0.2, lean = -8, look = 4, open = 60, both = { 70, 56, 6, 110 } }),
	m(1.6, { rise = -0.4, lean = -22, look = 0, open = 84, both = { 64, 6, 0, 30 } }),
	m(1.72, { rise = -0.2, lean = -14, look = 6, open = 50, both = { 66, -26, 16, -40 } }),
	m(1.96, { rise = 2.6, lean = 22, look = 40, open = 50, both = { 128, 48, 60 } }),
	m(2.2, { rise = -1.5, lean = -112, look = -88, open = 70, both = { 46, 58, 44 } }),
	m(2.3, { rise = -2.2, lean = -114, look = -90, open = 40, both = { 52, 62, 34 } }),
	m(2.42, { rise = -1.3, lean = -108, look = -86, open = 72, both = { 44, 58, 48 } }),
	rest(2.8),
})

------------------------------------------------------------------------------------------
-- BROKEN (its stagger filled: it is open): the whole length of it goes slack and comes down on the floor in front of it,
-- jaws hanging, tentacles thrown out anyhow, the breath still going in and out of it. RECOVER: a wave
-- up from the floor that lifts it, and a shake.
------------------------------------------------------------------------------------------
local LIMP_R, LIMP_L = { 52, 62, 56, -40 }, { 30, 74, 66, 30 }
local function slack(t: number, lean: number, open: number, changes)
	return m(t, with({ rise = 0.3, lean = -lean, look = -30, roll = 7, open = open, gape = 0.15, R = LIMP_R, L = LIMP_L }, changes or {}))
end
Maw.Broken = clip(3.4, { { 0.52, "Land" } }, {
	rest(0),
	m(0.13, { rise = 1, lean = 20, look = 50, roll = -12, open = 118, R = { 130, 70, -40, 40 }, L = { 100, 80, 30, 50 } }),
	m(0.32, { rise = 0.4, lean = -20, look = -10, roll = 14, open = 60, both = { 80, 70, 20 } }),
	slack(0.52, 106, 84),
	slack(0.64, 98, 30),
	-- (this repeats while it is open)
	slack(1.4, 103, 58),
	slack(1.75, 100, 26, { rise = 0.6 }),
	slack(2.1, 104, 62),
	slack(2.4, 88, 40, { look = -46, roll = -4 }), -- (tries to get up; can't)
	slack(2.62, 105, 74),
	slack(3.0, 101, 30, { rise = 0.5 }),
	slack(3.4, 103, 58),
})
Maw.Broken.Loop = 1.4
Maw.Broken.Chin = true -- (it lies ON the floor, on its chin and its lower jaw: FightAim.Trail)
Maw.Recover = clip(1.3, { { 0.7, "Whoosh" } }, {
	slack(0, 103, 58),
	m(0.24, { rise = 0.4, lean = -74, look = -56, open = 10, both = { 44, 50, 90 } }),
	m(0.5, { rise = 1.6, lean = 10, look = -10, open = 60, both = { 70, 50, 90 } }),
	m(0.66, { rise = 1.4, lean = 6, look = 6, roll = 14, twist = 16, open = 20, both = { 60, 44, 130 } }),
	m(0.8, { rise = 1, lean = 2, look = 6, roll = -14, twist = -16, open = 40, both = { 56, 40, 140 } }),
	m(0.94, { rise = 0.5, lean = -4, look = 2, roll = 7, twist = 8, open = 16, both = { 50, 34, 160 } }),
	rest(1.3),
})

------------------------------------------------------------------------------------------
-- DEATH: everything it has goes up into one scream, writhing; it stops at the top, quite still; and
-- the length of it comes down across the floor. The jaws open and don't shut (Hold).
------------------------------------------------------------------------------------------
Maw.Death = clip(3.4, { { 0.4, "Roar" }, { 2.0, "Land" }, { 2.2, "Land" } }, {
	rest(0),
	m(0.16, { rise = -2, lean = -34, look = -40, roll = 10, open = 0, both = { 50, 40, 180 } }),
	m(0.42, { rise = 5, lean = 14, look = 74, open = 118, both = { 160, 56, -40 } }),
	m(0.68, { rise = 5.4, lean = 16, look = 76, roll = 26, twist = 20, open = 104, R = { 176, 30, 70, -50 }, L = { 124, 74, -20, 40 } }),
	m(0.94, { rise = 4.6, lean = 10, look = 66, roll = -26, twist = -20, open = 118, R = { 124, 74, -20, 40 }, L = { 176, 30, 70, -50 } }),
	m(1.2, { rise = 4.8, lean = 14, look = 70, roll = 12, open = 100, both = { 140, 50, 30 } }),
	-- (the light goes out of it: it stands a moment)
	m(1.5, { rise = 4, lean = 17, look = 58, roll = 3, open = 70, both = { 40, 40, 40 } }),
	m(1.7, { rise = 2.6, lean = -6, look = 14, roll = -4, open = 60, both = { 30, 40, 40 } }),
	m(2.0, { rise = 0.5, lean = -106, look = -36, roll = -10, open = 100, gape = 0.2, R = { 66, 50, 40, -20 }, L = { 60, 60, 40, 20 } }),
	m(2.12, { rise = 0.7, lean = -98, look = -26, roll = -9, open = 60, gape = 0.2, R = { 62, 56, 50, -20 }, L = { 52, 66, 60, 20 } }),
	m(2.28, { rise = 0.5, lean = -105, look = -34, roll = -10, open = 78, gape = 0.2, R = { 54, 64, 54, -40 }, L = { 34, 76, 64, 30 } }),
	m(2.8, { rise = 0.4, lean = -106, look = -36, roll = -11, open = 92, gape = 0.2, R = { 52, 66, 54, -40 }, L = { 32, 76, 64, 30 } }),
	m(3.4, { rise = 0.4, lean = -106, look = -36, roll = -11, open = 96, gape = 0.2, R = { 52, 66, 54, -40 }, L = { 32, 76, 64, 30 } }),
})
Maw.Death.Hold = true
Maw.Death.Chin = true
for _, name in { "Devour", "Inhale", "Recover" } do
	Maw[name].Chin = true
end

------------------------------------------------------------------------------------------
-- HOW IT TAKES A HIT (NightmareAnimator:React, laid on top of whatever it is doing): the blow goes DOWN it,
-- a kink that starts where it landed and runs to the floor, and the jaws clap.
------------------------------------------------------------------------------------------
local function flinch(duration: number, keys)
	return { Duration = duration, Curve = "Spline", Keys = keys }
end
-- (a kink: { x, y, z } at the head end, passing down the body key by key)
local function ripple(duration: number, up, clap: number, extra)
	local function scaled(k: number)
		return { up[1] * k, up[2] * k, up[3] * k }
	end
	local d = duration
	local function jaws(key, open: number)
		for _, name in { "U", "D", "L", "R" } do
			key["Sub_Petal_" .. name] = { open, 0, 0 }
		end
		return key
	end
	local first = jaws({ T = 0.12 * d, Ease = "Out", Joint_Head = scaled(1), Sub_Body_3 = scaled(0.55), Sub_Body_2 = scaled(0.15) }, clap)
	for joint, v in extra or {} do
		first[joint] = v
	end
	return flinch(d, {
		{ T = 0 },
		first,
		jaws({ T = 0.32 * d, Joint_Head = scaled(-0.4), Sub_Body_3 = scaled(0.1), Sub_Body_2 = scaled(0.5), Sub_Body_1 = scaled(0.2) }, -clap * 0.3),
		jaws({ T = 0.55 * d, Joint_Head = scaled(0.12), Sub_Body_3 = scaled(-0.25), Sub_Body_2 = scaled(-0.12), Sub_Body_1 = scaled(0.3) }, clap * 0.3),
		{ T = 0.78 * d, Sub_Body_3 = scaled(0.06), Sub_Body_2 = scaled(-0.08), Sub_Body_1 = scaled(-0.1) },
		{ T = d },
	})
end
Maw.Reactions = {
	Jab = ripple(0.5, { 10, 0, 3 }, 16),
	Cross = ripple(0.75, { 17, -9, -4 }, 30),
	HookL = ripple(0.95, { 3, 22, 14 }, 32),
	HookR = ripple(0.95, { 3, -22, -14 }, 32),
	Upper = ripple(1.05, { 30, 0, 0 }, -16),
	Body = ripple(1.0, { -16, 0, 0 }, 44, { Sub_Body_2 = { 14, 0, 0 }, Sub_Body_3 = { -16, 0, 0 } }),
	Leg = ripple(1.0, { 6, 0, 12 }, 26, { Sub_Body_1 = { -4, 0, 12 } }),
	Heavy = ripple(1.4, { 32, -12, -10 }, 70, { Joint_CorePos = { 0, 0.5, 0.8 }, Sub_Body_1 = { 6, 0, 0 } }),
}

return Maw
