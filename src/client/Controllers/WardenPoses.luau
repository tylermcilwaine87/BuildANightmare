--[[
	WardenPoses  (ModuleScript, data only)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/WardenPoses

	THE MIRROR WARDEN's own animations: its attacks, how it takes a hit, breaks, falls, rises and
	dies. It has no weight and no hurry: a duellist in glass, every line exact, blade and mirror
	always between it and you. It doesn't stamp or heave: it glides in, cuts, and is back on guard.
	Read by BossPoses (as BossPoses.MirrorWarden), played by NightmareAnimator at the speed that
	lands each "Hit" marker on the server's impact.

	Rig (Services/Bosses/MirrorWarden.BuildModel): Joint_Core (+ Joint_CorePos), Joint_Head,
	Sub_Head_Crown (the floating shards), Joint_RightArm + Sub_RightArm_Fore (+X folds the forearm up)
	+ Sub_RightArm_Hand (the blade: +X points it up, Y rolls its edge: -90 leads to its left, 90 to
	its right), Joint_LeftArm + Sub_LeftArm_Fore + Sub_LeftArm_Hand (the mirror), Sub_Tail_1..3 (-X trails
	back). The tail is left to BossMotion (it swings on its own weight behind everything the body
	does); a clip keys it only where the body goes down to the floor.
]]

-- ON GUARD: what every attack starts from and comes back to (BossMotion holds it the same way)
local Warden = {}
local GUARD = {
	Joint_RightArm = { 10, 0, 20 }, Sub_RightArm_Fore = { 44, 0, 0 }, Sub_RightArm_Hand = { 44, 0, 0 },
	Joint_LeftArm = { 24, 0, -8 }, Sub_LeftArm_Fore = { 60, 0, 0 },
}

-- A key: whatever it doesn't say stays on guard, and the mirror turns on the wrist to face straight
-- ahead however the arm is held (`Face`: tipped up that many degrees; -90 = face down)
local function w(t: number, changes)
	local key = { T = t }
	for joint, v in GUARD do
		key[joint] = v
	end
	for joint, v in changes do
		key[joint] = v
	end
	if not changes.Sub_LeftArm_Hand then
		local core = changes.Joint_Core
		key.Sub_LeftArm_Hand = { (changes.Face or 0) - key.Joint_LeftArm[1] - key.Sub_LeftArm_Fore[1] - (core and core[1] or 0), 0, -key.Joint_LeftArm[3] }
	end
	key.Face = nil
	return key
end
local function clip(duration: number, markers, keys)
	return { Duration = duration, Curve = "Spline", Punched = true, Markers = markers, Keys = keys }
end

