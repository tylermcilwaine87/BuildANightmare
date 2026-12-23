--[[
	TitanPoses  (ModuleScript, data only)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/TitanPoses

	THE SCRAP TITAN's own animations: its attacks, how it takes a hit, breaks, falls, gets up and
	dies. Nobody else moves like this: tons of scrap on short thick legs, everything started by
	the hips and dragged round after them, the wrecking ball always late and always heavy.
	Read by BossPoses (as BossPoses.ScrapTitan) and played by NightmareAnimator, at the speed that
	lands each "Hit" marker on the server's impact.

	Rig (Services/Bosses/ScrapTitan.BuildModel): Joint_Core (+ Joint_CorePos), Joint_Head,
	Sub_Head_Jaw (-X opens), Joint_RightArm (the wrecking ball) + Sub_RightArm_Fore, Joint_LeftArm
	(the magnet) + Sub_LeftArm_Fore (+X folds a forearm up), Sub_Legs_L/R, Knee_L/R (-X bends the
	shin back), Ankle_L/R.

	THE LEGS ARE THE GAIT'S: its feet are planted, and its knees bend for wherever a clip takes the
	body (Gait). A clip keys a leg only to pick that foot up (a stomp, a step into a blow).
]]

-- `sink`: how deep it sits into its knees (1 = 0.6 studs)
local function k(t: number, sink: number, changes)
	local key = { T = t, Joint_CorePos = { 0, -0.6 * sink, 0 } }
	for joint, v in changes do
		key[joint] = v
	end
	return key
end

local Titan = {}

------------------------------------------------------------------------------------------
-- ATTACKS
------------------------------------------------------------------------------------------
-- SWIPE: a stamp of the right foot loads it, the ball swung out wide with the elbow cocked, then
-- backhanded right across the front, arm at full length, the torso dragged round after it.
Titan.Swipe = {
	Duration = 1.75,
	Markers = { { 0.5, "StepR" }, { 0.5, "Whoosh" }, { 0.85, "Hit" }, { 0.85, "StepL" } },
	Keys = {
		{ T = 0 },
		k(0.27, 0.7, { Joint_Core = { 3, -12, 5 }, Joint_Head = { 0, 12, -3 }, Sub_Head_Jaw = { -4, 0, 0 }, Joint_RightArm = { 32, 0, 46 }, Sub_RightArm_Fore = { 34, 0, 0 }, Joint_LeftArm = { 28, 0, -16 }, Sub_LeftArm_Fore = { 30, 0, 0 }, Sub_Legs_R = { 44, 0, 0 }, Knee_R = { -66, 0, 0 } }),
		k(0.5, 1.5, { Joint_Core = { 4, -30, -4 }, Joint_Head = { 0, 26, 0 }, Sub_Head_Jaw = { -10, 0, 0 }, Joint_RightArm = { 66, 0, 78 }, Sub_RightArm_Fore = { 44, 0, 0 }, Joint_LeftArm = { 34, 0, -22 }, Sub_LeftArm_Fore = { 40, 0, 0 } }),
		k(0.85, 1.8, { Joint_Core = { -10, 20, 3 }, Joint_Head = { -4, -10, 0 }, Sub_Head_Jaw = { -24, 0, 0 }, Joint_RightArm = { 85, 0, -30 }, Joint_LeftArm = { 6, 0, -36 }, Sub_LeftArm_Fore = { 22, 0, 0 } }),
		k(1.12, 1.6, { Joint_Core = { -13, 40, 6 }, Joint_Head = { -4, -22, 0 }, Sub_Head_Jaw = { -14, 0, 0 }, Joint_RightArm = { 66, 0, -72 }, Sub_RightArm_Fore = { 26, 0, 0 }, Joint_LeftArm = { -4, 0, -40 }, Sub_LeftArm_Fore = { 16, 0, 0 } }),
		k(1.45, 0.7, { Joint_Core = { -5, 18, 2 }, Joint_Head = { -2, -8, 0 }, Joint_RightArm = { 28, 0, -16 }, Sub_RightArm_Fore = { 18, 0, 0 }, Joint_LeftArm = { 14, 0, -18 }, Sub_LeftArm_Fore = { 14, 0, 0 } }),
		{ T = 1.75 },
	},
}

-- SCRAP BARRAGE: it hunkers down over the reactor, arms folded in round it while it builds, then
-- throws its chest up to the sky, arms flung out, and vents a storm of scrap; three kicks of
-- recoil go through it.
Titan.Barrage = {
	Duration = 1.9,
	Markers = { { 0.7, "StepL" }, { 0.7, "Whoosh" }, { 1.1, "Hit" } },
	Keys = {
		{ T = 0 },
		k(0.4, 1.8, { Joint_Core = { -16, 0, 3 }, Joint_Head = { -18, 0, 0 }, Joint_RightArm = { 34, 0, 8 }, Sub_RightArm_Fore = { 52, 0, 0 }, Joint_LeftArm = { 34, 0, -8 }, Sub_LeftArm_Fore = { 52, 0, 0 } }),
		k(0.72, 2.7, { Joint_Core = { -24, 0, -2 }, Joint_Head = { -24, 0, 0 }, Joint_RightArm = { 40, 0, -8 }, Sub_RightArm_Fore = { 78, 0, 0 }, Joint_LeftArm = { 40, 0, 8 }, Sub_LeftArm_Fore = { 78, 0, 0 } }),
		k(1.1, 0.2, { Joint_Core = { 22, 0, 0 }, Joint_Head = { 26, 0, 0 }, Sub_Head_Jaw = { -32, 0, 0 }, Joint_RightArm = { 118, 0, 62 }, Sub_RightArm_Fore = { 12, 0, 0 }, Joint_LeftArm = { 118, 0, -62 }, Sub_LeftArm_Fore = { 12, 0, 0 } }),
		k(1.28, 0.9, { Joint_Core = { 14, 0, 3 }, Joint_Head = { 20, 4, 0 }, Sub_Head_Jaw = { -24, 0, 0 }, Joint_RightArm = { 108, 0, 56 }, Sub_RightArm_Fore = { 24, 0, 0 }, Joint_LeftArm = { 114, 0, -60 }, Sub_LeftArm_Fore = { 14, 0, 0 } }),
		k(1.42, 0.3, { Joint_Core = { 19, 0, -3 }, Joint_Head = { 23, -4, 0 }, Sub_Head_Jaw = { -30, 0, 0 }, Joint_RightArm = { 116, 0, 60 }, Sub_RightArm_Fore = { 12, 0, 0 }, Joint_LeftArm = { 106, 0, -54 }, Sub_LeftArm_Fore = { 26, 0, 0 } }),
		k(1.6, 0.7, { Joint_Core = { 8, 0, 0 }, Joint_Head = { 10, 0, 0 }, Sub_Head_Jaw = { -10, 0, 0 }, Joint_RightArm = { 70, 0, 36 }, Sub_RightArm_Fore = { 26, 0, 0 }, Joint_LeftArm = { 70, 0, -36 }, Sub_LeftArm_Fore = { 26, 0, 0 } }),
		{ T = 1.9 },
	},
}

