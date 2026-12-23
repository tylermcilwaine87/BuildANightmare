--[[
	BeastPoses  (ModuleScript, data only)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/BeastPoses

	THE STORM BEAST's own animations: its attacks, how it takes a hit, breaks, falls, gets up and
	dies. An animal, not a fighter: everything comes off the haunches, low, coiled and then all at
	once; it bites with its whole neck, it lands and is already gathering for the next one, and when it is
	hurt it lets you know. Read by BossPoses (as BossPoses.StormBeast), played by NightmareAnimator at
	the speed that lands each "Hit" marker on the server's impact.

	Rig (Services/Bosses/StormBeast.BuildModel): Joint_Core (+ Joint_CorePos), Joint_Head (+X up),
	Sub_Head_Jaw (-X opens), Sub_Mane (-X bristles up), Sub_Legs_FL/FR/BL/BR, Knee_* (a front leg folds
	with +X, elbow back; a hind leg with -X), Ankle_*, Joint_Tail + Sub_Tail_2 + Sub_Tail_3 (-X lifts).

	THE LEGS ARE THE GAIT'S: the paws are planted and the legs bend for wherever a clip takes the body.
	A clip keys a leg only to take that paw off the floor (a swipe, a rear, a leap). The tail is
	BossMotion's (a whip, on its own weight) unless a clip swings it at someone.
]]

local Beast = {}

local function clip(duration: number, markers, keys, legs)
	return { Duration = duration, Curve = "Spline", Punched = true, Markers = markers, Keys = keys, Legs = legs }
end
-- Whatever it does with its body: `sink` how low (studs), `go` how far forward
local function b(t: number, sink: number, go: number, changes)
	local key = { T = t, Joint_CorePos = { 0, -sink, -go } }
	for joint, v in changes do
		key[joint] = v
	end
	return key
end
-- REARING: up on the hind paws, `pitch` degrees, the hips staying over them (4.4 back, 2 down from the
-- middle), `squat` studs down into the haunches
local function rear(t: number, pitch: number, squat: number, changes)
	local a = math.rad(pitch)
	local key = {
		T = t,
		Joint_CorePos = { 0, 2 * math.cos(a) + 4.4 * math.sin(a) - 2 - squat, 4.4 - 4.4 * math.cos(a) + 2 * math.sin(a) },
		Joint_Core = { pitch, 0, 0 },
	}
	if pitch > 20 then -- (the tail held up off the floor behind it)
		key.Joint_Tail, key.Sub_Tail_2, key.Sub_Tail_3 = { -pitch * 1.15, 0, 0 }, { -10, 0, 0 }, { -12, 0, 0 }
	end
	for joint, v in changes do
		key[joint] = v
	end
	return key
end
-- a front leg lifted, `up` degrees forward, `fold` at the elbow, `out` to its own side
local function paw(key, side: string, up: number, fold: number, out: number, droop: number?)
	local s = side == "FR" and 1 or -1
	key["Sub_Legs_" .. side] = { up, 0, out * s }
	key["Knee_" .. side] = { fold, 0, 0 }
	key["Ankle_" .. side] = { droop or -20, 0, 0 }
	return key
end
local function paws(key, up: number, fold: number, out: number, droop: number?)
	return paw(paw(key, "FL", up, fold, out, droop), "FR", up, fold, out, droop)
end
-- the hind legs streaming out behind it (off the floor)
local function hinds(key, back: number, fold: number)
	for _, side in { "BL", "BR" } do
		key["Sub_Legs_" .. side] = { -back, 0, 0 }
		key["Knee_" .. side] = { -fold, 0, 0 }
		key["Ankle_" .. side] = { -24, 0, 0 }
	end
	return key
end