------------------------------------------------------------------------------------------
-- ATTACKS
------------------------------------------------------------------------------------------
-- MIRROR COMBO 1: the blade drawn back over the shoulder, elbow high, then cut down across them from
-- its right to its left, the wrist rolling the edge through.
Warden.Combo1 = clip(1.1, { { 0.6, "Whoosh" }, { 0.75, "Hit" } }, {
	w(0, {}),
	w(0.2, { Joint_CorePos = { 0.1, 0.2, 0.2 }, Joint_Core = { 2, -14, 0 }, Joint_Head = { 0, 12, 0 }, Joint_RightArm = { 70, 0, 40 }, Sub_RightArm_Fore = { 60, 0, 0 }, Sub_RightArm_Hand = { 40, 0, 0 } }),
	w(0.48, { Joint_CorePos = { 0.3, 0.5, 0.7 }, Joint_Core = { 7, -36, -5 }, Joint_Head = { -2, 32, 4 }, Joint_RightArm = { 122, 0, 46 }, Sub_RightArm_Fore = { 56, 0, 0 }, Sub_RightArm_Hand = { 34, -30, 0 }, Joint_LeftArm = { 44, 0, -14 }, Sub_LeftArm_Fore = { 44, 0, 0 } }),
	w(0.75, { Joint_CorePos = { 0, -0.5, -1.7 }, Joint_Core = { -13, 6, 5 }, Joint_Head = { -4, -6, 0 }, Joint_RightArm = { 72, 0, -20 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 4, -40, 0 }, Joint_LeftArm = { 6, 0, -30 }, Sub_LeftArm_Fore = { 70, 0, 0 } }),
	w(0.92, { Joint_CorePos = { -0.2, -0.6, -1.7 }, Joint_Core = { -14, 38, 7 }, Joint_Head = { -4, -26, 0 }, Joint_RightArm = { 36, 0, -60 }, Sub_RightArm_Fore = { 12, 0, 0 }, Sub_RightArm_Hand = { -12, -50, 0 }, Joint_LeftArm = { -6, 0, -36 }, Sub_LeftArm_Fore = { 74, 0, 0 } }),
	w(1.1, {}),
})
-- MIRROR COMBO 2: straight back the other way, flat, off the elbow: a backhand at chest height.
Warden.Combo2 = clip(0.95, { { 0.48, "Whoosh" }, { 0.6, "Hit" } }, {
	w(0, {}),
	w(0.34, { Joint_CorePos = { -0.3, 0, 0.4 }, Joint_Core = { 3, 42, 3 }, Joint_Head = { 0, -32, -4 }, Joint_RightArm = { 84, 0, -58 }, Sub_RightArm_Fore = { 66, 0, 0 }, Sub_RightArm_Hand = { 10, 70, 0 }, Joint_LeftArm = { 4, 0, -34 }, Sub_LeftArm_Fore = { 60, 0, 0 } }),
	w(0.6, { Joint_CorePos = { 0, -0.3, -1.5 }, Joint_Core = { -8, 0, -3 }, Joint_Head = { -3, 4, 0 }, Joint_RightArm = { 88, 0, -18 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 2, 90, 0 }, Joint_LeftArm = { 30, 0, -14 }, Sub_LeftArm_Fore = { 50, 0, 0 } }),
	w(0.76, { Joint_CorePos = { 0.3, -0.3, -1.3 }, Joint_Core = { -6, -42, -5 }, Joint_Head = { -3, 28, 0 }, Joint_RightArm = { 84, 0, 62 }, Sub_RightArm_Fore = { 6, 0, 0 }, Sub_RightArm_Hand = { 0, 90, 0 }, Joint_LeftArm = { 52, 0, 4 }, Sub_LeftArm_Fore = { 34, 0, 0 } }),
	w(0.95, {}),
})
-- MIRROR COMBO 3 (heavy): it lifts off with the blade straight up over it, hangs there, then drops
-- with the whole length of it into an overhead cleave.
Warden.Combo3 = clip(1.25, { { 0.62, "Whoosh" }, { 0.9, "Hit" }, { 0.9, "Land" } }, {
	w(0, {}),
	w(0.36, { Joint_CorePos = { 0, 1.2, 0.5 }, Joint_Core = { 10, -10, 0 }, Joint_Head = { 6, 6, 0 }, Joint_RightArm = { 138, 0, 18 }, Sub_RightArm_Fore = { 40, 0, 0 }, Sub_RightArm_Hand = { 14, 0, 0 }, Joint_LeftArm = { 66, 0, -10 }, Sub_LeftArm_Fore = { 20, 0, 0 } }),
	w(0.66, { Joint_CorePos = { 0, 2.0, 0.8 }, Joint_Core = { 16, -14, 0 }, Joint_Head = { 4, 8, 0 }, Joint_RightArm = { 166, 0, 12 }, Sub_RightArm_Fore = { 46, 0, 0 }, Sub_RightArm_Hand = { 24, 0, 0 }, Joint_LeftArm = { 84, 0, -8 }, Sub_LeftArm_Fore = { 6, 0, 0 } }),
	w(0.9, { Joint_CorePos = { 0, -1.2, -2.2 }, Joint_Core = { -30, 8, 0 }, Joint_Head = { 8, -4, 0 }, Joint_RightArm = { 80, 0, -8 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { -8, 0, 0 }, Joint_LeftArm = { -10, 0, -34 }, Sub_LeftArm_Fore = { 60, 0, 0 } }),
	w(1.08, { Joint_CorePos = { 0, -1.3, -2.0 }, Joint_Core = { -28, 10, 0 }, Joint_Head = { 12, -4, 0 }, Joint_RightArm = { 78, 0, -10 }, Sub_RightArm_Fore = { 4, 0, 0 }, Sub_RightArm_Hand = { -4, 0, 0 }, Joint_LeftArm = { -14, 0, -36 }, Sub_LeftArm_Fore = { 64, 0, 0 } }),
	w(1.25, {}),
})
-- REFLECTED SLAM: the mirror lifted to face the sky, turned over, and brought down flat on the floor
-- (it lands on them AND on their reflection).
Warden.Slam = clip(1.9, { { 1.08, "Whoosh" }, { 1.3, "Hit" }, { 1.3, "Land" } }, {
	w(0, {}),
	w(0.45, { Joint_CorePos = { 0, 0.8, 0.2 }, Joint_Core = { 8, 10, 0 }, Joint_Head = { 14, -4, 0 }, Joint_LeftArm = { 118, 0, -10 }, Sub_LeftArm_Fore = { 44, 0, 0 }, Face = 60, Joint_RightArm = { -8, 0, 34 }, Sub_RightArm_Fore = { 26, 0, 0 }, Sub_RightArm_Hand = { 20, 0, 0 } }),
	w(0.95, { Joint_CorePos = { 0, 2.4, 0.5 }, Joint_Core = { 14, 14, 0 }, Joint_Head = { 18, -6, 0 }, Joint_LeftArm = { 168, 0, -4 }, Sub_LeftArm_Fore = { 10, 0, 0 }, Face = 90, Joint_RightArm = { -26, 0, 44 }, Sub_RightArm_Fore = { 14, 0, 0 }, Sub_RightArm_Hand = { 10, 0, 0 } }),
	w(1.3, { Joint_CorePos = { 0, -2.4, -1.8 }, Joint_Core = { -34, -6, 0 }, Joint_Head = { 14, 0, 0 }, Joint_LeftArm = { 46, 0, 6 }, Sub_LeftArm_Fore = { 4, 0, 0 }, Face = -90, Joint_RightArm = { -34, 0, 50 }, Sub_RightArm_Fore = { 20, 0, 0 }, Sub_RightArm_Hand = { 30, 0, 0 }, Sub_Tail_1 = { -24, 0, 0 }, Sub_Tail_2 = { -28, 0, 0 }, Sub_Tail_3 = { -6, 0, 0 } }),
	w(1.52, { Joint_CorePos = { 0, -2.3, -1.7 }, Joint_Core = { -32, -6, 0 }, Joint_Head = { 18, 0, 0 }, Joint_LeftArm = { 46, 0, 6 }, Sub_LeftArm_Fore = { 4, 0, 0 }, Face = -90, Joint_RightArm = { -26, 0, 46 }, Sub_RightArm_Fore = { 24, 0, 0 }, Sub_RightArm_Hand = { 34, 0, 0 }, Sub_Tail_1 = { -24, 0, 0 }, Sub_Tail_2 = { -30, 0, 0 }, Sub_Tail_3 = { -8, 0, 0 } }),
	w(1.9, {}),
})
Warden.Slam.Planted = { 1.1, 1.7, "Left" } -- (the mirror flat on the floor)
-- SHARD STORM: it rises, blade and mirror lifted, the crown turning over its head as it calls the
-- glass down; then one slow sweep of the blade lets it all fall.
Warden.Barrage = clip(1.9, { { 0.9, "Whoosh" }, { 1.1, "Hit" } }, {
	w(0, {}),
	w(0.4, { Joint_CorePos = { 0, 0.7, 0.1 }, Joint_Core = { 6, 0, 0 }, Joint_Head = { 14, 0, 0 }, Sub_Head_Crown = { 0, 70, 0 }, Sub_Head_CrownPos = { 0, 0.8, 0 }, Joint_RightArm = { 110, 0, 16 }, Sub_RightArm_Fore = { 40, 0, 0 }, Sub_RightArm_Hand = { 20, 0, 0 }, Joint_LeftArm = { 90, 0, -30 }, Sub_LeftArm_Fore = { 40, 0, 0 }, Face = 60 }),
	w(0.8, { Joint_CorePos = { 0, 1.7, 0.2 }, Joint_Core = { 13, 0, 0 }, Joint_Head = { 24, 0, 0 }, Sub_Head_Crown = { 0, 200, 0 }, Sub_Head_CrownPos = { 0, 1.6, 0 }, Joint_RightArm = { 172, 0, 8 }, Sub_RightArm_Fore = { 4, 0, 0 }, Sub_RightArm_Hand = { 0, 0, 0 }, Joint_LeftArm = { 128, 0, -46 }, Sub_LeftArm_Fore = { 16, 0, 0 }, Face = 80 }),
	w(1.1, { Joint_CorePos = { 0, 0.5, -0.5 }, Joint_Core = { -9, 10, 0 }, Joint_Head = { -6, -4, 0 }, Sub_Head_Crown = { 0, 310, 0 }, Sub_Head_CrownPos = { 0, 0.3, 0 }, Joint_RightArm = { 88, 0, -4 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 6, 0, 0 }, Joint_LeftArm = { 60, 0, -58 }, Sub_LeftArm_Fore = { 20, 0, 0 }, Face = 20 }),
	w(1.45, { Joint_CorePos = { 0, 0.4, -0.4 }, Joint_Core = { -5, -14, 0 }, Joint_Head = { -2, 10, 0 }, Sub_Head_Crown = { 0, 352, 0 }, Sub_Head_CrownPos = { 0, 0.1, 0 }, Joint_RightArm = { 80, 0, 34 }, Sub_RightArm_Fore = { 8, 0, 0 }, Sub_RightArm_Hand = { 12, 60, 0 }, Joint_LeftArm = { 44, 0, -40 }, Sub_LeftArm_Fore = { 36, 0, 0 }, Face = 6 }),
	w(1.9, { Sub_Head_Crown = { 0, 360, 0 } }),
})
-- SHATTER NOVA: everything folds in: the mirror and the blade crossed over the heart, the tail curled
-- up under it; it holds that, shaking, and bursts open.
Warden.ShatterNova = clip(1.9, { { 1.1, "Hit" }, { 1.1, "Land" } }, {
	w(0, {}),
	w(0.4, { Joint_CorePos = { 0, -0.8, 0 }, Joint_Core = { -14, 0, 0 }, Joint_Head = { -16, 0, 0 }, Joint_RightArm = { 52, 0, -26 }, Sub_RightArm_Fore = { 74, 0, 0 }, Sub_RightArm_Hand = { 20, 0, 0 }, Joint_LeftArm = { 44, 0, 22 }, Sub_LeftArm_Fore = { 66, 0, 0 }, Sub_Tail_1 = { 20, 0, 0 }, Sub_Tail_2 = { 24, 0, 0 }, Sub_Tail_3 = { 20, 0, 0 } }),
	w(0.84, { Joint_CorePos = { 0, -1.5, 0 }, Joint_Core = { -24, 0, 2 }, Joint_Head = { -26, 0, 0 }, Sub_Head_CrownPos = { 0, -0.7, 0 }, Joint_RightArm = { 58, 0, -44 }, Sub_RightArm_Fore = { 88, 0, 0 }, Sub_RightArm_Hand = { 24, 0, 0 }, Joint_LeftArm = { 48, 0, 34 }, Sub_LeftArm_Fore = { 76, 0, 0 }, Sub_Tail_1 = { 42, 0, 0 }, Sub_Tail_2 = { 46, 0, 0 }, Sub_Tail_3 = { 40, 0, 0 } }),
	w(0.96, { Joint_CorePos = { 0, -1.6, 0 }, Joint_Core = { -25, 0, -2 }, Joint_Head = { -27, 0, 0 }, Sub_Head_CrownPos = { 0, -0.8, 0 }, Joint_RightArm = { 58, 0, -46 }, Sub_RightArm_Fore = { 90, 0, 0 }, Sub_RightArm_Hand = { 24, 0, 0 }, Joint_LeftArm = { 48, 0, 36 }, Sub_LeftArm_Fore = { 78, 0, 0 }, Sub_Tail_1 = { 45, 0, 0 }, Sub_Tail_2 = { 48, 0, 0 }, Sub_Tail_3 = { 42, 0, 0 } }),
	w(1.1, { Joint_CorePos = { 0, 1.0, 0 }, Joint_Core = { 18, 0, 0 }, Joint_Head = { 26, 0, 0 }, Sub_Head_CrownPos = { 0, 1.8, 0 }, Joint_RightArm = { 96, 0, 82 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 0, 0, 0 }, Joint_LeftArm = { 96, 0, -78 }, Sub_LeftArm_Fore = { 0, 0, 0 }, Sub_Tail_1 = { -22, 0, 0 }, Sub_Tail_2 = { -26, 0, 0 }, Sub_Tail_3 = { -24, 0, 0 } }),
	w(1.4, { Joint_CorePos = { 0, 0.9, 0 }, Joint_Core = { 13, 0, 0 }, Joint_Head = { 18, 0, 0 }, Sub_Head_CrownPos = { 0, 1.1, 0 }, Joint_RightArm = { 88, 0, 74 }, Sub_RightArm_Fore = { 8, 0, 0 }, Sub_RightArm_Hand = { 6, 0, 0 }, Joint_LeftArm = { 88, 0, -70 }, Sub_LeftArm_Fore = { 8, 0, 0 }, Sub_Tail_1 = { -12, 0, 0 }, Sub_Tail_2 = { -14, 0, 0 }, Sub_Tail_3 = { -14, 0, 0 } }),
	w(1.9, {}),
})
-- PRISM BEAM (cracked): the mirror set out in front, turned like a prism, the blade laid to it; the light
-- gathers, then the beams kick it back and it rides them.
Warden.PrismBeam = clip(2.3, { { 1.2, "Whoosh" }, { 1.4, "Hit" } }, {
	w(0, {}),
	w(0.45, { Joint_CorePos = { 0, 0.4, 0.2 }, Joint_Core = { 4, -8, 0 }, Joint_Head = { 0, 8, 0 }, Joint_LeftArm = { 70, 0, 12 }, Sub_LeftArm_Fore = { 26, 0, 0 }, Joint_RightArm = { 60, 0, 20 }, Sub_RightArm_Fore = { 70, 0, 0 }, Sub_RightArm_Hand = { 10, 0, 0 }, Sub_Head_CrownPos = { 0, 0.6, 0 } }),
	w(1.0, { Joint_CorePos = { 0, 0.9, 0.5 }, Joint_Core = { 9, -12, 0 }, Joint_Head = { -4, 10, 0 }, Joint_LeftArm = { 84, 0, 16 }, Sub_LeftArm_Fore = { 6, 0, 0 }, Joint_RightArm = { 74, 0, -30 }, Sub_RightArm_Fore = { 62, 0, 0 }, Sub_RightArm_Hand = { -34, 0, 0 }, Sub_Head_CrownPos = { 0, 1.5, 0 } }),
	w(1.28, { Joint_CorePos = { 0, 0.8, -0.4 }, Joint_Core = { -6, -6, 0 }, Joint_Head = { -4, 4, 0 }, Joint_LeftArm = { 96, 0, 14 }, Sub_LeftArm_Fore = { 0, 0, 0 }, Joint_RightArm = { 78, 0, -34 }, Sub_RightArm_Fore = { 40, 0, 0 }, Sub_RightArm_Hand = { -26, 0, 0 }, Sub_Head_CrownPos = { 0, 1.7, 0 } }),
	w(1.4, { Joint_CorePos = { 0, 0.7, 1.0 }, Joint_Core = { 9, -4, 0 }, Joint_Head = { -10, 2, 0 }, Joint_LeftArm = { 82, 0, 12 }, Sub_LeftArm_Fore = { 12, 0, 0 }, Joint_RightArm = { 70, 0, -34 }, Sub_RightArm_Fore = { 52, 0, 0 }, Sub_RightArm_Hand = { -30, 0, 0 }, Sub_Head_CrownPos = { 0, 0.6, 0 } }),
	w(1.6, { Joint_CorePos = { 0.12, 0.6, 1.2 }, Joint_Core = { 5, -4, 3 }, Joint_Head = { -8, 2, -2 }, Joint_LeftArm = { 88, 0, 13 }, Sub_LeftArm_Fore = { 5, 0, 0 }, Joint_RightArm = { 72, 0, -33 }, Sub_RightArm_Fore = { 48, 0, 0 }, Sub_RightArm_Hand = { -28, 0, 0 }, Sub_Head_CrownPos = { 0, 0.9, 0 } }),
	w(1.8, { Joint_CorePos = { -0.12, 0.6, 1.4 }, Joint_Core = { 7, -4, -3 }, Joint_Head = { -9, 2, 2 }, Joint_LeftArm = { 85, 0, 11 }, Sub_LeftArm_Fore = { 9, 0, 0 }, Joint_RightArm = { 71, 0, -35 }, Sub_RightArm_Fore = { 51, 0, 0 }, Sub_RightArm_Hand = { -30, 0, 0 }, Sub_Head_CrownPos = { 0, 0.6, 0 } }),
	w(2.0, { Joint_CorePos = { 0, 0.4, 1.2 }, Joint_Core = { 3, 0, 0 }, Joint_Head = { -4, 0, 0 }, Joint_LeftArm = { 60, 0, 4 }, Sub_LeftArm_Fore = { 30, 0, 0 }, Joint_RightArm = { 44, 0, -4 }, Sub_RightArm_Fore = { 50, 0, 0 }, Sub_RightArm_Hand = { 6, 0, 0 } }),
	w(2.3, {}),
})
-- MIRRORED STRIKE: the same cut twice over (its reflection makes it across the arena), the mirror rammed
-- into them, then the blade let fall behind it and ripped up through them, edge first.
Warden.MirroredStrike = clip(2.3, { { 0.6, "Whoosh" }, { 0.75, "Hit" }, { 1.25, "Strike" }, { 1.6, "Whoosh" }, { 1.75, "Strike" } }, {
	w(0, {}),
	w(0.2, { Joint_CorePos = { 0.1, 0.2, 0.2 }, Joint_Core = { 2, -14, 0 }, Joint_Head = { 0, 12, 0 }, Joint_RightArm = { 70, 0, 40 }, Sub_RightArm_Fore = { 60, 0, 0 }, Sub_RightArm_Hand = { 40, 0, 0 } }),
	w(0.48, { Joint_CorePos = { 0.3, 0.5, 0.7 }, Joint_Core = { 7, -36, -5 }, Joint_Head = { -2, 32, 4 }, Joint_RightArm = { 122, 0, 46 }, Sub_RightArm_Fore = { 56, 0, 0 }, Sub_RightArm_Hand = { 34, -30, 0 }, Joint_LeftArm = { 44, 0, -14 }, Sub_LeftArm_Fore = { 44, 0, 0 } }),
	w(0.75, { Joint_CorePos = { 0, -0.5, -1.7 }, Joint_Core = { -13, 6, 5 }, Joint_Head = { -4, -6, 0 }, Joint_RightArm = { 72, 0, -20 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 4, -40, 0 }, Joint_LeftArm = { 6, 0, -30 }, Sub_LeftArm_Fore = { 70, 0, 0 } }),
	w(1.02, { Joint_CorePos = { 0, 0, 0.6 }, Joint_Core = { 5, 34, 0 }, Joint_Head = { -4, -24, 0 }, Joint_RightArm = { 30, 0, -34 }, Sub_RightArm_Fore = { 50, 0, 0 }, Sub_RightArm_Hand = { 0, -20, 0 }, Joint_LeftArm = { 24, 0, -26 }, Sub_LeftArm_Fore = { 84, 0, 0 } }),
	w(1.25, { Joint_CorePos = { 0, -0.3, -2.8 }, Joint_Core = { -14, -26, 0 }, Joint_Head = { 2, 20, 0 }, Joint_RightArm = { -10, 0, 26 }, Sub_RightArm_Fore = { 40, 0, 0 }, Sub_RightArm_Hand = { 14, 0, 0 }, Joint_LeftArm = { 100, 0, 8 }, Sub_LeftArm_Fore = { 0, 0, 0 } }),
	w(1.52, { Joint_CorePos = { 0.2, -1.5, -1.4 }, Joint_Core = { -14, -34, -8 }, Joint_Head = { 8, 24, 6 }, Joint_RightArm = { -34, 0, 30 }, Sub_RightArm_Fore = { 10, 0, 0 }, Sub_RightArm_Hand = { 6, 150, 0 }, Joint_LeftArm = { 40, 0, -10 }, Sub_LeftArm_Fore = { 50, 0, 0 } }),
	-- (the elbow folds to bring all that blade through under it)
	w(1.63, { Joint_CorePos = { 0.1, -0.4, -1.8 }, Joint_Core = { -6, -14, -4 }, Joint_Head = { 4, 10, 3 }, Joint_RightArm = { 14, 0, 14 }, Sub_RightArm_Fore = { 60, 0, 0 }, Sub_RightArm_Hand = { 30, 166, 0 }, Joint_LeftArm = { 20, 0, -24 }, Sub_LeftArm_Fore = { 58, 0, 0 } }),
	w(1.75, { Joint_CorePos = { 0, 0.4, -2.2 }, Joint_Core = { 6, 8, 0 }, Joint_Head = { 0, -4, 0 }, Joint_RightArm = { 94, 0, -10 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 4, 180, 0 }, Joint_LeftArm = { 0, 0, -36 }, Sub_LeftArm_Fore = { 66, 0, 0 } }),
	w(1.92, { Joint_CorePos = { 0, 1.8, -1.6 }, Joint_Core = { 17, 20, 3 }, Joint_Head = { 6, -12, 0 }, Joint_RightArm = { 168, 0, -10 }, Sub_RightArm_Fore = { 6, 0, 0 }, Sub_RightArm_Hand = { 10, 180, 0 }, Joint_LeftArm = { -8, 0, -40 }, Sub_LeftArm_Fore = { 60, 0, 0 } }),
	w(2.3, {}),
})
-- SHARD LANCE: the blade drawn right back past its ear, level, and run straight out, twice, the whole
-- body behind the point; then lifted and driven down at the lance's far end.
local function thrust(t: number, k: number)
	return w(t, { Joint_CorePos = { 0, -0.3 * k, -3.0 * k }, Joint_Core = { -17 * k, 26 * k, 0 }, Joint_Head = { 8 * k, -20 * k, 0 }, Joint_RightArm = { 96, 0, -8 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 6, 0, 0 }, Joint_LeftArm = { -24, 0, -30 }, Sub_LeftArm_Fore = { 66, 0, 0 } })
end
local function drawn(t: number, k: number)
	return w(t, { Joint_CorePos = { 0, 0.3, 1.1 * k }, Joint_Core = { 5, -42 * k, 0 }, Joint_Head = { 0, 36 * k, 0 }, Joint_RightArm = { -34 * k, 0, 24 }, Sub_RightArm_Fore = { 104, 0, 0 }, Sub_RightArm_Hand = { 22 + 34 * (k - 1), 0, 0 }, Joint_LeftArm = { 62, 0, 2 }, Sub_LeftArm_Fore = { 26, 0, 0 } })
end
Warden.ShardLance = clip(2.4, { { 0.68, "Whoosh" }, { 0.8, "Hit" }, { 1.18, "Whoosh" }, { 1.3, "Strike" }, { 1.62, "Whoosh" }, { 1.8, "Strike" } }, {
	w(0, {}),
	drawn(0.55, 1),
	thrust(0.8, 1),
	thrust(0.88, 1.02),
	drawn(1.1, 0.9),
	thrust(1.3, 1.1),
	w(1.56, { Joint_CorePos = { 0, 1.8, -0.4 }, Joint_Core = { 13, -6, 0 }, Joint_Head = { 2, 4, 0 }, Joint_RightArm = { 160, 0, 6 }, Sub_RightArm_Fore = { 30, 0, 0 }, Sub_RightArm_Hand = { 20, 0, 0 }, Joint_LeftArm = { 60, 0, -14 }, Sub_LeftArm_Fore = { 26, 0, 0 } }),
	w(1.8, { Joint_CorePos = { 0, -1.4, -2.6 }, Joint_Core = { -28, 8, 0 }, Joint_Head = { 10, -4, 0 }, Joint_RightArm = { 82, 0, -6 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { -4, 0, 0 }, Joint_LeftArm = { -20, 0, -36 }, Sub_LeftArm_Fore = { 60, 0, 0 } }),
	w(2.02, { Joint_CorePos = { 0, -1.3, -2.4 }, Joint_Core = { -26, 8, 0 }, Joint_Head = { 12, -4, 0 }, Joint_RightArm = { 74, 0, -6 }, Sub_RightArm_Fore = { 4, 0, 0 }, Sub_RightArm_Hand = { -4, 0, 0 }, Joint_LeftArm = { -16, 0, -34 }, Sub_LeftArm_Fore = { 60, 0, 0 } }),
	w(2.4, {}),
})
-- SHIELD RIPOSTE: gone behind the mirror, only the crown showing over it; whoever pressed it takes the
-- mirror in the face, and it goes round behind that, blade out at full length.
local function covered(t: number, y: number, z: number)
	return w(t, { Joint_CorePos = { 0, y, z }, Joint_Core = { -9, 16, 0 }, Joint_Head = { -14, -14, 0 }, Sub_Head_CrownPos = { 0, -0.4, 0 }, Joint_LeftArm = { 60, 0, 30 }, Sub_LeftArm_Fore = { 44, 0, 0 }, Joint_RightArm = { -16, 0, 26 }, Sub_RightArm_Fore = { 92, 0, 0 }, Sub_RightArm_Hand = { 22, 0, 0 } })
end
local function round(t: number, turn: number, x: number)
	return w(t, { Joint_CorePos = { 0, -0.4, -1.0 }, Joint_Core = { 0, turn, 0 }, Joint_RightArm = { x, 0, 60 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 0, -90, 0 }, Joint_LeftArm = { 20, 0, -30 }, Sub_LeftArm_Fore = { 70, 0, 0 }, Sub_LeftArm_Hand = { -90, 0, 30 } })
end
Warden.ShieldRiposte = clip(2.4, { { 0.3, "Whoosh" }, { 1.1, "Hit" }, { 1.4, "Whoosh" }, { 1.7, "Strike" } }, {
	w(0, {}),
	covered(0.26, -0.8, 0.3),
	covered(0.6, -0.95, 0.4),
	covered(0.94, -0.7, 1.1),
	w(1.1, { Joint_CorePos = { 0, -0.2, -3.0 }, Joint_Core = { -14, -28, 0 }, Joint_Head = { 2, 22, 0 }, Joint_LeftArm = { 102, 0, 8 }, Sub_LeftArm_Fore = { 0, 0, 0 }, Joint_RightArm = { -20, 0, 34 }, Sub_RightArm_Fore = { 60, 0, 0 }, Sub_RightArm_Hand = { 14, 0, 0 } }),
	w(1.36, { Joint_CorePos = { 0, -0.5, -1.4 }, Joint_Core = { -4, -58, 0 }, Joint_Head = { 0, 44, 0 }, Joint_RightArm = { 60, 0, 66 }, Sub_RightArm_Fore = { 30, 0, 0 }, Sub_RightArm_Hand = { 6, -80, 0 }, Joint_LeftArm = { 30, 0, -10 }, Sub_LeftArm_Fore = { 70, 0, 0 }, Sub_LeftArm_Hand = { -96, 0, 10 } }),
	round(1.52, 60, 84),
	round(1.61, 176, 88),
	round(1.7, 292, 88),
	round(1.86, 372, 78),
	w(2.1, { Joint_CorePos = { 0, -0.2, -0.5 }, Joint_Core = { 0, 364, 0 }, Joint_RightArm = { 36, 0, 30 }, Sub_RightArm_Fore = { 34, 0, 0 }, Sub_RightArm_Hand = { 24, -20, 0 } }),
	w(2.4, { Joint_Core = { 0, 360, 0 } }),
})
-- KALEIDOSCOPE (cracked): it blinks round them; each time the blade is already up, reversed, and comes
-- straight down into the floor where they stand; then one long crossing cut.
local function reversed(t: number, y: number)
	return w(t, { Joint_CorePos = { 0, y, 0.3 }, Joint_Core = { 9, -12, 0 }, Joint_Head = { -14, 10, 0 }, Joint_RightArm = { 132, 0, 14 }, Sub_RightArm_Fore = { 40, 0, 0 }, Sub_RightArm_Hand = { -104, 0, 0 }, Joint_LeftArm = { 60, 0, -20 }, Sub_LeftArm_Fore = { 40, 0, 0 } })
end
local function stabbed(t: number)
	return w(t, { Joint_CorePos = { 0, -1.2, -1.4 }, Joint_Core = { -22, 10, 0 }, Joint_Head = { -4, -6, 0 }, Joint_RightArm = { 68, 0, -8 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { -22, 0, 0 }, Joint_LeftArm = { -12, 0, -34 }, Sub_LeftArm_Fore = { 60, 0, 0 } })
end
Warden.Kaleidoscope = clip(2.6, { { 0.55, "Whoosh" }, { 0.7, "Hit" }, { 1.15, "Strike" }, { 1.6, "Strike" }, { 2.05, "Whoosh" }, { 2.2, "Strike" } }, {
	w(0, {}),
	reversed(0.48, 1.4),
	stabbed(0.7),
	reversed(0.94, 1.2),
	stabbed(1.15),
	reversed(1.39, 1.2),
	stabbed(1.6),
	w(1.95, { Joint_CorePos = { 0.3, 0.8, 0.8 }, Joint_Core = { 8, -42, -6 }, Joint_Head = { -2, 36, 4 }, Joint_RightArm = { 128, 0, 48 }, Sub_RightArm_Fore = { 54, 0, 0 }, Sub_RightArm_Hand = { 34, -30, 0 }, Joint_LeftArm = { 50, 0, -10 }, Sub_LeftArm_Fore = { 40, 0, 0 } }),
	w(2.2, { Joint_CorePos = { -0.2, -0.7, -2.2 }, Joint_Core = { -14, 26, 7 }, Joint_Head = { -4, -18, 0 }, Joint_RightArm = { 62, 0, -44 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 0, -45, 0 }, Joint_LeftArm = { -4, 0, -36 }, Sub_LeftArm_Fore = { 70, 0, 0 } }),
	w(2.34, { Joint_CorePos = { -0.3, -0.8, -2.0 }, Joint_Core = { -14, 44, 8 }, Joint_Head = { -4, -30, 0 }, Joint_RightArm = { 30, 0, -66 }, Sub_RightArm_Fore = { 14, 0, 0 }, Sub_RightArm_Hand = { -10, -50, 0 }, Joint_LeftArm = { -10, 0, -38 }, Sub_LeftArm_Fore = { 72, 0, 0 } }),
	w(2.6, {}),
})
-- THE MIRROR CRACKS (phase 2): it doesn't roar. It jerks from one broken pose straight into the next, like
-- a reflection in pieces, the crown flying off its head and slamming back.
local function shard(t: number, changes)
	changes.Ease = "Snap"
	return w(t, changes)
end
Warden.Roar = { Duration = 2.0, Punched = true, Markers = { { 0.3, "Hit" }, { 1.0, "Land" } }, Keys = {
	w(0, {}),
	shard(0.3, { Joint_CorePos = { 0, 0.9, 0.3 }, Joint_Core = { 20, 0, 0 }, Joint_Head = { 34, 0, 0 }, Sub_Head_CrownPos = { 0, 2.4, 0 }, Joint_RightArm = { 70, 0, 72 }, Sub_RightArm_Fore = { 10, 0, 0 }, Sub_RightArm_Hand = { 0, 0, 0 }, Joint_LeftArm = { 70, 0, -72 }, Sub_LeftArm_Fore = { 10, 0, 0 } }),
	shard(0.46, { Joint_CorePos = { 0.5, 0.5, 0 }, Joint_Core = { 4, 22, -10 }, Joint_Head = { 8, -30, 24 }, Sub_Head_CrownPos = { 0.4, 2.0, 0 }, Joint_RightArm = { 30, 0, 50 }, Sub_RightArm_Fore = { 70, 0, 0 }, Joint_LeftArm = { 100, 0, -30 }, Sub_LeftArm_Fore = { 0, 0, 0 } }),
	shard(0.6, { Joint_CorePos = { -0.6, 0.8, 0.2 }, Joint_Core = { 16, -24, 11 }, Joint_Head = { 26, 28, -26 }, Sub_Head_CrownPos = { -0.5, 2.5, 0 }, Joint_RightArm = { 118, 0, 40 }, Sub_RightArm_Fore = { 20, 0, 0 }, Joint_LeftArm = { 10, 0, -60 }, Sub_LeftArm_Fore = { 80, 0, 0 } }),
	shard(0.76, { Joint_CorePos = { 0.4, 0.2, 0 }, Joint_Core = { -14, 12, -8 }, Joint_Head = { -30, -14, 18 }, Sub_Head_CrownPos = { 0.3, 1.5, 0 }, Joint_RightArm = { 60, 0, -20 }, Sub_RightArm_Fore = { 90, 0, 0 }, Joint_LeftArm = { 60, 0, 20 }, Sub_LeftArm_Fore = { 90, 0, 0 } }),
	shard(1.0, { Joint_CorePos = { 0, 1.2, 0.3 }, Joint_Core = { 22, 0, 0 }, Joint_Head = { 38, 0, 0 }, Sub_Head_CrownPos = { 0, 3.0, 0 }, Joint_RightArm = { 100, 0, 84 }, Sub_RightArm_Fore = { 0, 0, 0 }, Sub_RightArm_Hand = { 0, 0, 0 }, Joint_LeftArm = { 100, 0, -84 }, Sub_LeftArm_Fore = { 0, 0, 0 } }),
	w(1.42, { Joint_CorePos = { 0, 1.0, 0.3 }, Joint_Core = { 19, 0, 0 }, Joint_Head = { 34, 0, 0 }, Sub_Head_CrownPos = { 0, 2.8, 0 }, Joint_RightArm = { 96, 0, 80 }, Sub_RightArm_Fore = { 4, 0, 0 }, Sub_RightArm_Hand = { 0, 0, 0 }, Joint_LeftArm = { 96, 0, -80 }, Sub_LeftArm_Fore = { 4, 0, 0 } }),
	-- (and all at once it is back on guard, dead still)
	shard(1.6, { Joint_Head = { -4, 0, 12 } }),
	w(1.82, { Joint_Head = { -4, 0, 12 } }),
	shard(2.0, {}),
} }

------------------------------------------------------------------------------------------
-- BROKEN (its stagger filled: it is open): what holds it up fails. It drops, stabs the blade into the
-- floor and hangs off it, the tail crumpled behind it, the mirror hanging off a dead arm; it tries
-- to lift itself, and flickers. Then RECOVER: up off the blade in one pull, and on guard.
------------------------------------------------------------------------------------------
-- (the blade held upright, its point in the floor, whatever the body leans)
local function onBlade(t: number, y: number, lean: number, roll: number, changes)
	local arm, fore = 70, 28
	local key = w(t, {
		Joint_CorePos = { 0, y, -0.4 }, Joint_Core = { -lean, 0, roll },
		Joint_RightArm = { arm, 0, 4 }, Sub_RightArm_Fore = { fore, 0, 0 }, Sub_RightArm_Hand = { lean - arm - fore, 0, -4 - roll },
		Joint_LeftArm = { 8 + lean * 0.6, 0, -14 }, Sub_LeftArm_Fore = { 8, 0, 0 }, Face = -34,
		Sub_Head_CrownPos = { 0, -0.7, 0 }, Sub_Head_Crown = { 0, 0, 13 },
		Sub_Tail_1 = { lean - 46, 0, 0 }, Sub_Tail_2 = { -36, 0, 6 }, Sub_Tail_3 = { -12, 0, 8 },
	})
	for joint, v in changes do
		key[joint] = v
	end
	return key
end
Warden.Broken = clip(3.4, { { 0.55, "Land" } }, {
	w(0, {}),
	w(0.15, { Joint_CorePos = { 0, 0.3, 1.0 }, Joint_Core = { 20, 14, 8 }, Joint_Head = { 30, 16, 10 }, Sub_Head_CrownPos = { 0, 1.4, 0.6 }, Joint_RightArm = { 40, 0, 74 }, Sub_RightArm_Fore = { 20, 0, 0 }, Sub_RightArm_Hand = { 0, 0, 0 }, Joint_LeftArm = { 20, 0, -70 }, Sub_LeftArm_Fore = { 20, 0, 0 } }),
	w(0.34, { Joint_CorePos = { 0, -0.6, 0.4 }, Joint_Core = { 2, 4, 6 }, Joint_Head = { 4, 6, 4 }, Sub_Head_CrownPos = { 0, 0.6, 0.2 }, Joint_RightArm = { 100, 0, 24 }, Sub_RightArm_Fore = { 50, 0, 0 }, Sub_RightArm_Hand = { -110, 0, 0 }, Joint_LeftArm = { 24, 0, -40 }, Sub_LeftArm_Fore = { 10, 0, 0 }, Face = -20 }),
	onBlade(0.55, -2.7, 18, 2, { Joint_Head = { -20, 0, -6 } }),
	onBlade(0.8, -3.0, 24, 5, { Joint_Head = { -34, 0, -9 } }),
	-- (this repeats while it is open: hauling at the blade, and slipping back down it)
	onBlade(1.4, -2.7, 20, 3, { Joint_Head = { -22, 6, -5 } }),
	onBlade(1.95, -2.2, 14, 1, { Joint_Head = { -10, 4, 0 }, Sub_Head_CrownPos = { 0, -0.1, 0 } }),
	onBlade(2.1, -2.9, 23, 6, { Joint_Head = { -34, -8, -10 } }),
	onBlade(2.22, -2.8, 21, -1, { Joint_Head = { -20, 14, 9 } }),
	onBlade(2.34, -3.0, 24, 5, { Joint_Head = { -36, -4, -9 } }),
	onBlade(3.4, -2.7, 20, 3, { Joint_Head = { -22, 6, -5 } }),
})
Warden.Broken.Loop = 1.4
Warden.Broken.Planted = { 0.4, 3.4, "Right" } -- (the blade is IN the floor: FightAim.Clear leaves it there)
Warden.Recover = clip(1.0, { { 0.42, "Whoosh" } }, {
	onBlade(0, -2.7, 20, 3, { Joint_Head = { -22, 6, -5 } }),
	onBlade(0.26, -3.1, 26, 0, { Joint_Head = { -6, 0, 0 } }),
	w(0.5, { Joint_CorePos = { 0, 1.2, 0.2 }, Joint_Core = { 10, -20, 0 }, Joint_Head = { 6, 16, 0 }, Sub_Head_CrownPos = { 0, 1.0, 0 }, Joint_RightArm = { 60, 0, 50 }, Sub_RightArm_Fore = { 20, 0, 0 }, Sub_RightArm_Hand = { 30, 60, 0 }, Joint_LeftArm = { 70, 0, 6 }, Sub_LeftArm_Fore = { 30, 0, 0 } }),
	w(0.76, { Joint_CorePos = { 0, 0.2, 0 }, Joint_Core = { -5, 4, 0 }, Joint_Head = { -4, -2, 0 }, Joint_RightArm = { 4, 0, 14 }, Sub_RightArm_Fore = { 54, 0, 0 }, Sub_RightArm_Hand = { 40, 0, 0 } }),
	w(1.0, {}),
})
Warden.Recover.Planted = { 0, 0.34, "Right" }

------------------------------------------------------------------------------------------
-- DEATH: struck, it flickers between poses, drops onto its blade; its head comes up to look at whoever did
-- it, the blade gives, and it goes down full length on its own mirror. It stays down (Hold).
------------------------------------------------------------------------------------------
local function fallen(t: number, y: number, pitch: number, changes)
	local key = w(t, {
		Joint_CorePos = { 0, y, -3 }, Joint_Core = { -pitch, 0, 7 }, Joint_Head = { 6, 0, 24 },
		Sub_Head_CrownPos = { 0, 1.1, -1.0 }, Sub_Head_Crown = { -30, 0, 24 },
		Joint_RightArm = { 164, 0, 26 }, Sub_RightArm_Fore = { 6, 0, 0 }, Sub_RightArm_Hand = { pitch - 90 + 6, 60, 0 },
		Joint_LeftArm = { 132, 0, -34 }, Sub_LeftArm_Fore = { 14, 0, 0 }, Sub_LeftArm_Hand = { pitch - 146 - 90, 0, 0 },
		Sub_Tail_1 = { pitch - 90, 0, 6 }, Sub_Tail_2 = { 2, 0, 14 }, Sub_Tail_3 = { 2, 0, 18 },
	})
	for joint, v in changes do
		key[joint] = v
	end
	return key
end
Warden.Death = clip(2.9, { { 0.8, "Land" }, { 2.3, "Land" } }, {
	w(0, {}),
	w(0.14, { Joint_CorePos = { 0, 0.6, 1.4 }, Joint_Core = { 26, -10, -8 }, Joint_Head = { 36, -14, -10 }, Sub_Head_CrownPos = { 0, 2.4, 0.6 }, Joint_RightArm = { 50, 0, 80 }, Sub_RightArm_Fore = { 10, 0, 0 }, Sub_RightArm_Hand = { 0, 0, 0 }, Joint_LeftArm = { 40, 0, -80 }, Sub_LeftArm_Fore = { 10, 0, 0 } }),
	w(0.27, { Joint_CorePos = { 0.6, 0.2, 0.8 }, Joint_Core = { -10, 24, 10 }, Joint_Head = { -24, -26, 22 }, Sub_Head_CrownPos = { 0.5, 1.2, 0 }, Joint_RightArm = { 90, 0, 30 }, Sub_RightArm_Fore = { 60, 0, 0 }, Sub_RightArm_Hand = { 0, 0, 0 }, Joint_LeftArm = { 60, 0, 10 }, Sub_LeftArm_Fore = { 70, 0, 0 } }),
	w(0.42, { Joint_CorePos = { -0.6, 0.4, 0.8 }, Joint_Core = { 16, -22, -9 }, Joint_Head = { 28, 24, -20 }, Sub_Head_CrownPos = { -0.5, 1.8, 0 }, Joint_RightArm = { 110, 0, 40 }, Sub_RightArm_Fore = { 40, 0, 0 }, Sub_RightArm_Hand = { -90, 0, 0 }, Joint_LeftArm = { 20, 0, -60 }, Sub_LeftArm_Fore = { 20, 0, 0 } }),
	onBlade(0.8, -2.9, 22, 4, { Joint_Head = { -36, 0, -8 } }),
	onBlade(1.15, -3.1, 25, 6, { Joint_Head = { -40, 0, -10 } }),
	-- (it looks up)
	onBlade(1.6, -2.7, 19, 2, { Joint_Head = { 18, 0, 10 }, Sub_Head_CrownPos = { 0, 0, 0 } }),
	onBlade(1.85, -2.8, 22, 3, { Joint_Head = { 16, 0, 12 }, Sub_Head_CrownPos = { 0, 0, 0 } }),
	fallen(2.08, -4.7, 52, { Joint_CorePos = { 0, -4.6, -2.0 }, Joint_Head = { 4, 0, 16 }, Sub_Head_CrownPos = { 0, 0.8, -0.4 }, Joint_RightArm = { 110, 0, 20 }, Sub_RightArm_Fore = { 10, 0, 0 }, Sub_RightArm_Hand = { -40, 20, 0 }, Joint_LeftArm = { 90, 0, -24 } }),
	fallen(2.3, -6.3, 87, {}),
	fallen(2.44, -5.9, 84, { Joint_Head = { 12, 0, 22 } }),
	fallen(2.6, -6.3, 87, {}),
	fallen(2.9, -6.3, 87, {}),
})
Warden.Death.Planted = { 0.6, 1.9, "Right" }
Warden.Death.Lies = 1.9
Warden.Death.Hold = true

------------------------------------------------------------------------------------------
-- GETTING UP after it has been floored: it doesn't get its feet under it, it has none. It is LIFTED:
-- up off the floor just as it lies, everything hanging, then it swings upright in the air and the
-- blade comes round to guard.
------------------------------------------------------------------------------------------
-- (`low`: how high its middle lies; `x`, `z`: how it is turned lying there)
local function lifted(x: number, z: number, low: number)
	local limp = x > 0 and -70 or 80 -- (hanging straight down from a body lying on its back / its front)
	return clip(1.95, { { 0.45, "Whoosh" }, { 1.3, "Whoosh" } }, {
		w(0, { Joint_CorePos = { 0, low - 9.5, 0 }, Joint_Core = { x, 0, z }, Joint_RightArm = { x < 0 and 150 or 20, 0, 50 }, Sub_RightArm_Fore = { 6, 0, 0 }, Sub_RightArm_Hand = { 0, 90, 0 }, Joint_LeftArm = { x < 0 and 140 or 20, 0, -50 }, Sub_LeftArm_Fore = { 6, 0, 0 }, Sub_LeftArm_Hand = { -90, 0, 0 }, Sub_Tail_1 = { 0, 0, 0 }, Sub_Tail_2 = { 0, 0, 0 }, Sub_Tail_3 = { 0, 0, 0 } }),
		w(0.35, { Joint_CorePos = { 0, low - 8.9, 0 }, Joint_Core = { x * 0.98, 0, z }, Joint_Head = { x > 0 and 24 or -24, 0, 0 }, Joint_RightArm = { x < 0 and 130 or 0, 0, 44 }, Sub_RightArm_Fore = { 4, 0, 0 }, Sub_RightArm_Hand = { 0, 60, 0 }, Joint_LeftArm = { x < 0 and 124 or 0, 0, -44 }, Sub_LeftArm_Fore = { 4, 0, 0 }, Sub_LeftArm_Hand = { -80, 0, 0 }, Sub_Tail_1 = { 0, 0, 0 }, Sub_Tail_2 = { 0, 0, 0 }, Sub_Tail_3 = { 0, 0, 0 } }),
		w(0.85, { Joint_CorePos = { 0, 0.4, 0 }, Joint_Core = { x * 0.8, 0, z * 0.8 }, Joint_Head = { x > 0 and 34 or -34, 0, 0 }, Joint_RightArm = { limp * 0.8, 0, 26 }, Sub_RightArm_Fore = { 8, 0, 0 }, Sub_RightArm_Hand = { 4, 0, 0 }, Joint_LeftArm = { limp * 0.8, 0, -26 }, Sub_LeftArm_Fore = { 8, 0, 0 }, Sub_LeftArm_Hand = { -20, 0, 0 }, Sub_Tail_1 = { -x * 0.2, 0, 0 }, Sub_Tail_2 = { -x * 0.25, 0, 0 }, Sub_Tail_3 = { -x * 0.2, 0, 0 } }),
		w(1.3, { Joint_CorePos = { 0, 1.5, 0 }, Joint_Core = { -x * 0.13, 0, -z * 0.1 }, Joint_Head = { -x * 0.08, 0, 0 }, Sub_Head_CrownPos = { 0, 0.9, 0 }, Joint_RightArm = { 40, 0, 56 }, Sub_RightArm_Fore = { 14, 0, 0 }, Sub_RightArm_Hand = { 20, 60, 0 }, Joint_LeftArm = { 30, 0, -40 }, Sub_LeftArm_Fore = { 30, 0, 0 }, Sub_Tail_1 = { x * 0.2, 0, 0 }, Sub_Tail_2 = { x * 0.25, 0, 0 }, Sub_Tail_3 = { x * 0.2, 0, 0 } }),
		w(1.65, { Joint_CorePos = { 0, 0.2, 0 }, Joint_Core = { 3, 0, 0 }, Joint_RightArm = { 6, 0, 16 }, Sub_RightArm_Fore = { 52, 0, 0 }, Sub_RightArm_Hand = { 40, 0, 0 } }),
		w(1.95, {}),
	})
end
Warden.GetUp_Back = lifted(86, 0, 2.3)
Warden.GetUp_Front = lifted(-86, 0, 2.7)
Warden.GetUp_SideL = lifted(-8, 78, 4.6)
Warden.GetUp_SideR = lifted(-8, -78, 4.6)
Warden.GetUp_Feet = clip(0.9, { { 0.3, "Whoosh" } }, {
	w(0, { Joint_CorePos = { 0, -1.0, 0 }, Joint_Core = { 12, 0, 9 }, Joint_RightArm = { 30, 0, 56 }, Joint_LeftArm = { 30, 0, -50 } }),
	w(0.4, { Joint_CorePos = { 0, 0.5, 0 }, Joint_Core = { -6, 0, -4 }, Joint_RightArm = { 14, 0, 26 } }),
	w(0.9, {}),
})

------------------------------------------------------------------------------------------
-- HOW IT TAKES A HIT (NightmareAnimator:React, laid on top of whatever it is doing). It is glass: a
-- light blow makes it RING, a fast shiver that dies away, and hardly moves it. A big one has
-- nothing to stop it, so it slides away on the air, stretched out behind the point it was hit.
------------------------------------------------------------------------------------------
local function ring(duration: number, keys)
	return { Duration = duration, Curve = "Spline", Keys = keys }
end
Warden.Reactions = {
	Jab = ring(0.36, {
		{ T = 0 },
		{ T = 0.04, Ease = "Out", Joint_Core = { 2, 0, 1 }, Joint_Head = { 9, 5, 0 }, Sub_Head_CrownPos = { 0, 0.35, 0.1 } },
		{ T = 0.09, Joint_Core = { -1, 0, -1 }, Joint_Head = { -4, -3, 2 }, Sub_Head_CrownPos = { 0, 0.1, 0 }, Sub_RightArm_Hand = { 4, 0, 0 } },
		{ T = 0.15, Joint_Core = { 1, 0, 1 }, Joint_Head = { 2, 2, -2 }, Sub_Head_CrownPos = { 0, 0.25, 0 }, Sub_RightArm_Hand = { -3, 0, 0 } },
		{ T = 0.22, Joint_Head = { -1, -1, 1 }, Sub_RightArm_Hand = { 2, 0, 0 } },
		{ T = 0.36 },
	}),
	Cross = ring(0.55, {
		{ T = 0 },
		{ T = 0.06, Ease = "Out", Joint_CorePos = { 0, 0.05, 0.5 }, Joint_Core = { 6, -9, 0 }, Joint_Head = { 14, -14, 0 }, Sub_Head_CrownPos = { 0, 0.7, 0.3 }, Joint_LeftArm = { 14, 0, 6 }, Sub_RightArm_Hand = { -10, 0, 0 } },
		{ T = 0.18, Joint_CorePos = { 0, 0, 0.7 }, Joint_Core = { 1, 3, 0 }, Joint_Head = { -5, 5, 3 }, Sub_Head_CrownPos = { 0, 0.2, 0 }, Sub_RightArm_Hand = { 6, 0, 0 } },
		{ T = 0.32, Joint_CorePos = { 0, 0, 0.35 }, Joint_Head = { 2, -2, -2 }, Sub_Head_CrownPos = { 0, 0.3, 0 }, Sub_RightArm_Hand = { -3, 0, 0 } },
		{ T = 0.55 },
	}),
	HookL = ring(0.7, {
		{ T = 0 },
		{ T = 0.07, Ease = "Out", Joint_CorePos = { -0.5, 0, 0.1 }, Joint_Core = { 2, 16, 7 }, Joint_Head = { 2, 30, 16 }, Sub_Head_CrownPos = { 0.6, 0.6, 0 }, Joint_RightArm = { 4, 0, 16 } },
		{ T = 0.26, Joint_CorePos = { -0.8, 0, 0.1 }, Joint_Core = { 0, 5, 3 }, Joint_Head = { -2, -8, -4 }, Sub_Head_CrownPos = { -0.2, 0.2, 0 }, Joint_RightArm = { -4, 0, -6 } },
		{ T = 0.45, Joint_CorePos = { -0.3, 0, 0 }, Joint_Core = { 0, -2, -1 }, Joint_Head = { 0, 3, 2 } },
		{ T = 0.7 },
	}),
	HookR = ring(0.7, {
		{ T = 0 },
		{ T = 0.07, Ease = "Out", Joint_CorePos = { 0.5, 0, 0.1 }, Joint_Core = { 2, -16, -7 }, Joint_Head = { 2, -30, -16 }, Sub_Head_CrownPos = { -0.6, 0.6, 0 }, Joint_LeftArm = { 4, 0, -16 } },
		{ T = 0.26, Joint_CorePos = { 0.8, 0, 0.1 }, Joint_Core = { 0, -5, -3 }, Joint_Head = { -2, 8, 4 }, Sub_Head_CrownPos = { 0.2, 0.2, 0 }, Joint_LeftArm = { -4, 0, 6 } },
		{ T = 0.45, Joint_CorePos = { 0.3, 0, 0 }, Joint_Core = { 0, 2, 1 }, Joint_Head = { 0, -3, -2 } },
		{ T = 0.7 },
	}),
	Upper = ring(0.8, {
		{ T = 0 },
		{ T = 0.08, Ease = "Out", Joint_CorePos = { 0, 0.8, 0.3 }, Joint_Core = { 12, 0, 0 }, Joint_Head = { 34, 0, 0 }, Sub_Head_CrownPos = { 0, 1.8, 0.4 }, Joint_RightArm = { -10, 0, 16 }, Joint_LeftArm = { -10, 0, -16 } },
		{ T = 0.3, Joint_CorePos = { 0, 1.1, 0.4 }, Joint_Core = { 6, 0, 0 }, Joint_Head = { 4, 0, 5 }, Sub_Head_CrownPos = { 0, 0.9, 0.1 }, Joint_RightArm = { 4, 0, 4 } },
		{ T = 0.55, Joint_CorePos = { 0, 0.3, 0.1 }, Joint_Core = { -2, 0, 0 }, Joint_Head = { -4, 0, -2 }, Sub_Head_CrownPos = { 0, -0.2, 0 } },
		{ T = 0.8 },
	}),
	-- (into the heart-gem: it folds round it and hangs there)
	Body = ring(0.85, {
		{ T = 0 },
		{ T = 0.08, Ease = "Out", Joint_CorePos = { 0, 0.1, 1.0 }, Joint_Core = { -20, 0, 0 }, Joint_Head = { -18, 0, 0 }, Sub_Head_CrownPos = { 0, 0.6, -0.5 }, Joint_RightArm = { 22, 0, -4 }, Joint_LeftArm = { 22, 0, 4 } },
		{ T = 0.36, Joint_CorePos = { 0, -0.2, 1.2 }, Joint_Core = { -13, 0, 2 }, Joint_Head = { -8, 0, 4 }, Joint_RightArm = { 12, 0, -2 }, Joint_LeftArm = { 12, 0, 2 } },
		{ T = 0.6, Joint_CorePos = { 0, 0, 0.5 }, Joint_Core = { 2, 0, 0 }, Joint_Head = { 3, 0, 0 } },
		{ T = 0.85 },
	}),
	-- (there are no legs to take: the tail is swept out from under it, and it pivots on the air)
	Leg = ring(0.95, {
		{ T = 0 },
		{ T = 0.1, Ease = "Out", Joint_CorePos = { 0.4, -0.5, 0 }, Joint_Core = { -4, 0, 17 }, Joint_Head = { 2, 0, -12 }, Joint_RightArm = { 10, 0, 26 }, Sub_Tail_1 = { 0, 0, 16 }, Sub_Tail_2 = { 0, 0, 14 } },
		{ T = 0.38, Joint_CorePos = { 0.2, -0.3, 0 }, Joint_Core = { 0, 0, -7 }, Joint_Head = { 0, 0, 5 }, Joint_RightArm = { 4, 0, 4 }, Joint_LeftArm = { 4, 0, -14 }, Sub_Tail_1 = { 0, 0, -10 }, Sub_Tail_2 = { 0, 0, -12 } },
		{ T = 0.66, Joint_Core = { 0, 0, 3 }, Sub_Tail_1 = { 0, 0, 5 }, Sub_Tail_2 = { 0, 0, 6 } },
		{ T = 0.95 },
	}),
	-- (nothing to brace on: it is sent sliding back, limbs and tail streaming after it, and brings itself
	-- to a stop on the air)
	Heavy = ring(1.15, {
		{ T = 0 },
		{ T = 0.1, Ease = "Out", Joint_CorePos = { 0, 0.4, 2.0 }, Joint_Core = { -16, 8, 5 }, Joint_Head = { -12, 10, 6 }, Sub_Head_CrownPos = { 0, 0.8, -1.2 }, Joint_RightArm = { 46, 0, 14 }, Sub_RightArm_Fore = { -20, 0, 0 }, Joint_LeftArm = { 40, 0, -14 }, Sub_LeftArm_Fore = { -20, 0, 0 } },
		{ T = 0.4, Joint_CorePos = { 0, 0.2, 2.8 }, Joint_Core = { 9, -4, -5 }, Joint_Head = { 14, -6, -6 }, Sub_Head_CrownPos = { 0, 0.5, 0.2 }, Joint_RightArm = { 8, 0, 26 }, Joint_LeftArm = { 6, 0, -26 } },
		{ T = 0.78, Joint_CorePos = { 0, 0, 1.0 }, Joint_Core = { -5, 0, 1 }, Joint_Head = { -3, 0, 2 }, Joint_RightArm = { -4, 0, 4 }, Joint_LeftArm = { -2, 0, -4 } },
		{ T = 1.15 },
	}),
}

return Warden