-- MAGNET PULL: braced wide, the magnet thrust out at them and dragging, the whole body hauling
-- back against it, then the ball comes up with the elbow bent and SMASHES down at its feet.
Titan.MagnetPull = {
	Duration = 2.6,
	Markers = { { 0.8, "StepL" }, { 1.2, "Hit" }, { 1.65, "Whoosh" }, { 1.9, "Land" } },
	Keys = {
		{ T = 0 },
		-- the left foot picked up and planted ahead: it braces on it
		k(0.45, 0.8, { Joint_Core = { 6, 14, -5 }, Joint_Head = { -2, -8, 0 }, Joint_LeftArm = { 40, 0, -30 }, Sub_LeftArm_Fore = { 70, 0, 0 }, Joint_RightArm = { 16, 0, 22 }, Sub_RightArm_Fore = { 20, 0, 0 }, Sub_Legs_L = { 46, 0, 0 }, Knee_L = { -60, 0, 0 } }),
		k(0.8, 1.9, { Joint_Core = { -8, -17, 0 }, Joint_Head = { -6, 12, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_LeftArm = { 95, 0, 10 }, Joint_RightArm = { 8, 0, 34 }, Sub_RightArm_Fore = { 40, 0, 0 } }),
		k(1.0, 2.0, { Joint_CorePos = { 0, -1.2, 0.3 }, Joint_Core = { 2, -15, 3 }, Joint_Head = { -8, 12, 0 }, Sub_Head_Jaw = { -14, 0, 0 }, Joint_LeftArm = { 92, 0, 6 }, Joint_RightArm = { 4, 0, 38 }, Sub_RightArm_Fore = { 44, 0, 0 } }),
		k(1.2, 2.2, { Joint_CorePos = { 0, -1.3, 0.55 }, Joint_Core = { 8, -13, -3 }, Joint_Head = { -10, 10, 0 }, Sub_Head_Jaw = { -22, 0, 0 }, Joint_LeftArm = { 88, 0, 8 }, Sub_LeftArm_Fore = { 8, 0, 0 }, Joint_RightArm = { 6, 0, 36 }, Sub_RightArm_Fore = { 44, 0, 0 } }),
		-- (hauled in, the magnet elbow folds with them)
		k(1.38, 1.6, { Joint_Core = { 8, -24, 0 }, Joint_Head = { -6, 16, 0 }, Sub_Head_Jaw = { -12, 0, 0 }, Joint_LeftArm = { 74, 0, 4 }, Sub_LeftArm_Fore = { 40, 0, 0 }, Joint_RightArm = { 70, 0, 40 }, Sub_RightArm_Fore = { 80, 0, 0 } }),
		k(1.65, 0.2, { Joint_Core = { 14, -8, 0 }, Joint_Head = { 6, 4, 0 }, Sub_Head_Jaw = { -18, 0, 0 }, Joint_RightArm = { 170, 0, 12 }, Sub_RightArm_Fore = { 48, 0, 0 }, Joint_LeftArm = { 50, 0, -10 }, Sub_LeftArm_Fore = { 50, 0, 0 } }),
		k(1.9, 3.2, { Joint_CorePos = { 0, -1.9, -0.3 }, Joint_Core = { -32, 4, 0 }, Joint_Head = { 12, 0, 0 }, Sub_Head_Jaw = { -26, 0, 0 }, Joint_RightArm = { 54, 0, 0 }, Joint_LeftArm = { 6, 0, -34 }, Sub_LeftArm_Fore = { 30, 0, 0 } }),
		k(2.2, 2.6, { Joint_Core = { -26, 2, 0 }, Joint_Head = { 8, 0, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_RightArm = { 46, 0, 0 }, Sub_RightArm_Fore = { 8, 0, 0 }, Joint_LeftArm = { 12, 0, -24 }, Sub_LeftArm_Fore = { 24, 0, 0 } }),
		{ T = 2.6 },
	},
}

-- OVERDRIVE: it curls in as the reactor blows, then throws itself open, head back, jaw wide,
-- the whole frame shaking itself apart.
Titan.Roar = {
	Duration = 2.0,
	Markers = { { 0.3, "Hit" }, { 0.3, "Land" } },
	Keys = {
		{ T = 0 },
		k(0.14, 2.2, { Joint_Core = { -20, 0, 0 }, Joint_Head = { -20, 0, 0 }, Joint_RightArm = { 40, 0, -4 }, Sub_RightArm_Fore = { 70, 0, 0 }, Joint_LeftArm = { 40, 0, 4 }, Sub_LeftArm_Fore = { 70, 0, 0 } }),
		k(0.3, 0.9, { Joint_Core = { 18, 0, 0 }, Joint_Head = { 32, 0, 0 }, Sub_Head_Jaw = { -40, 0, 0 }, Joint_RightArm = { 74, 0, 72 }, Sub_RightArm_Fore = { 34, 0, 0 }, Joint_LeftArm = { 74, 0, -72 }, Sub_LeftArm_Fore = { 34, 0, 0 } }),
		k(0.55, 1.2, { Joint_Core = { 16, 4, 5 }, Joint_Head = { 30, 9, 0 }, Sub_Head_Jaw = { -32, 0, 0 }, Joint_RightArm = { 82, 0, 76 }, Sub_RightArm_Fore = { 22, 0, 0 }, Joint_LeftArm = { 68, 0, -64 }, Sub_LeftArm_Fore = { 46, 0, 0 } }),
		k(0.8, 0.8, { Joint_Core = { 18, -4, -5 }, Joint_Head = { 32, -9, 0 }, Sub_Head_Jaw = { -42, 0, 0 }, Joint_RightArm = { 68, 0, 64 }, Sub_RightArm_Fore = { 46, 0, 0 }, Joint_LeftArm = { 82, 0, -76 }, Sub_LeftArm_Fore = { 22, 0, 0 } }),
		k(1.05, 1.2, { Joint_Core = { 16, 4, 4 }, Joint_Head = { 30, 7, 0 }, Sub_Head_Jaw = { -34, 0, 0 }, Joint_RightArm = { 80, 0, 74 }, Sub_RightArm_Fore = { 24, 0, 0 }, Joint_LeftArm = { 70, 0, -66 }, Sub_LeftArm_Fore = { 42, 0, 0 } }),
		k(1.3, 0.9, { Joint_Core = { 17, -3, -4 }, Joint_Head = { 30, -7, 0 }, Sub_Head_Jaw = { -40, 0, 0 }, Joint_RightArm = { 72, 0, 68 }, Sub_RightArm_Fore = { 38, 0, 0 }, Joint_LeftArm = { 80, 0, -74 }, Sub_LeftArm_Fore = { 24, 0, 0 } }),
		k(1.65, 1.5, { Joint_Core = { -8, 0, 0 }, Joint_Head = { -6, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 }, Joint_RightArm = { 34, 0, 34 }, Sub_RightArm_Fore = { 40, 0, 0 }, Joint_LeftArm = { 34, 0, -34 }, Sub_LeftArm_Fore = { 40, 0, 0 } }),
		{ T = 2.0 },
	},
}

-- GROUND SLAM: it squats deep with both fists coming up, springs into the air arching back with
-- the fists high over its head (the gait tucks its legs, then reaches them down), and comes
-- down with its whole weight, both fists into the floor. Holds it (the punish window starts
-- here), then heaves itself upright.
Titan.Slam = {
	Duration = 1.9,
	Markers = { { 0.35, "StepL" }, { 0.8, "Whoosh" }, { 1.3, "Hit" }, { 1.3, "Land" } },
	Keys = {
		{ T = 0 },
		k(0.4, 3.4, { Joint_CorePos = { 0, -2.1, 0.2 }, Joint_Core = { -18, 0, 0 }, Joint_Head = { 10, 0, 0 }, Joint_RightArm = { 40, 0, 20 }, Sub_RightArm_Fore = { 58, 0, 0 }, Joint_LeftArm = { 40, 0, -20 }, Sub_LeftArm_Fore = { 58, 0, 0 } }),
		{ T = 0.8, Joint_CorePos = { 0, 0.15, 0 }, Joint_Core = { 14, 0, 0 }, Joint_Head = { -10, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 }, Joint_RightArm = { 164, 0, 12 }, Sub_RightArm_Fore = { 26, 0, 0 }, Joint_LeftArm = { 164, 0, -12 }, Sub_LeftArm_Fore = { 26, 0, 0 } },
		{ T = 1.05, Joint_CorePos = { 0, 0.4, 0 }, Joint_Core = { 20, 0, 0 }, Joint_Head = { -14, 0, 0 }, Sub_Head_Jaw = { -26, 0, 0 }, Joint_RightArm = { 184, 0, 8 }, Sub_RightArm_Fore = { 52, 0, 0 }, Joint_LeftArm = { 184, 0, -8 }, Sub_LeftArm_Fore = { 52, 0, 0 } },
		k(1.3, 1.9 / 0.6, { Joint_CorePos = { 0, -1.9, -0.4 }, Joint_Core = { -38, 0, 0 }, Joint_Head = { 22, 0, 0 }, Sub_Head_Jaw = { -34, 0, 0 }, Joint_RightArm = { 72, 0, 8 }, Joint_LeftArm = { 72, 0, -8 } }),
		k(1.55, 1.7 / 0.6, { Joint_CorePos = { 0, -1.7, -0.35 }, Joint_Core = { -34, 0, 0 }, Joint_Head = { 14, 0, 0 }, Sub_Head_Jaw = { -10, 0, 0 }, Joint_RightArm = { 62, 0, 10 }, Sub_RightArm_Fore = { 10, 0, 0 }, Joint_LeftArm = { 62, 0, -10 }, Sub_LeftArm_Fore = { 10, 0, 0 } }),
		{ T = 1.9 },
	},
}

-- WRECKING COMBO: the ball swung across, backhanded back, raised and smashed down.
Titan.WreckingCombo = {
	Duration = 3.0,
	Markers = { { 0.5, "StepR" }, { 0.5, "Whoosh" }, { 0.85, "Hit" }, { 1.1, "Whoosh" }, { 1.45, "Strike" }, { 1.8, "Whoosh" }, { 2.15, "Land" } },
	Keys = {
		{ T = 0 },
		k(0.27, 0.7, { Joint_Core = { 3, -12, 5 }, Joint_Head = { 0, 12, -3 }, Joint_RightArm = { 32, 0, 46 }, Sub_RightArm_Fore = { 34, 0, 0 }, Joint_LeftArm = { 28, 0, -16 }, Sub_LeftArm_Fore = { 30, 0, 0 }, Sub_Legs_R = { 44, 0, 0 }, Knee_R = { -66, 0, 0 } }),
		k(0.5, 1.5, { Joint_Core = { 4, -30, -4 }, Joint_Head = { 0, 26, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_RightArm = { 66, 0, 78 }, Sub_RightArm_Fore = { 44, 0, 0 }, Joint_LeftArm = { 34, 0, -22 }, Sub_LeftArm_Fore = { 40, 0, 0 } }),
		k(0.85, 1.8, { Joint_Core = { -10, 20, 3 }, Joint_Head = { -4, -10, 0 }, Sub_Head_Jaw = { -20, 0, 0 }, Joint_RightArm = { 85, 0, -30 }, Joint_LeftArm = { 6, 0, -36 }, Sub_LeftArm_Fore = { 22, 0, 0 } }),
		-- (wound right up the other way, the elbow folding across its chest)
		k(1.12, 2.1, { Joint_Core = { -12, 42, 6 }, Joint_Head = { -4, -26, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_RightArm = { 72, 0, -66 }, Sub_RightArm_Fore = { 50, 0, 0 }, Joint_LeftArm = { -6, 0, -42 }, Sub_LeftArm_Fore = { 20, 0, 0 } }),
		-- the BACKHAND: back across to the right
		k(1.45, 1.6, { Joint_Core = { -8, -30, -5 }, Joint_Head = { -4, 15, 0 }, Sub_Head_Jaw = { -22, 0, 0 }, Joint_RightArm = { 85, 0, 55 }, Joint_LeftArm = { 30, 0, -14 }, Sub_LeftArm_Fore = { 46, 0, 0 } }),
		k(1.63, 1.2, { Joint_Core = { 4, -34, -2 }, Joint_Head = { 2, 18, 0 }, Joint_RightArm = { 116, 0, 62 }, Sub_RightArm_Fore = { 56, 0, 0 }, Joint_LeftArm = { 46, 0, -10 }, Sub_LeftArm_Fore = { 50, 0, 0 } }),
		k(1.85, 0.1, { Joint_Core = { 14, -8, 0 }, Joint_Head = { 8, 4, 0 }, Sub_Head_Jaw = { -16, 0, 0 }, Joint_RightArm = { 172, 0, 12 }, Sub_RightArm_Fore = { 50, 0, 0 }, Joint_LeftArm = { 60, 0, -10 }, Sub_LeftArm_Fore = { 44, 0, 0 } }),
		-- the SMASH
		k(2.15, 3.2, { Joint_CorePos = { 0, -1.9, -0.3 }, Joint_Core = { -32, 4, 0 }, Joint_Head = { 12, 0, 0 }, Sub_Head_Jaw = { -30, 0, 0 }, Joint_RightArm = { 54, 0, 0 }, Joint_LeftArm = { 6, 0, -34 }, Sub_LeftArm_Fore = { 30, 0, 0 } }),
		k(2.5, 2.7, { Joint_Core = { -26, 2, 0 }, Joint_Head = { 8, 0, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_RightArm = { 46, 0, 0 }, Sub_RightArm_Fore = { 8, 0, 0 }, Joint_LeftArm = { 12, 0, -24 }, Sub_LeftArm_Fore = { 24, 0, 0 } }),
		{ T = 3.0 },
	},
}

-- MAGNET UPPERCUT: the magnet drags them in, the ball comes up under them, a stomp.
Titan.MagnetUppercut = {
	Duration = 2.8,
	Markers = { { 0.8, "StepL" }, { 1.0, "Hit" }, { 1.25, "Whoosh" }, { 1.5, "Strike" }, { 2.15, "Land" } },
	Keys = {
		{ T = 0 },
		k(0.42, 0.8, { Joint_Core = { 6, 14, -5 }, Joint_Head = { -2, -8, 0 }, Joint_LeftArm = { 40, 0, -30 }, Sub_LeftArm_Fore = { 70, 0, 0 }, Joint_RightArm = { 16, 0, 22 }, Sub_RightArm_Fore = { 20, 0, 0 }, Sub_Legs_L = { 46, 0, 0 }, Knee_L = { -60, 0, 0 } }),
		k(0.8, 1.9, { Joint_Core = { -8, -17, 0 }, Joint_Head = { -6, 12, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_LeftArm = { 95, 0, 10 }, Joint_RightArm = { 8, 0, 34 }, Sub_RightArm_Fore = { 40, 0, 0 } }),
		k(1.0, 2.1, { Joint_CorePos = { 0, -1.25, 0.4 }, Joint_Core = { 5, -14, 3 }, Joint_Head = { -9, 11, 0 }, Sub_Head_Jaw = { -18, 0, 0 }, Joint_LeftArm = { 90, 0, 8 }, Sub_LeftArm_Fore = { 6, 0, 0 }, Joint_RightArm = { 4, 0, 36 }, Sub_RightArm_Fore = { 42, 0, 0 } }),
		-- (down on its haunches, the ball dropped right behind the hip)
		k(1.25, 3.3, { Joint_Core = { -20, -26, -6 }, Joint_Head = { 4, 16, 0 }, Sub_Head_Jaw = { -6, 0, 0 }, Joint_RightArm = { -26, 0, 24 }, Sub_RightArm_Fore = { 30, 0, 0 }, Joint_LeftArm = { 58, 0, -6 }, Sub_LeftArm_Fore = { 54, 0, 0 } }),
		-- UPPERCUT: up out of the squat, the ball driven up through them
		k(1.5, 0, { Joint_Core = { 13, 18, 4 }, Joint_Head = { 14, -6, 0 }, Sub_Head_Jaw = { -28, 0, 0 }, Joint_RightArm = { 165, 0, -10 }, Sub_RightArm_Fore = { 10, 0, 0 }, Joint_LeftArm = { 10, 0, -30 }, Sub_LeftArm_Fore = { 26, 0, 0 } }),
		-- the right foot up, right up...
		k(1.85, 0.4, { Joint_Core = { 8, 0, 8 }, Joint_Head = { -4, 0, -4 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_RightArm = { 70, 0, 40 }, Sub_RightArm_Fore = { 40, 0, 0 }, Joint_LeftArm = { 60, 0, -40 }, Sub_LeftArm_Fore = { 40, 0, 0 }, Sub_Legs_R = { 68, 0, 0 }, Knee_R = { -72, 0, 0 } }),
		-- ...STOMP
		k(2.15, 2.6, { Joint_Core = { -16, 0, -3 }, Joint_Head = { -6, 0, 0 }, Sub_Head_Jaw = { -28, 0, 0 }, Joint_RightArm = { 24, 0, 40 }, Sub_RightArm_Fore = { 14, 0, 0 }, Joint_LeftArm = { 24, 0, -40 }, Sub_LeftArm_Fore = { 14, 0, 0 } }),
		k(2.45, 1.2, { Joint_Core = { -7, 0, 0 }, Joint_Head = { -2, 0, 0 }, Joint_RightArm = { 18, 0, 20 }, Sub_RightArm_Fore = { 12, 0, 0 }, Joint_LeftArm = { 18, 0, -20 }, Sub_LeftArm_Fore = { 12, 0, 0 } }),
		{ T = 2.8 },
	},
}

-- SCRAP QUAKE: stomp left, stomp right, both fists into the floor.
Titan.ScrapQuake = {
	Duration = 2.8,
	Markers = { { 0.45, "Whoosh" }, { 0.7, "Hit" }, { 0.7, "Land" }, { 1.2, "Land" }, { 1.5, "Whoosh" }, { 1.85, "Land" } },
	Keys = {
		{ T = 0 },
		-- (leaning right over the leg it stands on)
		k(0.45, 0.4, { Joint_Core = { 7, 0, -9 }, Joint_Head = { -4, 0, 5 }, Joint_RightArm = { 44, 0, 44 }, Sub_RightArm_Fore = { 34, 0, 0 }, Joint_LeftArm = { 44, 0, -30 }, Sub_LeftArm_Fore = { 34, 0, 0 }, Sub_Legs_L = { 68, 0, 0 }, Knee_L = { -70, 0, 0 } }),
		k(0.7, 2.4, { Joint_Core = { -12, 10, 5 }, Joint_Head = { -4, -6, 0 }, Sub_Head_Jaw = { -20, 0, 0 }, Joint_RightArm = { 20, 0, 40 }, Sub_RightArm_Fore = { 10, 0, 0 }, Joint_LeftArm = { 20, 0, -40 }, Sub_LeftArm_Fore = { 10, 0, 0 } }),
		k(0.95, 0.4, { Joint_Core = { 7, 0, 9 }, Joint_Head = { -4, 0, -5 }, Joint_RightArm = { 44, 0, 30 }, Sub_RightArm_Fore = { 34, 0, 0 }, Joint_LeftArm = { 44, 0, -44 }, Sub_LeftArm_Fore = { 34, 0, 0 }, Sub_Legs_R = { 68, 0, 0 }, Knee_R = { -70, 0, 0 } }),
		k(1.2, 2.4, { Joint_Core = { -12, -10, -5 }, Joint_Head = { -4, 6, 0 }, Sub_Head_Jaw = { -20, 0, 0 }, Joint_RightArm = { 20, 0, 40 }, Sub_RightArm_Fore = { 10, 0, 0 }, Joint_LeftArm = { 20, 0, -40 }, Sub_LeftArm_Fore = { 10, 0, 0 } }),
		k(1.52, 0, { Joint_Core = { 16, 0, 0 }, Joint_Head = { -10, 0, 0 }, Sub_Head_Jaw = { -16, 0, 0 }, Joint_RightArm = { 174, 0, 10 }, Sub_RightArm_Fore = { 46, 0, 0 }, Joint_LeftArm = { 174, 0, -10 }, Sub_LeftArm_Fore = { 46, 0, 0 } }),
		k(1.85, 1.9 / 0.6, { Joint_CorePos = { 0, -1.9, -0.4 }, Joint_Core = { -38, 0, 0 }, Joint_Head = { 22, 0, 0 }, Sub_Head_Jaw = { -36, 0, 0 }, Joint_RightArm = { 72, 0, 8 }, Joint_LeftArm = { 72, 0, -8 } }),
		k(2.2, 1.7 / 0.6, { Joint_CorePos = { 0, -1.7, -0.35 }, Joint_Core = { -34, 0, 0 }, Joint_Head = { 16, 0, 0 }, Sub_Head_Jaw = { -10, 0, 0 }, Joint_RightArm = { 62, 0, 10 }, Sub_RightArm_Fore = { 10, 0, 0 }, Joint_LeftArm = { 62, 0, -10 }, Sub_LeftArm_Fore = { 10, 0, 0 } }),
		{ T = 2.8 },
	},
}

-- REACTOR RUSH (Overdrive): shoulder down, the charge (its legs run it there: the gait), a
-- backhand, the reactor bursts.
Titan.ReactorRush = {
	Duration = 3.2,
	Markers = { { 0.6, "StepL" }, { 1.0, "Hit" }, { 1.0, "StepR" }, { 1.25, "Whoosh" }, { 1.6, "Strike" }, { 2.3, "Land" } },
	Keys = {
		{ T = 0 },
		-- (it paws the floor and coils)
		k(0.3, 1.2, { Joint_Core = { 8, 10, 0 }, Joint_Head = { -6, -6, 0 }, Joint_RightArm = { 10, 0, 26 }, Sub_RightArm_Fore = { 40, 0, 0 }, Joint_LeftArm = { 40, 0, -20 }, Sub_LeftArm_Fore = { 50, 0, 0 } }),
		k(0.6, 2.4, { Joint_Core = { -26, -20, 0 }, Joint_Head = { 14, 10, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_RightArm = { -16, 0, 26 }, Sub_RightArm_Fore = { 50, 0, 0 }, Joint_LeftArm = { 62, 0, -16 }, Sub_LeftArm_Fore = { 82, 0, 0 } }),
		k(1.0, 1.7, { Joint_Core = { -30, -27, 0 }, Joint_Head = { 14, 14, 0 }, Sub_Head_Jaw = { -30, 0, 0 }, Joint_RightArm = { -10, 0, 34 }, Sub_RightArm_Fore = { 40, 0, 0 }, Joint_LeftArm = { 72, 0, -14 }, Sub_LeftArm_Fore = { 88, 0, 0 } }),
		k(1.27, 1.8, { Joint_Core = { -14, -32, -3 }, Joint_Head = { 0, 26, 0 }, Joint_RightArm = { 64, 0, 78 }, Sub_RightArm_Fore = { 46, 0, 0 }, Joint_LeftArm = { 40, 0, -20 }, Sub_LeftArm_Fore = { 44, 0, 0 } }),
		k(1.6, 1.9, { Joint_Core = { -10, 30, 5 }, Joint_Head = { -4, -15, 0 }, Sub_Head_Jaw = { -24, 0, 0 }, Joint_RightArm = { 80, 0, -70 }, Joint_LeftArm = { 0, 0, -38 }, Sub_LeftArm_Fore = { 20, 0, 0 } }),
		k(1.95, 2.8, { Joint_Core = { -24, 0, 0 }, Joint_Head = { -24, 0, 0 }, Joint_RightArm = { 40, 0, -8 }, Sub_RightArm_Fore = { 78, 0, 0 }, Joint_LeftArm = { 40, 0, 8 }, Sub_LeftArm_Fore = { 78, 0, 0 } }),
		k(2.3, 0.2, { Joint_Core = { 22, 0, 0 }, Joint_Head = { 26, 0, 0 }, Sub_Head_Jaw = { -36, 0, 0 }, Joint_RightArm = { 118, 0, 62 }, Sub_RightArm_Fore = { 12, 0, 0 }, Joint_LeftArm = { 118, 0, -62 }, Sub_LeftArm_Fore = { 12, 0, 0 } }),
		k(2.7, 0.8, { Joint_Core = { 14, 0, 0 }, Joint_Head = { 16, 0, 0 }, Sub_Head_Jaw = { -18, 0, 0 }, Joint_RightArm = { 100, 0, 52 }, Sub_RightArm_Fore = { 22, 0, 0 }, Joint_LeftArm = { 100, 0, -52 }, Sub_LeftArm_Fore = { 22, 0, 0 } }),
		{ T = 3.2 },
	},
}

------------------------------------------------------------------------------------------
-- BROKEN: its stagger bar is full. The left knee gives way and it drops onto it, propped on the
-- ball, reactor choking; it hangs there heaving (Loop) for as long as it is open, then drags
-- itself back up (Recover).
-- Measured off its rig: hips 5.9 up and 4.2 under the core's centre, thigh 3.1, a kneecap 1.2.
------------------------------------------------------------------------------------------
local function oneKnee(t: number, lean: number, changes)
	-- (that knee on the floor under the hip, the body leant `lean` degrees forward over it)
	local a = math.rad(lean)
	local key = {
		T = t,
		Joint_CorePos = { 0, 1.2 + 3.1 - 5.9 + 4.2 * (math.cos(a) - 1), -1.0 - 4.2 * math.sin(a) },
		Joint_Core = { -lean, 0, 0 },
		Sub_Legs_L = { lean, 0, 0 },
		Knee_L = { -88, 0, 0 },
	}
	for joint, v in changes do
		key[joint] = v
	end
	return key
end
local KNEEL_L = { Sub_Legs_L = { 0.3, 99 } } -- (the clip has that leg from then on: Gait keeps the other)
Titan.Broken = {
	Duration = 3.4, Curve = "Spline", Punched = true, Loop = 1.4, Legs = KNEEL_L,
	Markers = { { 0.62, "Land" } },
	Keys = {
		{ T = 0 },
		k(0.18, 0.6, { Joint_Core = { 14, 10, 6 }, Joint_Head = { 26, 12, 6 }, Sub_Head_Jaw = { -30, 0, 0 }, Joint_RightArm = { -14, 0, 44 }, Sub_RightArm_Fore = { 20, 0, 0 }, Joint_LeftArm = { -20, 0, -38 }, Sub_LeftArm_Fore = { 26, 0, 0 } }),
		k(0.4, 1.6, { Joint_Core = { -2, 4, 9 }, Joint_Head = { 0, 4, 4 }, Sub_Head_Jaw = { -20, 0, 0 }, Joint_RightArm = { 30, 0, 36 }, Sub_RightArm_Fore = { 12, 0, 0 }, Joint_LeftArm = { 8, 0, -26 }, Sub_LeftArm_Fore = { 14, 0, 0 }, Sub_Legs_L = { 10, 0, 0 }, Knee_L = { -50, 0, 0 } }),
		oneKnee(0.62, 20, { Ease = "In", Joint_Core = { -20, 0, 5 }, Joint_Head = { -26, 0, -4 }, Sub_Head_Jaw = { -12, 0, 0 }, Joint_RightArm = { 52, 0, 12 }, Joint_LeftArm = { 26, 0, -14 }, Sub_LeftArm_Fore = { 8, 0, 0 } }),
		oneKnee(0.85, 27, { Joint_Core = { -27, 0, 6 }, Joint_Head = { -34, 0, -6 }, Sub_Head_Jaw = { -22, 0, 0 }, Joint_RightArm = { 58, 0, 14 }, Sub_RightArm_Fore = { 10, 0, 0 }, Joint_LeftArm = { 34, 0, -10 }, Sub_LeftArm_Fore = { 4, 0, 0 } }),
		-- (heaving: this repeats while it is open)
		oneKnee(1.4, 23, { Joint_Core = { -23, 0, 4 }, Joint_Head = { -26, 4, -4 }, Sub_Head_Jaw = { -14, 0, 0 }, Joint_RightArm = { 54, 0, 14 }, Sub_RightArm_Fore = { 6, 0, 0 }, Joint_LeftArm = { 28, 0, -10 }, Sub_LeftArm_Fore = { 8, 0, 0 } }),
		oneKnee(1.9, 28, { Joint_Core = { -28, 0, 6 }, Joint_Head = { -34, -2, -6 }, Sub_Head_Jaw = { -24, 0, 0 }, Joint_RightArm = { 60, 0, 14 }, Sub_RightArm_Fore = { 12, 0, 0 }, Joint_LeftArm = { 36, 0, -8 }, Sub_LeftArm_Fore = { 4, 0, 0 } }),
		-- (a shudder as the reactor misfires)
		oneKnee(2.3, 24, { Joint_Core = { -24, 5, 1 }, Joint_Head = { -22, -10, 3 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_RightArm = { 55, 0, 14 }, Sub_RightArm_Fore = { 7, 0, 0 }, Joint_LeftArm = { 22, 0, -20 }, Sub_LeftArm_Fore = { 18, 0, 0 } }),
		oneKnee(2.48, 27, { Joint_Core = { -27, -4, 6 }, Joint_Head = { -32, 8, -6 }, Sub_Head_Jaw = { -26, 0, 0 }, Joint_RightArm = { 59, 0, 14 }, Sub_RightArm_Fore = { 11, 0, 0 }, Joint_LeftArm = { 36, 0, -6 }, Sub_LeftArm_Fore = { 4, 0, 0 } }),
		oneKnee(3.4, 23, { Joint_Core = { -23, 0, 4 }, Joint_Head = { -26, 4, -4 }, Sub_Head_Jaw = { -14, 0, 0 }, Joint_RightArm = { 54, 0, 14 }, Sub_RightArm_Fore = { 6, 0, 0 }, Joint_LeftArm = { 28, 0, -10 }, Sub_LeftArm_Fore = { 8, 0, 0 } }),
	},
}
Titan.Recover = {
	Duration = 1.15, Curve = "Spline", Punched = true, Legs = { Sub_Legs_L = { -1, 0.42 } },
	Markers = { { 0.62, "StepL" } },
	Keys = {
		oneKnee(0, 23, { Joint_Core = { -23, 0, 4 }, Joint_Head = { -26, 4, -4 }, Sub_Head_Jaw = { -14, 0, 0 }, Joint_RightArm = { 54, 0, 14 }, Sub_RightArm_Fore = { 6, 0, 0 }, Joint_LeftArm = { 28, 0, -10 }, Sub_LeftArm_Fore = { 8, 0, 0 } }),
		-- (it heaves on the ball and drags the knee up under it)
		k(0.32, 2.6, { Joint_CorePos = { 0, -1.5, -1.5 }, Joint_Core = { -30, -4, -4 }, Joint_Head = { 10, 4, 0 }, Sub_Head_Jaw = { -20, 0, 0 }, Joint_RightArm = { 66, 0, 8 }, Joint_LeftArm = { 30, 0, -24 }, Sub_LeftArm_Fore = { 30, 0, 0 }, Sub_Legs_L = { 40, 0, 0 }, Knee_L = { -84, 0, 0 } }),
		k(0.62, 1.8, { Joint_CorePos = { 0, -1.1, -0.5 }, Joint_Core = { -18, 0, 0 }, Joint_Head = { 8, 0, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_RightArm = { 34, 0, 16 }, Sub_RightArm_Fore = { 20, 0, 0 }, Joint_LeftArm = { 24, 0, -20 }, Sub_LeftArm_Fore = { 28, 0, 0 } }),
		k(0.9, 0.3, { Joint_Core = { 5, 0, 0 }, Joint_Head = { 6, 0, 0 }, Joint_RightArm = { 14, 0, 20 }, Sub_RightArm_Fore = { 18, 0, 0 }, Joint_LeftArm = { 16, 0, -20 }, Sub_LeftArm_Fore = { 22, 0, 0 } }),
		{ T = 1.15 },
	},
}

------------------------------------------------------------------------------------------
-- DEATH: rocked back on its heels, the reactor fails; it sags, both knees slam down, it hangs
-- there a moment with the arms dead, then goes over like a felled chimney and stays down (Hold).
------------------------------------------------------------------------------------------
-- (both kneecaps on the floor 2 studs ahead of its feet, tipped `lean` degrees over them; `lift`:
-- its chest is thicker than its thighs, so lying flat it rides that much up off the knees)
local function toppled(t: number, lean: number, lift: number, changes)
	local a = math.rad(lean)
	local key = {
		T = t,
		Joint_CorePos = { 0, 1.2 + (3.1 + 4.2) * math.cos(a) + lift - 10.1, -2 - (3.1 + 4.2) * math.sin(a) },
		Joint_Core = { -lean, 0, 0 },
		Knee_L = { -90 + lean, 0, 0 },
		Knee_R = { -90 + lean, 0, 0 },
	}
	for joint, v in changes do
		key[joint] = v
	end
	return key
end
Titan.Death = {
	Duration = 2.75, Curve = "Spline", Punched = true, Hold = true,
	Legs = { Sub_Legs_L = { 0.8, 99 }, Sub_Legs_R = { 0.8, 99 } },
	Markers = { { 1.1, "Land" }, { 2.2, "Land" } },
	Keys = {
		{ T = 0 },
		k(0.22, 0.4, { Joint_CorePos = { 0, -0.2, 0.7 }, Joint_Core = { 16, -6, 5 }, Joint_Head = { 32, 10, 0 }, Sub_Head_Jaw = { -40, 0, 0 }, Joint_RightArm = { 40, 0, 62 }, Sub_RightArm_Fore = { 30, 0, 0 }, Joint_LeftArm = { 40, 0, -62 }, Sub_LeftArm_Fore = { 30, 0, 0 } }),
		k(0.55, 1.6, { Joint_CorePos = { 0, -1.0, 0.1 }, Joint_Core = { -8, 8, -7 }, Joint_Head = { -10, -8, 4 }, Sub_Head_Jaw = { -14, 0, 0 }, Joint_RightArm = { 24, 0, 24 }, Sub_RightArm_Fore = { 14, 0, 0 }, Joint_LeftArm = { 12, 0, -28 }, Sub_LeftArm_Fore = { 14, 0, 0 } }),
		k(0.85, 2.6, { Joint_CorePos = { 0, -1.35, -0.8 }, Joint_Core = { -2, 2, 3 }, Joint_Head = { -16, 0, 0 }, Sub_Head_Jaw = { -20, 0, 0 }, Joint_RightArm = { 16, 0, 16 }, Joint_LeftArm = { 16, 0, -16 }, Sub_Legs_L = { 12, 0, 0 }, Knee_L = { -62, 0, 0 }, Sub_Legs_R = { 12, 0, 0 }, Knee_R = { -62, 0, 0 } }),
		toppled(1.1, 0, 0, { Ease = "In", Joint_Head = { -30, 0, 0 }, Sub_Head_Jaw = { -30, 0, 0 }, Joint_RightArm = { 14, 0, 10 }, Joint_LeftArm = { 14, 0, -10 } }),
		toppled(1.32, 6, 0, { Joint_Head = { -22, 0, 3 }, Sub_Head_Jaw = { -12, 0, 0 }, Joint_RightArm = { 2, 0, 14 }, Sub_RightArm_Fore = { 10, 0, 0 }, Joint_LeftArm = { 2, 0, -14 }, Sub_LeftArm_Fore = { 10, 0, 0 } }),
		toppled(1.62, 11, 0, { Joint_Head = { -34, 0, 5 }, Sub_Head_Jaw = { -20, 0, 0 }, Joint_RightArm = { 10, 0, 12 }, Joint_LeftArm = { 10, 0, -12 } }),
		toppled(1.98, 40, 0.1, { Joint_Head = { -20, 0, 4 }, Sub_Head_Jaw = { -16, 0, 0 }, Joint_RightArm = { 26, 0, 34 }, Joint_LeftArm = { 26, 0, -34 } }),
		toppled(2.2, 82, 2.05, { Ease = "In", Joint_Head = { 14, 0, 8 }, Sub_Head_Jaw = { -34, 0, 0 }, Joint_RightArm = { 78, 0, 74 }, Joint_LeftArm = { 78, 0, -74 } }),
		toppled(2.36, 79, 2.3, { Joint_Head = { 6, 0, 10 }, Sub_Head_Jaw = { -18, 0, 0 }, Joint_RightArm = { 72, 0, 72 }, Joint_LeftArm = { 72, 0, -72 } }),
		toppled(2.55, 81, 2.05, { Joint_Head = { 10, 0, 12 }, Sub_Head_Jaw = { -26, 0, 0 }, Joint_RightArm = { 76, 0, 76 }, Joint_LeftArm = { 76, 0, -76 } }),
		toppled(2.75, 81, 2.05, { Joint_Head = { 10, 0, 12 }, Sub_Head_Jaw = { -28, 0, 0 }, Joint_RightArm = { 76, 0, 76 }, Joint_LeftArm = { 76, 0, -76 } }),
	},
}

------------------------------------------------------------------------------------------
-- GETTING UP after it has been floored: twice as long as anything else takes, the arms doing half
-- the work. (Keys how it is turned and how far up it is, Rise 0..1; the animator brings the body
-- up over its own feet.)
------------------------------------------------------------------------------------------
local FRONT = {
	{ T = 0, Rise = { 0, 0, 0 }, Joint_Core = { -86, 0, 0 }, Joint_Head = { 20, 0, 0 }, Joint_RightArm = { 160, 0, 24 }, Joint_LeftArm = { 162, 0, -24 } },
	-- (the first shove doesn't make it; its arms reach out ahead of it along the floor and come in
	-- under it as its shoulders rise: they are longer than its chest is deep)
	{ T = 0.45, Rise = { 0.1, 0, 0 }, Joint_Core = { -70, 4, 0 }, Joint_Head = { 26, 0, 0 }, Sub_Head_Jaw = { -16, 0, 0 }, Joint_RightArm = { 129, 0, 16 }, Joint_LeftArm = { 133, 0, -20 } },
	{ T = 0.75, Rise = { 0.06, 0, 0 }, Joint_Core = { -76, 0, 2 }, Joint_Head = { 6, 0, 0 }, Sub_Head_Jaw = { -6, 0, 0 }, Joint_RightArm = { 142, 0, 20 }, Joint_LeftArm = { 145, 0, -22 } },
	{ T = 1.3, Rise = { 0.45, 0, 0 }, Joint_Core = { -44, -4, 0 }, Joint_Head = { 20, 0, 0 }, Sub_Head_Jaw = { -22, 0, 0 }, Joint_RightArm = { 74, 0, 10 }, Joint_LeftArm = { 78, 0, -12 } },
	{ T = 1.8, Rise = { 0.84, 0, 0 }, Joint_Core = { -18, 0, 0 }, Joint_Head = { 8, 0, 0 }, Joint_RightArm = { 28, 0, 14 }, Sub_RightArm_Fore = { 14, 0, 0 }, Joint_LeftArm = { 28, 0, -14 }, Sub_LeftArm_Fore = { 14, 0, 0 } },
	{ T = 2.15, Rise = { 1, 0, 0 }, Joint_Core = { 4, 0, 0 }, Joint_Head = { 2, 0, 0 }, Joint_RightArm = { 10, 0, 14 }, Joint_LeftArm = { 14, 0, -14 } },
	{ T = 2.4, Rise = { 1, 0, 0 } },
}
local function rising(side: number, duration: number, markers, keys)
	return { Duration = duration, Curve = "Spline", Punched = true, GetUp = { Side = side, Low = 3 }, Markers = markers, Keys = keys }
end
local function offSide(turn: number)
	local keys = { { T = 0, Rise = { 0, 0, 0 }, Joint_Core = { -86, turn, 0 }, Joint_Head = { 14, 0, 0 }, Joint_RightArm = { 150, 0, 20 }, Joint_LeftArm = { 150, 0, -20 } } }
	for i = 2, #FRONT do
		local key = table.clone(FRONT[i])
		key.T += 0.3
		table.insert(keys, key)
	end
	return keys
end
Titan.GetUp_Front = rising(-1, 2.4, { { 1.5, "StepL" }, { 2.0, "StepR" } }, FRONT)
Titan.GetUp_SideL = rising(-1, 2.7, { { 0.4, "Land" }, { 1.8, "StepL" }, { 2.3, "StepR" } }, offSide(-80))
Titan.GetUp_SideR = rising(-1, 2.7, { { 0.4, "Land" }, { 1.8, "StepL" }, { 2.3, "StepR" } }, offSide(80))
Titan.GetUp_Back = rising(1, 2.4, { { 1.5, "StepL" }, { 1.95, "StepR" } }, {
	{ T = 0, Rise = { 0, 0, 0 }, Joint_Core = { 86, 0, 0 }, Joint_Head = { -10, 0, 0 }, Joint_RightArm = { 0, 0, 50 }, Joint_LeftArm = { 0, 0, -50 } },
	-- (it rocks itself up onto its arms)
	{ T = 0.4, Rise = { 0.03, 0, 0 }, Joint_Core = { 62, 0, 0 }, Joint_Head = { -24, 0, 0 }, Sub_Head_Jaw = { -14, 0, 0 }, Joint_RightArm = { 40, 0, 40 }, Sub_RightArm_Fore = { 20, 0, 0 }, Joint_LeftArm = { 40, 0, -40 }, Sub_LeftArm_Fore = { 20, 0, 0 } },
	{ T = 0.62, Rise = { 0.02, 0, 0 }, Joint_Core = { 72, 0, 0 }, Joint_Head = { -8, 0, 0 }, Joint_RightArm = { 10, 0, 44 }, Joint_LeftArm = { 10, 0, -44 } },
	{ T = 1.1, Rise = { 0.16, 0, 0 }, Joint_Core = { 14, 0, 0 }, Joint_Head = { -14, 0, 0 }, Sub_Head_Jaw = { -20, 0, 0 }, Joint_RightArm = { -46, 0, 22 }, Joint_LeftArm = { -46, 0, -22 } },
	{ T = 1.5, Rise = { 0.5, 0, 0 }, Joint_Core = { -30, 0, 0 }, Joint_Head = { 10, 0, 0 }, Sub_Head_Jaw = { -10, 0, 0 }, Joint_RightArm = { 50, 0, 20 }, Joint_LeftArm = { 50, 0, -20 } },
	{ T = 1.9, Rise = { 0.9, 0, 0 }, Joint_Core = { -14, 0, 0 }, Joint_Head = { 6, 0, 0 }, Joint_RightArm = { 26, 0, 16 }, Sub_RightArm_Fore = { 16, 0, 0 }, Joint_LeftArm = { 26, 0, -16 }, Sub_LeftArm_Fore = { 16, 0, 0 } },
	{ T = 2.18, Rise = { 1, 0, 0 }, Joint_Core = { 4, 0, 0 } },
	{ T = 2.4, Rise = { 1, 0, 0 } },
})
Titan.GetUp_Feet = { Duration = 1.0, Curve = "Spline", Punched = true, Markers = { { 0.4, "StepR" } }, Keys = {
	k(0, 2.4, { Joint_Core = { 10, 0, 7 }, Joint_Head = { -8, 0, 0 }, Joint_RightArm = { 34, 0, 44 }, Joint_LeftArm = { 34, 0, -44 } }),
	k(0.4, 1.4, { Joint_Core = { -8, 0, -4 }, Joint_RightArm = { 16, 0, 26 }, Joint_LeftArm = { 16, 0, -26 } }),
	{ T = 1.0 },
} }

------------------------------------------------------------------------------------------
-- HOW IT TAKES A HIT (NightmareAnimator:React, laid on top of whatever it is doing, its feet
-- staying planted). It is far too heavy to be knocked about: a light blow rings the plate it
-- landed on and jars the head; it takes a big one to move the mass, and then all of it moves.
------------------------------------------------------------------------------------------
local function rattle(duration: number, keys)
	return { Duration = duration, Curve = "Spline", Keys = keys }
end
Titan.Reactions = {
	Jab = rattle(0.42, {
		{ T = 0 },
		{ T = 0.05, Ease = "Out", Joint_Core = { 2, 0, 0 }, Joint_Head = { 8, 4, 0 }, Sub_Head_Jaw = { -9, 0, 0 } },
		{ T = 0.13, Joint_Core = { -1, 0, 0 }, Joint_Head = { -3, -2, 0 }, Sub_Head_Jaw = { 0, 0, 0 } },
		{ T = 0.22, Joint_Head = { 2, 1, 0 }, Sub_Head_Jaw = { -3, 0, 0 } },
		{ T = 0.42 },
	}),
	Cross = rattle(0.6, {
		{ T = 0 },
		{ T = 0.07, Ease = "Out", Joint_CorePos = { 0, -0.05, 0.2 }, Joint_Core = { 5, -5, 0 }, Joint_Head = { 14, -10, 0 }, Sub_Head_Jaw = { -16, 0, 0 }, Joint_RightArm = { -8, 0, 5 }, Joint_LeftArm = { -8, 0, -5 } },
		{ T = 0.2, Joint_CorePos = { 0, -0.12, 0.1 }, Joint_Core = { -2, 2, 0 }, Joint_Head = { -5, 4, 0 }, Joint_RightArm = { 9, 0, 0 }, Joint_LeftArm = { 6, 0, 0 } },
		{ T = 0.34, Joint_Core = { 1, 0, 0 }, Joint_Head = { 2, -2, 0 }, Sub_Head_Jaw = { -4, 0, 0 }, Joint_RightArm = { -3, 0, 0 } },
		{ T = 0.6 },
	}),
	-- (whipped round by the head, the ball swinging out the other way behind it)
	HookL = rattle(0.75, {
		{ T = 0 },
		{ T = 0.08, Ease = "Out", Joint_CorePos = { -0.2, -0.08, 0 }, Joint_Core = { 2, 9, 5 }, Joint_Head = { 2, 24, 10 }, Sub_Head_Jaw = { -18, 0, 0 }, Joint_RightArm = { -6, 0, -10 }, Joint_LeftArm = { -8, 0, -6 } },
		{ T = 0.28, Joint_CorePos = { -0.12, -0.12, 0 }, Joint_Core = { -1, 2, 2 }, Joint_Head = { -3, -6, 0 }, Sub_Head_Jaw = { -3, 0, 0 }, Joint_RightArm = { 8, 0, 9 }, Joint_LeftArm = { 5, 0, 4 } },
		{ T = 0.46, Joint_Core = { 0, -1, 0 }, Joint_Head = { 0, 2, 0 }, Sub_Head_Jaw = { -5, 0, 0 }, Joint_RightArm = { -3, 0, -3 } },
		{ T = 0.75 },
	}),
	HookR = rattle(0.75, {
		{ T = 0 },
		{ T = 0.08, Ease = "Out", Joint_CorePos = { 0.2, -0.08, 0 }, Joint_Core = { 2, -9, -5 }, Joint_Head = { 2, -24, -10 }, Sub_Head_Jaw = { -18, 0, 0 }, Joint_RightArm = { -8, 0, 8 }, Joint_LeftArm = { -6, 0, 10 } },
		{ T = 0.28, Joint_CorePos = { 0.12, -0.12, 0 }, Joint_Core = { -1, -2, -2 }, Joint_Head = { -3, 6, 0 }, Sub_Head_Jaw = { -3, 0, 0 }, Joint_RightArm = { 8, 0, -8 }, Joint_LeftArm = { 6, 0, -8 } },
		{ T = 0.46, Joint_Core = { 0, 1, 0 }, Joint_Head = { 0, -2, 0 }, Sub_Head_Jaw = { -5, 0, 0 }, Joint_RightArm = { -3, 0, 3 } },
		{ T = 0.75 },
	}),
	Upper = rattle(0.8, {
		{ T = 0 },
		{ T = 0.08, Ease = "Out", Joint_CorePos = { 0, 0.05, 0.12 }, Joint_Core = { 8, 0, 0 }, Joint_Head = { 30, 0, 0 }, Sub_Head_Jaw = { 6, 0, 0 }, Joint_RightArm = { -12, 0, 8 }, Joint_LeftArm = { -12, 0, -8 } },
		{ T = 0.3, Joint_CorePos = { 0, -0.2, 0.05 }, Joint_Core = { -3, 0, 0 }, Joint_Head = { -8, 0, 0 }, Sub_Head_Jaw = { -24, 0, 0 }, Joint_RightArm = { 10, 0, 0 }, Joint_LeftArm = { 8, 0, 0 } },
		{ T = 0.5, Joint_Core = { 1, 0, 0 }, Joint_Head = { 3, 0, 0 }, Sub_Head_Jaw = { -4, 0, 0 } },
		{ T = 0.8 },
	}),
	-- (into the reactor: it folds down round it)
	Body = rattle(0.9, {
		{ T = 0 },
		{ T = 0.1, Ease = "Out", Joint_CorePos = { 0, -0.45, 0.3 }, Joint_Core = { -14, 0, 0 }, Joint_Head = { -12, 0, 0 }, Sub_Head_Jaw = { -26, 0, 0 }, Joint_RightArm = { 14, 0, -6 }, Sub_RightArm_Fore = { 22, 0, 0 }, Joint_LeftArm = { 14, 0, 6 }, Sub_LeftArm_Fore = { 22, 0, 0 } },
		{ T = 0.42, Joint_CorePos = { 0, -0.55, 0.12 }, Joint_Core = { -10, 0, 0 }, Joint_Head = { -4, 0, 0 }, Sub_Head_Jaw = { -10, 0, 0 }, Joint_RightArm = { 8, 0, -4 }, Sub_RightArm_Fore = { 14, 0, 0 }, Joint_LeftArm = { 8, 0, 4 }, Sub_LeftArm_Fore = { 14, 0, 0 } },
		{ T = 0.9 },
	}),
	-- (the knee under it buckles and it lurches down that side)
	Leg = rattle(0.95, {
		{ T = 0 },
		{ T = 0.1, Ease = "Out", Joint_CorePos = { -0.35, -0.8, 0 }, Joint_Core = { -5, 4, 9 }, Joint_Head = { 4, -4, -7 }, Sub_Head_Jaw = { -12, 0, 0 }, Joint_RightArm = { 10, 0, 22 }, Joint_LeftArm = { 6, 0, -12 } },
		{ T = 0.38, Joint_CorePos = { -0.2, -0.5, 0 }, Joint_Core = { -3, 2, 4 }, Joint_Head = { 1, -1, -3 }, Joint_RightArm = { 4, 0, 6 }, Joint_LeftArm = { 2, 0, -14 } },
		{ T = 0.62, Joint_CorePos = { 0.08, -0.15, 0 }, Joint_Core = { 0, 0, -2 }, Joint_LeftArm = { 0, 0, 4 } },
		{ T = 0.95 },
	}),
	-- (enough to move the whole mass: thrown back on its heels, then sagging into its knees)
	Heavy = rattle(1.15, {
		{ T = 0 },
		{ T = 0.11, Ease = "Out", Joint_CorePos = { 0, -0.15, 0.7 }, Joint_Core = { 15, -5, 4 }, Joint_Head = { 26, 8, 0 }, Sub_Head_Jaw = { -36, 0, 0 }, Joint_RightArm = { -16, 0, 26 }, Sub_RightArm_Fore = { 12, 0, 0 }, Joint_LeftArm = { -16, 0, -26 }, Sub_LeftArm_Fore = { 12, 0, 0 } },
		{ T = 0.45, Joint_CorePos = { 0, -1.0, 0.35 }, Joint_Core = { -13, 4, -3 }, Joint_Head = { -14, -4, 0 }, Sub_Head_Jaw = { -8, 0, 0 }, Joint_RightArm = { 22, 0, 6 }, Joint_LeftArm = { 18, 0, -6 } },
		{ T = 0.78, Joint_CorePos = { 0, -0.4, 0.1 }, Joint_Core = { -3, 0, 1 }, Joint_Head = { 3, 0, 0 }, Sub_Head_Jaw = { -5, 0, 0 }, Joint_RightArm = { -6, 0, 0 }, Joint_LeftArm = { -4, 0, 0 } },
		{ T = 1.15 },
	}),
}

return Titan