-- (shared moments)
local function gather(t: number, changes) -- coiled to spring: chest low, haunches high, eyes on them
	local key = b(t, 1.9, -1.0, { Joint_Core = { -5, 0, 0 }, Joint_Head = { 12, 0, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Sub_Mane = { -16, 0, 0 } })
	for joint, v in changes or {} do
		key[joint] = v
	end
	return key
end
local function flight(t: number, pitch: number, reach: number, changes) -- stretched out in the air
	local key = hinds(paws(b(t, -0.3, 0.6, { Joint_Core = { pitch, 0, 0 }, Joint_Head = { -pitch * 0.6 + 4, 0, 0 }, Sub_Head_Jaw = { -24, 0, 0 }, Sub_Mane = { 14, 0, 0 } }), reach, 24, 4, 10), 52, 22)
	for joint, v in changes or {} do
		key[joint] = v
	end
	return key
end
local function touchdown(t: number, changes) -- front paws first, the chest dropping between the shoulders
	local key = b(t, 2.1, 0.8, { Joint_Core = { -11, 0, 0 }, Joint_Head = { 10, 0, 0 }, Sub_Head_Jaw = { -30, 0, 0 }, Sub_Mane = { -20, 0, 0 } })
	for joint, v in changes or {} do
		key[joint] = v
	end
	return key
end

------------------------------------------------------------------------------------------
-- ATTACKS
------------------------------------------------------------------------------------------
-- THUNDER POUNCE: it sinks, haunches working from side to side as a cat's do, and goes (the server
-- flies it: Context:Leap, off the floor at 0.5), forelegs out, and lands on them chest first.
Beast.ThunderPounce = clip(1.4, { { 0.22, "StepL" }, { 0.5, "Whoosh" }, { 1.0, "Hit" }, { 1.0, "Land" } }, {
	{ T = 0 },
	gather(0.18, { Joint_Core = { -4, 3, 4 } }),
	gather(0.3, { Joint_Core = { -5, -3, -4 } }),
	gather(0.42, { Joint_CorePos = { 0, -2.4, 1.5 }, Joint_Core = { -3, 0, 0 }, Joint_Head = { 16, 0, 0 } }),
	flight(0.56, 24, 66),
	flight(0.78, 4, 78),
	flight(0.92, -14, 70, { Sub_Legs_BL = { -26, 0, 0 }, Sub_Legs_BR = { -26, 0, 0 } }),
	touchdown(1.0),
	touchdown(1.12, { Joint_CorePos = { 0, -2.5, -0.6 }, Joint_Core = { -8, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 } }),
	{ T = 1.4 },
})
-- CHAIN LIGHTNING: it draws breath down its whole back, the mane stands up, and it coughs the bolt out:
-- a snap of the neck with the jaw wide, and twice more after it.
Beast.ChainLightning = clip(1.8, { { 0.3, "StepL" }, { 0.75, "Whoosh" }, { 0.9, "Hit" } }, {
	{ T = 0 },
	rear(0.4, 9, 0.8, { Joint_Head = { 24, 0, 0 }, Sub_Head_Jaw = { -6, 0, 0 }, Sub_Mane = { -16, 0, 0 } }),
	rear(0.72, 13, 1.1, { Joint_Head = { 36, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 }, Sub_Mane = { -30, 0, 0 } }),
	b(0.9, 1.3, 1.4, { Joint_Core = { -9, 0, 0 }, Joint_Head = { -12, 0, 0 }, Sub_Head_Jaw = { -42, 0, 0 }, Sub_Mane = { 6, 0, 0 } }),
	b(1.06, 0.8, 0.4, { Joint_Core = { 1, 3, 0 }, Joint_Head = { 12, 8, 0 }, Sub_Head_Jaw = { -16, 0, 0 }, Sub_Mane = { -18, 0, 0 } }),
	b(1.2, 1.1, 1.0, { Joint_Core = { -6, -2, 0 }, Joint_Head = { -8, -6, 0 }, Sub_Head_Jaw = { -38, 0, 0 }, Sub_Mane = { 2, 0, 0 } }),
	b(1.4, 0.7, 0.3, { Joint_Core = { 0, 0, 0 }, Joint_Head = { 8, -4, 0 }, Sub_Head_Jaw = { -12, 0, 0 }, Sub_Mane = { -10, 0, 0 } }),
	{ T = 1.8 },
})
-- THUNDERSTORM: up on its haunches, throat to the sky, HOWLING, the forepaws treading air; it falls back
-- onto them as the storm breaks.
Beast.Thunderstorm = clip(1.8, { { 0.3, "StepR" }, { 0.5, "Roar" }, { 0.85, "Whoosh" }, { 1.0, "Hit" }, { 1.0, "Land" } }, {
	{ T = 0 },
	b(0.2, 1.7, -0.6, { Joint_Core = { -5, 0, 0 }, Joint_Head = { -10, 0, 0 }, Sub_Mane = { -10, 0, 0 } }),
	paws(rear(0.5, 36, 1.4, { Joint_Head = { 34, 0, 0 }, Sub_Head_Jaw = { -34, 0, 0 }, Sub_Mane = { -26, 0, 0 } }), 44, 70, 6),
	paw(paw(rear(0.66, 40, 1.6, { Joint_Head = { 42, 5, 0 }, Sub_Head_Jaw = { -40, 0, 0 }, Sub_Mane = { -30, 0, 0 } }), "FL", 66, 46, 8), "FR", 34, 92, 6),
	paw(paw(rear(0.82, 39, 1.4, { Joint_Head = { 42, -5, 0 }, Sub_Head_Jaw = { -40, 0, 0 }, Sub_Mane = { -30, 0, 0 } }), "FL", 36, 92, 6), "FR", 68, 42, 8),
	touchdown(1.0, { Joint_Head = { -4, 0, 0 } }),
	touchdown(1.18, { Joint_CorePos = { 0, -2.4, -0.4 }, Joint_Core = { -7, 0, 0 }, Joint_Head = { 6, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 } }),
	b(1.45, 0.9, 0, { Joint_Core = { 1, 0, 0 }, Joint_Head = { 5, 0, 0 } }),
	{ T = 1.8 },
})
-- CLAW SWIPE: weight back over the haunches, the right paw hooked up by its cheek, then raked flat across,
-- the shoulder and the whole neck going with it.
Beast.Swipe = clip(1.5, { { 0.3, "StepL" }, { 0.65, "Whoosh" }, { 0.8, "Hit" } }, {
	{ T = 0 },
	paw(rear(0.3, 9, 1.0, { Joint_Head = { 6, -10, 0 }, Sub_Head_Jaw = { -8, 0, 0 } }), "FR", 48, 70, 14),
	paw(rear(0.56, 17, 1.2, { Joint_Core = { 17, -14, -7 }, Joint_Head = { 4, -12, 6 }, Sub_Head_Jaw = { -14, 0, 0 }, Sub_Mane = { -18, 0, 0 } }), "FR", 84, 58, 48),
	paw(rear(0.8, 6, 0.6, { Joint_CorePos = { 0, -0.5, -1.6 }, Joint_Core = { 5, 16, 6 }, Joint_Head = { -8, 12, -6 }, Sub_Head_Jaw = { -34, 0, 0 }, Sub_Mane = { 4, 0, 0 } }), "FR", 66, 4, -22, 8),
	paw(b(0.98, 1.1, 1.5, { Joint_Core = { -3, 27, 9 }, Joint_Head = { -8, 16, -8 }, Sub_Head_Jaw = { -20, 0, 0 } }), "FR", 40, 14, -48, 0),
	b(1.2, 0.9, 0.5, { Joint_Core = { -2, 10, 3 }, Joint_Head = { 2, 2, 0 }, Sub_Head_Jaw = { -8, 0, 0 } }),
	{ T = 1.5 },
})
-- STATIC NOVA: it drops flat, every hair up, shuddering with it, then stiffens: all four legs straight, back
-- arched, and it all goes off.
Beast.StaticNova = clip(1.9, { { 1.1, "Hit" }, { 1.1, "Land" } }, {
	{ T = 0 },
	b(0.35, 2.2, -0.2, { Joint_Core = { -3, 0, 2 }, Joint_Head = { -14, 0, 0 }, Sub_Mane = { -18, 0, 0 }, Joint_Tail = { 10, 0, 0 } }),
	b(0.6, 2.3, -0.2, { Joint_Core = { -2, 0, -3 }, Joint_Head = { -20, 0, 4 }, Sub_Head_Jaw = { -8, 0, 0 }, Sub_Mane = { -26, 0, 0 }, Joint_Tail = { 14, 0, 0 } }),
	b(0.72, 2.4, -0.2, { Joint_Core = { -2, 0, 3 }, Joint_Head = { -21, 0, -4 }, Sub_Head_Jaw = { -8, 0, 0 }, Sub_Mane = { -28, 0, 0 }, Joint_Tail = { 14, 0, 0 } }),
	b(0.84, 2.4, -0.2, { Joint_Core = { -2, 0, -3 }, Joint_Head = { -22, 0, 4 }, Sub_Head_Jaw = { -10, 0, 0 }, Sub_Mane = { -30, 0, 0 }, Joint_Tail = { 14, 0, 0 } }),
	b(0.96, 2.5, -0.2, { Joint_Core = { -3, 0, 2 }, Joint_Head = { -24, 0, 0 }, Sub_Head_Jaw = { -10, 0, 0 }, Sub_Mane = { -32, 0, 0 }, Joint_Tail = { 14, 0, 0 } }),
	b(1.1, 0, 0, { Joint_CorePos = { 0, 0.45, 0 }, Joint_Core = { 3, 0, 0 }, Joint_Head = { 34, 0, 0 }, Sub_Head_Jaw = { -42, 0, 0 }, Sub_Mane = { -44, 0, 0 }, Joint_Tail = { -58, 0, 0 }, Sub_Tail_2 = { -14, 0, 0 }, Sub_Tail_3 = { -14, 0, 0 } }),
	b(1.36, 0, 0, { Joint_CorePos = { 0, 0.2, 0 }, Joint_Core = { 2, 0, 0 }, Joint_Head = { 26, 0, 0 }, Sub_Head_Jaw = { -30, 0, 0 }, Sub_Mane = { -36, 0, 0 }, Joint_Tail = { -40, 0, 0 }, Sub_Tail_2 = { -8, 0, 0 }, Sub_Tail_3 = { -8, 0, 0 } }),
	{ T = 1.9 },
})
-- THUNDER MAUL: left paw, right paw, the bite with everything behind it; then it whips right round, and the
-- tail comes through where its teeth just were.
Beast.ThunderMaul = clip(2.4, { { 0.4, "Whoosh" }, { 0.6, "Hit" }, { 0.8, "Whoosh" }, { 1.0, "Strike" }, { 1.25, "JawSnap" }, { 1.5, "StepL" }, { 1.8, "Whoosh" } }, {
	{ T = 0 },
	paw(rear(0.38, 17, 1.2, { Joint_Core = { 17, 14, 7 }, Joint_Head = { 4, 12, -6 }, Sub_Head_Jaw = { -14, 0, 0 }, Sub_Mane = { -18, 0, 0 } }), "FL", 84, 58, 48),
	paw(rear(0.6, 6, 0.6, { Joint_CorePos = { 0, -0.5, -1.6 }, Joint_Core = { 5, -16, -6 }, Joint_Head = { -8, -12, 6 }, Sub_Head_Jaw = { -30, 0, 0 } }), "FL", 66, 4, -22, 8),
	paw(paw(rear(0.8, 16, 1.0, { Joint_CorePos = { 0, 0.3, -0.4 }, Joint_Core = { 16, -16, -7 }, Joint_Head = { 4, -12, 6 }, Sub_Head_Jaw = { -14, 0, 0 }, Sub_Mane = { -18, 0, 0 } }), "FR", 84, 58, 48), "FL", 24, 20, -20, 0),
	paw(rear(1.0, 5, 0.6, { Joint_CorePos = { 0, -0.6, -1.8 }, Joint_Core = { 4, 16, 6 }, Joint_Head = { 6, 10, -6 }, Sub_Head_Jaw = { -36, 0, 0 } }), "FR", 66, 4, -22, 8),
	b(1.13, 1.3, 1.0, { Joint_Core = { -2, 4, 0 }, Joint_Head = { 22, 0, 0 }, Sub_Head_Jaw = { -46, 0, 0 }, Sub_Mane = { -20, 0, 0 } }),
	-- (the jaws shut ON the beat)
	b(1.25, 1.5, 3.0, { Joint_Core = { -9, 0, 0 }, Joint_Head = { -14, 0, 0 }, Sub_Head_Jaw = { 2, 0, 0 }, Sub_Mane = { 6, 0, 0 } }),
	b(1.36, 1.6, 2.4, { Joint_Core = { -8, 10, 5 }, Joint_Head = { -12, 16, 14 }, Sub_Head_Jaw = { 2, 0, 0 } }),
	b(1.52, 1.6, 0.8, { Joint_Core = { 0, -96, -7 }, Joint_Head = { -2, -26, 0 }, Joint_Tail = { -4, 46, 0 }, Sub_Tail_2 = { 0, 26, 0 }, Sub_Tail_3 = { 0, 22, 0 } }),
	b(1.8, 1.5, 0.4, { Joint_Core = { 0, -236, -6 }, Joint_Head = { -2, -28, 0 }, Joint_Tail = { 0, -34, 0 }, Sub_Tail_2 = { 0, -12, 0 }, Sub_Tail_3 = { 0, -10, 0 } }),
	b(2.05, 0.9, 0.2, { Joint_Core = { 0, -350, -2 }, Joint_Head = { 2, -8, 0 }, Joint_Tail = { 0, -40, 0 }, Sub_Tail_2 = { 0, -24, 0 }, Sub_Tail_3 = { 0, -20, 0 } }),
	{ T = 2.4, Joint_Core = { 0, -360, 0 } },
})
-- STORM CHARGE: head down, pawing the ground, and through them flat out (the server drives it: Context:Dash);
-- it digs all four in, comes up on its haunches still sliding, slams down, and howls the bolts in.
Beast.StormCharge = clip(2.8, { { 0.3, "StepR" }, { 0.5, "StepR" }, { 0.8, "Hit" }, { 1.0, "StepL" }, { 1.15, "Land" }, { 1.45, "Whoosh" }, { 1.75, "Land" }, { 2.1, "Roar" } }, {
	{ T = 0 },
	b(0.18, 1.3, -0.6, { Joint_Core = { -5, 0, 0 }, Joint_Head = { -14, 0, 0 }, Sub_Mane = { -14, 0, 0 } }),
	paw(b(0.32, 1.5, -0.8, { Joint_Core = { -6, -4, 0 }, Joint_Head = { -18, 4, 0 }, Sub_Mane = { -20, 0, 0 } }), "FR", 40, 66, 4),
	paw(b(0.46, 1.7, -1.0, { Joint_Core = { -7, -2, 0 }, Joint_Head = { -20, 2, 0 }, Sub_Mane = { -24, 0, 0 } }), "FR", -24, 30, 2, -34),
	gather(0.66, { Joint_CorePos = { 0, -2.6, 1.6 }, Joint_Core = { -5, 0, 0 }, Joint_Head = { -16, 0, 0 } }),
	flight(0.84, 3, 72, { Joint_CorePos = { 0, -0.7, -1.4 }, Joint_Head = { -20, 0, 0 } }),
	-- (gathered under itself mid-stride)
	hinds(paws(b(0.98, 1.0, 0.8, { Joint_Core = { -7, 0, 0 }, Joint_Head = { -14, 0, 0 }, Sub_Mane = { 14, 0, 0 } }), -36, 40, 2, -30), -46, 50),
	b(1.15, 2.0, -1.2, { Joint_Core = { 6, 0, 0 }, Joint_Head = { -6, 0, 0 }, Sub_Head_Jaw = { -20, 0, 0 }, Sub_Mane = { -16, 0, 0 } }),
	paws(rear(1.45, 34, 1.4, { Joint_Head = { 20, 0, 0 }, Sub_Head_Jaw = { -30, 0, 0 }, Sub_Mane = { -28, 0, 0 } }), 62, 66, 8),
	paws(rear(1.58, 36, 1.0, { Joint_Head = { 22, 0, 0 }, Sub_Head_Jaw = { -34, 0, 0 }, Sub_Mane = { -30, 0, 0 } }), 74, 50, 8),
	touchdown(1.75),
	touchdown(1.86, { Joint_CorePos = { 0, -2.4, -0.4 }, Joint_Core = { -8, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 } }),
	rear(2.1, 12, 1.6, { Joint_Head = { 44, 0, 0 }, Sub_Head_Jaw = { -42, 0, 0 }, Sub_Mane = { -34, 0, 0 } }),
	rear(2.36, 11, 1.5, { Joint_Head = { 42, 4, 0 }, Sub_Head_Jaw = { -38, 0, 0 }, Sub_Mane = { -30, 0, 0 } }),
	{ T = 2.8 },
})
-- ROLLING THUNDER: three bounds straight at them, each landing already coiling into the next (the server
-- flies it), then everything it has built up let go at once.
Beast.RollingThunder = clip(2.6, { { 0.2, "StepL" }, { 0.7, "Hit" }, { 0.7, "Land" }, { 1.25, "Land" }, { 1.8, "Land" }, { 2.3, "Strike" } }, {
	{ T = 0 },
	gather(0.2),
	flight(0.4, 18, 70),
	flight(0.6, -10, 74, { Sub_Legs_BL = { -24, 0, 0 }, Sub_Legs_BR = { -24, 0, 0 } }),
	touchdown(0.7),
	gather(0.8, { Joint_CorePos = { 0, -2.6, 0.4 } }),
	flight(0.95, 18, 70),
	flight(1.15, -10, 74, { Sub_Legs_BL = { -24, 0, 0 }, Sub_Legs_BR = { -24, 0, 0 } }),
	touchdown(1.25),
	gather(1.35, { Joint_CorePos = { 0, -2.6, 0.4 } }),
	flight(1.5, 20, 72),
	flight(1.7, -10, 76, { Sub_Legs_BL = { -24, 0, 0 }, Sub_Legs_BR = { -24, 0, 0 } }),
	touchdown(1.8),
	b(1.96, 2.4, -0.2, { Joint_Core = { -2, 0, 3 }, Joint_Head = { -20, 0, -4 }, Sub_Mane = { -26, 0, 0 }, Joint_Tail = { 12, 0, 0 } }),
	b(2.1, 2.5, -0.2, { Joint_Core = { -2, 0, -3 }, Joint_Head = { -23, 0, 4 }, Sub_Mane = { -30, 0, 0 }, Joint_Tail = { 12, 0, 0 } }),
	b(2.3, 0, 0, { Joint_CorePos = { 0, 0.45, 0 }, Joint_Core = { 3, 0, 0 }, Joint_Head = { 34, 0, 0 }, Sub_Head_Jaw = { -42, 0, 0 }, Sub_Mane = { -44, 0, 0 }, Joint_Tail = { -54, 0, 0 }, Sub_Tail_2 = { -12, 0, 0 }, Sub_Tail_3 = { -12, 0, 0 } }),
	{ T = 2.6 },
})
-- SKY SPLITTER (supercharged): right up on its hind legs, as tall as it goes, both forepaws over its head, and
-- the whole length of it brought down on the floor; then it calls the sky down after it.
Beast.SkySplitter = clip(2.8, { { 0.4, "StepR" }, { 0.95, "Whoosh" }, { 1.2, "Hit" }, { 1.2, "Land" }, { 2.0, "Roar" } }, {
	{ T = 0 },
	b(0.25, 2.2, -1.0, { Joint_Core = { -5, 0, 0 }, Joint_Head = { 4, 0, 0 }, Sub_Mane = { -16, 0, 0 } }),
	paws(rear(0.6, 38, 1.4, { Joint_Head = { 14, 0, 0 }, Sub_Head_Jaw = { -20, 0, 0 }, Sub_Mane = { -26, 0, 0 } }), 70, 66, 8),
	paws(rear(0.95, 50, 0.8, { Joint_Head = { 8, 0, 0 }, Sub_Head_Jaw = { -36, 0, 0 }, Sub_Mane = { -34, 0, 0 } }), 122, 26, 10, 10),
	touchdown(1.2, { Joint_CorePos = { 0, -2.5, -1.4 }, Joint_Core = { -13, 0, 0 } }),
	touchdown(1.34, { Joint_CorePos = { 0, -2.8, -1.0 }, Joint_Core = { -10, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 } }),
	rear(1.7, 10, 1.6, { Joint_Head = { 26, 0, 0 }, Sub_Head_Jaw = { -16, 0, 0 }, Sub_Mane = { -24, 0, 0 } }),
	rear(2.0, 15, 1.9, { Joint_Head = { 46, 0, 0 }, Sub_Head_Jaw = { -44, 0, 0 }, Sub_Mane = { -40, 0, 0 } }),
	rear(2.3, 14, 1.8, { Joint_Head = { 44, 5, 0 }, Sub_Head_Jaw = { -40, 0, 0 }, Sub_Mane = { -36, 0, 0 } }),
	{ T = 2.8 },
})

------------------------------------------------------------------------------------------
-- BROKEN (its stagger filled: it is open): its forelegs go from under it and it is down on its elbows and
-- its chin, haunches still up, sides pumping, trying to get its head off the floor. RECOVER:
-- up behind first, then in front, and it shakes the whole of itself, nose to tail.
------------------------------------------------------------------------------------------
local function spent(t: number, down: number, head: number, jaw: number, changes)
	return b(t, 2.6, 0.7, (function()
		local key = { Joint_Core = { -down, 0, 4 }, Joint_Head = { head, 0, -10 }, Sub_Head_Jaw = { -jaw, 0, 0 }, Sub_Mane = { 14, 0, 0 }, Joint_Tail = { 34, 6, 0 }, Sub_Tail_2 = { 8, 8, 0 }, Sub_Tail_3 = { -14, 8, 0 } }
		for joint, v in changes or {} do
			key[joint] = v
		end
		return key
	end)())
end
Beast.Broken = clip(3.4, { { 0.5, "Land" } }, {
	{ T = 0 },
	rear(0.13, 9, 0.2, { Joint_Core = { 9, 8, 6 }, Joint_Head = { 34, 18, 10 }, Sub_Head_Jaw = { -40, 0, 0 }, Sub_Mane = { -20, 0, 0 } }),
	b(0.32, 1.2, 0.3, { Joint_Core = { -4, -4, -5 }, Joint_Head = { -4, -14, -8 }, Sub_Head_Jaw = { -22, 0, 0 } }),
	spent(0.5, 16, -2, 26),
	spent(0.68, 14, -8, 12),
	-- (this repeats while it is open: panting, the head dragged up and dropped)
	spent(1.4, 14, -4, 24),
	spent(1.66, 15.5, -7, 10),
	spent(1.92, 13, 4, 26, { Joint_Head = { 6, 6, -4 } }),
	spent(2.2, 12, 16, 14, { Joint_Head = { 16, 10, 2 } }),
	spent(2.42, 16, -10, 20),
	spent(2.7, 14, -4, 26),
	spent(2.96, 15.5, -7, 10),
	spent(3.4, 14, -4, 24),
})
Beast.Broken.Loop = 1.4
Beast.Recover = clip(1.3, { { 0.3, "StepL" }, { 0.44, "StepR" } }, {
	spent(0, 14, -4, 24),
	b(0.3, 1.6, 0.2, { Joint_Core = { -7, 0, -2 }, Joint_Head = { 10, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 }, Sub_Mane = { 6, 0, 0 } }),
	b(0.5, 0.6, 0, { Joint_Core = { 1, 0, 0 }, Joint_Head = { -8, 0, 26 }, Sub_Mane = { -8, 0, 0 } }),
	b(0.59, 0.6, 0, { Joint_Core = { 0, 0, -8 }, Joint_Head = { -10, 0, -34 }, Sub_Mane = { -12, 0, 12 } }),
	b(0.68, 0.6, 0, { Joint_Core = { 0, 0, 9 }, Joint_Head = { -10, 0, 34 }, Sub_Mane = { -12, 0, -12 } }),
	b(0.77, 0.6, 0, { Joint_Core = { 0, 0, -8 }, Joint_Head = { -8, 0, -28 }, Sub_Mane = { -12, 0, 12 } }),
	b(0.86, 0.6, 0, { Joint_Core = { 0, 0, 6 }, Joint_Head = { -4, 0, 18 }, Sub_Mane = { -12, 0, -8 } }),
	b(0.96, 0.6, 0, { Joint_Core = { 0, 0, -3 }, Joint_Head = { 0, 0, -8 }, Sub_Mane = { -14, 0, 4 } }),
	{ T = 1.3 },
})

------------------------------------------------------------------------------------------
-- DEATH: it staggers, throws its head up for one last howl, and the legs go one after the other; it comes down
-- on its side, kicks once, and is still (Hold).
------------------------------------------------------------------------------------------
-- (over on its right side: `roll` degrees, `y` its middle against standing)
local function side(t: number, roll: number, y: number, stiff: number, changes)
	local key = {
		T = t, Joint_CorePos = { 1.6 * roll / 86, y, 0 }, Joint_Core = { 0, 0, -roll },
		Sub_Legs_FL = { 16 * stiff, 0, 26 }, Knee_FL = { 26 * (1 - stiff), 0, 0 }, Ankle_FL = { -24, 0, 0 },
		Sub_Legs_FR = { 30 * stiff, 0, 3 }, Knee_FR = { 34 * (1 - stiff), 0, 0 }, Ankle_FR = { -24, 0, 0 },
		Sub_Legs_BL = { -10 * stiff, 0, 26 }, Knee_BL = { -30 * (1 - stiff), 0, 0 }, Ankle_BL = { -24, 0, 0 },
		Sub_Legs_BR = { -26 * stiff, 0, 3 }, Knee_BR = { -34 * (1 - stiff), 0, 0 }, Ankle_BR = { -24, 0, 0 },
		Joint_Head = { 8, 0, -14 }, Sub_Head_Jaw = { -18, 0, 0 }, Sub_Mane = { 12, 0, 0 },
		Joint_Tail = { 0, 10, 0 }, Sub_Tail_2 = { 0, 12, 0 }, Sub_Tail_3 = { 0, 10, 0 },
	}
	for joint, v in changes or {} do
		key[joint] = v
	end
	return key
end
local DOWN = { 1.62, 99 }
Beast.Death = clip(3.0, { { 0.35, "StepR" }, { 0.8, "Roar" }, { 1.5, "Land" }, { 1.95, "Land" } }, {
	{ T = 0 },
	rear(0.12, 10, 0.2, { Joint_Core = { 10, 10, 8 }, Joint_Head = { 36, 20, 12 }, Sub_Head_Jaw = { -40, 0, 0 } }),
	b(0.4, 1.8, -0.4, { Joint_Core = { -4, -5, -7 }, Joint_Head = { -18, -10, -8 }, Sub_Head_Jaw = { -14, 0, 0 } }),
	rear(0.8, 13, 1.9, { Joint_Core = { 13, 0, 4 }, Joint_Head = { 46, 0, 0 }, Sub_Head_Jaw = { -44, 0, 0 }, Sub_Mane = { -38, 0, 0 }, Joint_Tail = { -20, 0, 0 } }),
	rear(1.12, 12, 2.1, { Joint_Core = { 12, 0, -2 }, Joint_Head = { 40, 6, -8 }, Sub_Head_Jaw = { -34, 0, 0 }, Sub_Mane = { -26, 0, 0 } }),
	-- (the front goes)
	b(1.45, 2.8, 0.4, { Joint_Core = { -15, 0, -8 }, Joint_Head = { -6, 0, -14 }, Sub_Head_Jaw = { -20, 0, 0 }, Sub_Mane = { 8, 0, 0 }, Joint_Tail = { 26, 0, 0 } }),
	b(1.62, 3.1, 0.3, { Joint_Core = { -11, 0, -22 }, Joint_Head = { -2, 0, -18 }, Sub_Head_Jaw = { -16, 0, 0 }, Sub_Mane = { 10, 0, 0 }, Joint_Tail = { 20, 0, 0 } }),
	side(1.95, 88, -3.9, 0.2),
	side(2.06, 82, -3.7, 0.5, { Joint_Head = { 14, 0, -4 } }),
	side(2.2, 86, -3.9, 1.05),
	side(2.4, 86, -3.9, 0.8, { Joint_Head = { 10, 0, -16 }, Sub_Head_Jaw = { -22, 0, 0 } }),
	side(3.0, 86, -3.9, 0.7, { Joint_Head = { 6, 0, -18 }, Sub_Head_Jaw = { -24, 0, 0 } }),
}, { Sub_Legs_FL = DOWN, Sub_Legs_FR = DOWN, Sub_Legs_BL = DOWN, Sub_Legs_BR = DOWN })
Beast.Death.Hold = true
Beast.Death.Lies = 1.4

------------------------------------------------------------------------------------------
-- GETTING UP after it has been floored: rolled up over its feet all in one go, snarling, and a shake to
-- finish. (Keys how it is turned and how far up it is, Rise 0..1; the animator brings the body
-- up over its own paws.)
------------------------------------------------------------------------------------------
local function rising(lat: number?, duration: number, markers, keys)
	return { Duration = duration, Curve = "Spline", Punched = true, GetUp = { Lat = lat, Low = 3.2 }, Markers = markers, Keys = keys }
end
local function fromSide(s: number)
	return rising(-s, 1.8, { { 0.55, "StepL" }, { 0.8, "StepR" } }, {
		{ T = 0, Rise = { 0, 0, 0 }, Joint_Core = { 0, 0, 82 * s }, Joint_Head = { 0, 0, -20 * s }, Sub_Head_Jaw = { -20, 0, 0 } },
		{ T = 0.3, Rise = { 0.08, 0, 0 }, Joint_Core = { 6, 0, 62 * s }, Joint_Head = { 14, 0, -40 * s }, Sub_Head_Jaw = { -34, 0, 0 } },
		{ T = 0.62, Rise = { 0.45, 0, 0 }, Joint_Core = { -6, 0, 18 * s }, Joint_Head = { 10, 0, -14 * s }, Sub_Head_Jaw = { -20, 0, 0 }, Sub_Mane = { -14, 0, 0 } },
		{ T = 0.92, Rise = { 0.9, 0, 0 }, Joint_Core = { -2, 0, -6 * s }, Joint_Head = { 4, 0, 4 * s }, Sub_Mane = { -18, 0, 0 } },
		{ T = 1.08, Rise = { 0.92, 0, 0 }, Joint_Core = { 0, 0, 7 }, Joint_Head = { -8, 0, 28 }, Sub_Mane = { -16, 0, -10 } },
		{ T = 1.18, Rise = { 0.93, 0, 0 }, Joint_Core = { 0, 0, -7 }, Joint_Head = { -8, 0, -28 }, Sub_Mane = { -16, 0, 10 } },
		{ T = 1.28, Rise = { 0.94, 0, 0 }, Joint_Core = { 0, 0, 5 }, Joint_Head = { -4, 0, 18 }, Sub_Mane = { -16, 0, -6 } },
		{ T = 1.4, Rise = { 0.96, 0, 0 }, Joint_Core = { 0, 0, -2 }, Joint_Head = { 0, 0, -6 }, Sub_Mane = { -14, 0, 0 } },
		{ T = 1.8, Rise = { 1, 0, 0 } },
	})
end
Beast.GetUp_SideL = fromSide(1)
Beast.GetUp_SideR = fromSide(-1)
Beast.GetUp_Back = rising(nil, 1.7, { { 0.35, "Land" }, { 0.8, "StepL" }, { 1.0, "StepR" } }, {
	{ T = 0, Rise = { 0, 0, 0 }, Joint_Core = { 0, 0, 165 }, Joint_Head = { 0, 0, -20 }, Sub_Head_Jaw = { -26, 0, 0 } },
	{ T = 0.36, Rise = { 0.05, 0, 0 }, Joint_Core = { 0, 0, 70 }, Joint_Head = { 10, 0, -40 }, Sub_Head_Jaw = { -34, 0, 0 } },
	{ T = 0.76, Rise = { 0.5, 0, 0 }, Joint_Core = { -5, 0, 14 }, Joint_Head = { 8, 0, -8 }, Sub_Head_Jaw = { -18, 0, 0 }, Sub_Mane = { -14, 0, 0 } },
	{ T = 1.1, Rise = { 0.92, 0, 0 }, Joint_Core = { 0, 0, -7 }, Joint_Head = { -6, 0, 24 }, Sub_Mane = { -16, 0, 0 } },
	{ T = 1.22, Rise = { 0.94, 0, 0 }, Joint_Core = { 0, 0, 6 }, Joint_Head = { -6, 0, -22 }, Sub_Mane = { -16, 0, 0 } },
	{ T = 1.34, Rise = { 0.96, 0, 0 }, Joint_Core = { 0, 0, -3 }, Joint_Head = { 0, 0, 10 }, Sub_Mane = { -14, 0, 0 } },
	{ T = 1.7, Rise = { 1, 0, 0 } },
})
Beast.GetUp_Front = rising(nil, 1.4, { { 0.7, "StepL" }, { 0.9, "StepR" } }, {
	{ T = 0, Rise = { 0.12, 0, 0 }, Joint_Core = { -30, 0, 0 }, Joint_Head = { 24, 0, 0 }, Sub_Head_Jaw = { -20, 0, 0 } },
	{ T = 0.45, Rise = { 0.5, 0, 0 }, Joint_Core = { -14, 0, 4 }, Joint_Head = { 14, 0, 0 }, Sub_Head_Jaw = { -26, 0, 0 }, Sub_Mane = { -14, 0, 0 } },
	{ T = 0.95, Rise = { 0.95, 0, 0 }, Joint_Core = { 3, 0, -2 }, Joint_Head = { 6, 0, 0 }, Sub_Mane = { -16, 0, 0 } },
	{ T = 1.4, Rise = { 1, 0, 0 } },
})
Beast.GetUp_Feet = clip(0.9, { { 0.3, "StepR" } }, {
	b(0, 1.8, 0, { Joint_Core = { 6, 0, 9 }, Joint_Head = { -6, 0, 0 }, Sub_Head_Jaw = { -20, 0, 0 } }),
	b(0.32, 1.2, 0, { Joint_Core = { -3, 0, -4 }, Joint_Head = { 4, 0, 6 }, Sub_Mane = { -14, 0, 0 } }),
	{ T = 0.9 },
})

------------------------------------------------------------------------------------------
-- HOW IT TAKES A HIT (NightmareAnimator:React, laid on top of whatever it is doing, its paws staying
-- planted). Flesh, not iron or glass: it flinches AWAY from it, all along the back, snapping at it as it
-- goes; a big one buckles its legs.
------------------------------------------------------------------------------------------
local function flinch(duration: number, keys)
	return { Duration = duration, Curve = "Spline", Keys = keys }
end
Beast.Reactions = {
	Jab = flinch(0.4, {
		{ T = 0 },
		{ T = 0.06, Ease = "Out", Joint_CorePos = { 0, -0.15, 0.15 }, Joint_Head = { 10, 8, 4 }, Sub_Head_Jaw = { -14, 0, 0 }, Sub_Mane = { -14, 0, 0 } },
		{ T = 0.16, Joint_Head = { -5, -4, 0 }, Sub_Head_Jaw = { 0, 0, 0 }, Sub_Mane = { -8, 0, 0 } },
		{ T = 0.4 },
	}),
	Cross = flinch(0.6, {
		{ T = 0 },
		{ T = 0.08, Ease = "Out", Joint_CorePos = { 0, -0.4, 0.7 }, Joint_Core = { 4, -6, -2 }, Joint_Head = { 18, -16, -8 }, Sub_Head_Jaw = { -24, 0, 0 }, Sub_Mane = { -18, 0, 0 } },
		{ T = 0.24, Joint_CorePos = { 0, -0.5, 0.3 }, Joint_Core = { -2, 2, 0 }, Joint_Head = { -8, 6, 2 }, Sub_Head_Jaw = { -2, 0, 0 }, Sub_Mane = { -14, 0, 0 } },
		{ T = 0.38, Joint_Head = { 4, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 } },
		{ T = 0.6 },
	}),
	HookL = flinch(0.75, {
		{ T = 0 },
		{ T = 0.08, Ease = "Out", Joint_CorePos = { -0.5, -0.4, 0.2 }, Joint_Core = { 1, 11, 6 }, Joint_Head = { 4, 30, 16 }, Sub_Head_Jaw = { -28, 0, 0 }, Sub_Mane = { -14, 0, 6 } },
		{ T = 0.28, Joint_CorePos = { -0.3, -0.7, 0 }, Joint_Core = { -2, 4, 3 }, Joint_Head = { -4, -10, -4 }, Sub_Head_Jaw = { 0, 0, 0 }, Sub_Mane = { -10, 0, 0 } },
		{ T = 0.48, Joint_CorePos = { 0, -0.2, 0 }, Joint_Head = { 4, 4, 0 }, Sub_Head_Jaw = { -10, 0, 0 } },
		{ T = 0.75 },
	}),
	HookR = flinch(0.75, {
		{ T = 0 },
		{ T = 0.08, Ease = "Out", Joint_CorePos = { 0.5, -0.4, 0.2 }, Joint_Core = { 1, -11, -6 }, Joint_Head = { 4, -30, -16 }, Sub_Head_Jaw = { -28, 0, 0 }, Sub_Mane = { -14, 0, -6 } },
		{ T = 0.28, Joint_CorePos = { 0.3, -0.7, 0 }, Joint_Core = { -2, -4, -3 }, Joint_Head = { -4, 10, 4 }, Sub_Head_Jaw = { 0, 0, 0 }, Sub_Mane = { -10, 0, 0 } },
		{ T = 0.48, Joint_CorePos = { 0, -0.2, 0 }, Joint_Head = { 4, -4, 0 }, Sub_Head_Jaw = { -10, 0, 0 } },
		{ T = 0.75 },
	}),
	Upper = flinch(0.85, {
		{ T = 0 },
		{ T = 0.09, Ease = "Out", Joint_CorePos = { 0, 0.3, 0.5 }, Joint_Core = { 11, 0, 0 }, Joint_Head = { 36, 0, 0 }, Sub_Head_Jaw = { 4, 0, 0 }, Sub_Mane = { 14, 0, 0 } },
		{ T = 0.34, Joint_CorePos = { 0, -0.9, 0.2 }, Joint_Core = { -5, 0, 2 }, Joint_Head = { -10, 0, 8 }, Sub_Head_Jaw = { -26, 0, 0 }, Sub_Mane = { -10, 0, 0 } },
		{ T = 0.56, Joint_CorePos = { 0, -0.3, 0 }, Joint_Head = { 2, 0, -10 }, Sub_Head_Jaw = { -8, 0, 0 } },
		{ T = 0.85 },
	}),
	-- (in the ribs: the back humps up over it)
	Body = flinch(0.85, {
		{ T = 0 },
		{ T = 0.09, Ease = "Out", Joint_CorePos = { 0.3, 0.3, 0.6 }, Joint_Core = { -8, 0, -6 }, Joint_Head = { -20, 0, 0 }, Sub_Head_Jaw = { -30, 0, 0 }, Sub_Mane = { -18, 0, 0 } },
		{ T = 0.36, Joint_CorePos = { 0.2, -0.8, 0.3 }, Joint_Core = { -3, 0, -3 }, Joint_Head = { -8, 16, 0 }, Sub_Head_Jaw = { -14, 0, 0 } },
		{ T = 0.85 },
	}),
	-- (the foreleg on that side folds)
	Leg = flinch(0.95, {
		{ T = 0 },
		{ T = 0.11, Ease = "Out", Joint_CorePos = { -0.5, -1.4, 0 }, Joint_Core = { -9, 0, 9 }, Joint_Head = { 14, 0, -12 }, Sub_Head_Jaw = { -30, 0, 0 } },
		{ T = 0.4, Joint_CorePos = { -0.2, -0.9, 0 }, Joint_Core = { -5, 0, 4 }, Joint_Head = { 6, 0, -4 }, Sub_Head_Jaw = { -12, 0, 0 } },
		{ T = 0.64, Joint_CorePos = { 0, -0.2, 0 }, Joint_Core = { 1, 0, -2 } },
		{ T = 0.95 },
	}),
	Heavy = flinch(1.15, {
		{ T = 0 },
		{ T = 0.12, Ease = "Out", Joint_CorePos = { 0, -0.6, 1.5 }, Joint_Core = { 9, -8, -6 }, Joint_Head = { 34, -18, -10 }, Sub_Head_Jaw = { -44, 0, 0 }, Sub_Mane = { 16, 0, 0 } },
		{ T = 0.4, Joint_CorePos = { 0, -2.1, 0.9 }, Joint_Core = { -8, 3, 3 }, Joint_Head = { -16, 8, 6 }, Sub_Head_Jaw = { -16, 0, 0 }, Sub_Mane = { -16, 0, 0 } },
		{ T = 0.62, Joint_CorePos = { 0, -1.2, 0.4 }, Joint_Core = { -2, 0, 0 }, Joint_Head = { -4, 0, -16 }, Sub_Mane = { -20, 0, 0 } },
		{ T = 0.72, Joint_CorePos = { 0, -0.8, 0.3 }, Joint_Head = { -4, 0, 16 }, Sub_Mane = { -20, 0, 0 } },
		{ T = 0.82, Joint_CorePos = { 0, -0.5, 0.2 }, Joint_Head = { 0, 0, -8 }, Sub_Mane = { -16, 0, 0 } },
		{ T = 1.15 },
	}),
}

return Beast
