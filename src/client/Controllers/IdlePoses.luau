--[[
	IdlePoses  (ModuleScript, client)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/IdlePoses

	WHAT A NIGHTMARE DOES WHILE IT STANDS ABOUT: one habit for every part in the game, so a body
	with a Titan Hammer doesn't idle like one on Jelly Legs. A body only ever does the habits of
	the parts it is made of (NightmareAnimator picks one every few seconds, never the same twice
	running).

	Same format as NightmarePoses (which lists these as Common "Idle_<PartId>", so the exporter
	turns them into animations with the rest), with two rules of their own:
	  * they are laid ON TOP of the breathing, so each starts and ends on nothing (0, 0, 0);
	  * no legs: the feet stay planted (Gait) and the knees follow what the body does.
	Arms are keyed for the right arm; on the left one they are mirrored.
	+X: arms forward/up, forearm folds up, head lifts, body leans back, jaw SHUTS (-X opens it).
	+Y: turns left. +Z: leans left; right arm out, right wing up. Tails: -X lifts.
]]

local function habit(duration: number, keys)
	table.insert(keys, 1, { T = 0 })
	table.insert(keys, { T = duration })
	return { Duration = duration, Curve = "Spline", Markers = {}, Keys = keys }
end

return {
	-------------------------------------------------------------------------------- HEADS
	-- the crack bothers it: the head lolls over, the loose jaw chatters, and it knocks itself straight
	CrackedSkull = habit(2.6, {
		{ T = 0.5, Joint_Head = { -4, 6, 26 }, Joint_Core = { 0, 0, 3 } },
		{ T = 0.75, Joint_Head = { -5, 6, 28 }, Joint_Core = { 0, 0, 3 }, Sub_Head_Jaw = { -20, 0, 0 } },
		{ T = 0.85, Joint_Head = { -4, 6, 27 }, Joint_Core = { 0, 0, 3 }, Sub_Head_Jaw = { 0, 0, 0 } },
		{ T = 0.97, Joint_Head = { -5, 6, 28 }, Joint_Core = { 0, 0, 3 }, Sub_Head_Jaw = { -18, 0, 0 } },
		{ T = 1.07, Joint_Head = { -4, 6, 27 }, Joint_Core = { 0, 0, 3 }, Sub_Head_Jaw = { 0, 0, 0 } },
		{ T = 1.19, Joint_Head = { -5, 6, 28 }, Joint_Core = { 0, 0, 3 }, Sub_Head_Jaw = { -14, 0, 0 } },
		{ T = 1.5, Joint_Head = { -6, 8, 30 }, Joint_Core = { 0, 0, 4 } },
		{ T = 1.62, Ease = "Snap", Joint_Head = { 2, -4, -12 }, Joint_Core = { 0, 0, -2 }, Sub_Head_Jaw = { -10, 0, 0 } },
		{ T = 1.85, Joint_Head = { 0, 2, 5 } },
		{ T = 2.1, Joint_Head = { 0, 0, -2 } },
	}),
	-- it bites at its own sparks: two snaps after something only it can see, then shakes it off
	ElectricJaw = habit(2.4, {
		{ T = 0.35, Joint_Head = { 14, 22, 0 }, Joint_Core = { 0, 5, 0 } },
		{ T = 0.6, Joint_Head = { 18, 26, 6 }, Joint_Core = { 1, 6, 0 }, Sub_Head_Jaw = { -30, 0, 0 } },
		{ T = 0.7, Ease = "Snap", Stop = true, Joint_Head = { 6, 30, 8 }, Joint_Core = { -3, 7, 0 }, Sub_Head_Jaw = { 2, 0, 0 } },
		{ T = 1.0, Joint_Head = { 10, -14, -4 }, Joint_Core = { 0, -4, 0 }, Sub_Head_Jaw = { -26, 0, 0 } },
		{ T = 1.1, Ease = "Snap", Stop = true, Joint_Head = { -2, -24, -8 }, Joint_Core = { -3, -6, 0 }, Sub_Head_Jaw = { 2, 0, 0 } },
		{ T = 1.45, Joint_Head = { -8, -10, 0 }, Joint_Core = { 0, -2, 0 } },
		{ T = 1.56, Joint_Head = { -6, 10, 6 } },
		{ T = 1.67, Joint_Head = { -5, -9, -6 } },
		{ T = 1.78, Joint_Head = { -3, 7, 4 } },
		{ T = 1.92, Joint_Head = { -1, -3, -2 } },
	}),
	-- horns down, a slow threat at nobody, and a toss of the head
	FrostHorns = habit(2.7, {
		{ T = 0.7, Joint_CorePos = { 0, -0.12, 0 }, Joint_Core = { -8, 0, 0 }, Joint_Head = { -26, 0, 0 } },
		{ T = 1.0, Joint_CorePos = { 0, -0.14, 0 }, Joint_Core = { -9, 3, 0 }, Joint_Head = { -30, 10, 5 } },
		{ T = 1.3, Joint_CorePos = { 0, -0.14, 0 }, Joint_Core = { -9, -3, 0 }, Joint_Head = { -30, -10, -5 } },
		{ T = 1.52, Ease = "Snap", Joint_CorePos = { 0, 0.04, 0 }, Joint_Core = { 6, 0, 0 }, Joint_Head = { 26, 8, 8 } },
		{ T = 1.8, Joint_Core = { 3, 0, 0 }, Joint_Head = { 16, 2, 0 } },
		{ T = 2.2, Joint_Head = { -4, 0, 0 } },
	}),
	-- it scans: across, stop, back in steps, and the nod of something filed away
	ScrapVisor = habit(3.4, {
		{ T = 0.35, Joint_Head = { 4, 34, 0 } },
		{ T = 0.7, Joint_Head = { 4, 36, 0 }, Joint_Core = { 0, 3, 0 } },
		{ T = 0.86, Joint_Head = { 4, 16, 0 }, Joint_Core = { 0, 3, 0 } },
		{ T = 1.15, Joint_Head = { 4, 15, 0 }, Joint_Core = { 0, 2, 0 } },
		{ T = 1.31, Joint_Head = { 3, -6, 0 } },
		{ T = 1.6, Joint_Head = { 3, -7, 0 } },
		{ T = 1.76, Joint_Head = { 2, -32, 0 }, Joint_Core = { 0, -3, 0 } },
		{ T = 2.3, Joint_Head = { 2, -34, 0 }, Joint_Core = { 0, -3, 0 } },
		{ T = 2.6, Joint_Head = { 0, 0, 0 } },
		{ T = 2.78, Joint_Head = { -12, 0, 0 } },
		{ T = 2.96, Joint_Head = { 3, 0, 0 } },
	}),
	-- a dragon's yawn: the neck goes up, the jaws open all the way, and it huffs out
	DragonSkull = habit(3.2, {
		{ T = 0.7, Joint_Core = { 5, 0, 0 }, Joint_Head = { 18, 0, 0 }, Sub_Head_Jaw = { -8, 0, 0 } },
		{ T = 1.2, Joint_CorePos = { 0, 0.06, 0 }, Joint_Core = { 8, 0, 0 }, Joint_Head = { 32, 0, 6 }, Sub_Head_Jaw = { -38, 0, 0 } },
		{ T = 1.7, Joint_CorePos = { 0, 0.06, 0 }, Joint_Core = { 8, 0, 0 }, Joint_Head = { 34, 0, -5 }, Sub_Head_Jaw = { -42, 0, 0 } },
		{ T = 1.95, Ease = "Snap", Joint_CorePos = { 0, -0.08, 0 }, Joint_Core = { -5, 0, 0 }, Joint_Head = { -14, 0, 0 }, Sub_Head_Jaw = { 2, 0, 0 } },
		{ T = 2.25, Joint_CorePos = { 0, -0.05, 0 }, Joint_Core = { -3, 0, 0 }, Joint_Head = { -10, 0, 0 }, Sub_Head_Jaw = { -7, 0, 0 } },
		{ T = 2.7, Joint_Head = { -2, 0, 0 } },
	}),

	--------------------------------------------------------------------------------- ARMS
	-- it holds the claw up, turns it over and gives the rust two flicks
	RustyClaw = habit(2.8, {
		{ T = 0.55, Joint_RightArm = { 48, 0, 10 }, Sub_RightArm_Fore = { 58, 0, 0 }, Joint_Head = { -12, -18, 0 }, Joint_Core = { 0, -4, 0 } },
		{ T = 1.0, Joint_RightArm = { 52, 34, 12 }, Sub_RightArm_Fore = { 64, 0, 0 }, Joint_Head = { -14, -22, -6 }, Joint_Core = { 0, -5, 0 } },
		{ T = 1.4, Joint_RightArm = { 52, -26, 8 }, Sub_RightArm_Fore = { 62, 0, 0 }, Joint_Head = { -12, -18, 6 }, Joint_Core = { 0, -4, 0 } },
		{ T = 1.6, Joint_RightArm = { 40, 0, 14 }, Sub_RightArm_Fore = { 84, 0, 0 }, Joint_Head = { -6, -14, 0 }, Joint_Core = { 0, -4, 0 } },
		{ T = 1.7, Ease = "Snap", Joint_RightArm = { 38, 0, 18 }, Sub_RightArm_Fore = { 26, 0, 0 }, Joint_Head = { -8, -14, 0 }, Joint_Core = { 0, -3, 0 } },
		{ T = 1.88, Joint_RightArm = { 40, 0, 14 }, Sub_RightArm_Fore = { 76, 0, 0 }, Joint_Head = { -6, -12, 0 }, Joint_Core = { 0, -3, 0 } },
		{ T = 1.98, Ease = "Snap", Joint_RightArm = { 34, 0, 18 }, Sub_RightArm_Fore = { 20, 0, 0 }, Joint_Head = { -8, -10, 0 }, Joint_Core = { 0, -2, 0 } },
		{ T = 2.4, Joint_RightArm = { 8, 0, 4 }, Sub_RightArm_Fore = { 8, 0, 0 } },
	}),
	-- the tentacle has its own ideas: it creeps up at the head, the head leans off, and it is slapped down
	ShadowTentacle = habit(3.4, {
		{ T = 0.7, Joint_RightArm = { 40, 0, 22 }, Sub_RightArm_Fore = { 30, 0, 0 } },
		{ T = 1.3, Joint_RightArm = { 78, 12, 26 }, Sub_RightArm_Fore = { 66, 0, 0 }, Joint_Head = { 0, -20, 0 } },
		{ T = 1.7, Joint_RightArm = { 88, 20, 20 }, Sub_RightArm_Fore = { 88, 0, 0 }, Joint_Head = { 6, -30, 18 }, Joint_Core = { 2, 0, 7 } },
		{ T = 2.1, Joint_RightArm = { 92, 24, 18 }, Sub_RightArm_Fore = { 94, 0, 0 }, Joint_Head = { 8, -34, 24 }, Joint_Core = { 3, 0, 9 } },
		{ T = 2.28, Ease = "Snap", Joint_RightArm = { 10, 0, 6 }, Sub_RightArm_Fore = { 6, 0, 0 }, Joint_Head = { -14, -20, -4 }, Joint_Core = { -5, -4, -3 } },
		{ T = 2.6, Joint_RightArm = { -8, 0, 12 }, Sub_RightArm_Fore = { 16, 0, 0 }, Joint_Head = { -8, -14, 0 }, Joint_Core = { -2, -2, 0 } },
		{ T = 3.0, Joint_RightArm = { 5, 0, 3 }, Joint_Head = { 0, -4, 0 } },
	}),
	-- the claws want using: out to the side, spread, clenched, and the wrist rolled
	DemonicClaws = habit(2.7, {
		{ T = 0.5, Joint_RightArm = { 26, 0, 34 }, Sub_RightArm_Fore = { 70, 0, 0 }, Joint_Head = { -6, -16, 0 }, Joint_Core = { 0, -3, -2 } },
		{ T = 0.8, Joint_RightArm = { 30, 0, 38 }, Sub_RightArm_Fore = { 96, 0, 0 }, Joint_Head = { -8, -18, 0 }, Joint_Core = { 0, -4, -2 } },
		{ T = 1.15, Joint_RightArm = { 28, 40, 40 }, Sub_RightArm_Fore = { 78, 0, 0 }, Joint_Head = { -8, -18, -5 }, Joint_Core = { 0, -4, -2 } },
		{ T = 1.5, Joint_RightArm = { 28, -30, 38 }, Sub_RightArm_Fore = { 90, 0, 0 }, Joint_Head = { -8, -18, 5 }, Joint_Core = { 0, -4, -2 } },
		{ T = 1.75, Joint_RightArm = { 34, 0, 36 }, Sub_RightArm_Fore = { 104, 0, 0 }, Joint_Head = { -10, -14, 0 }, Joint_Core = { -2, -3, 0 }, Sub_Head_Jaw = { -14, 0, 0 } },
		{ T = 1.9, Ease = "Snap", Joint_RightArm = { 44, 0, 16 }, Sub_RightArm_Fore = { 24, 0, 0 }, Joint_Head = { -4, -8, 0 }, Joint_Core = { -4, 4, 0 }, Sub_Head_Jaw = { -4, 0, 0 } },
		{ T = 2.3, Joint_RightArm = { 10, 0, 6 }, Sub_RightArm_Fore = { 12, 0, 0 } },
	}),
	-- something metal, over there: the arm lifts by itself and drags the body after it, till it hauls it back
	MagneticClaw = habit(2.9, {
		{ T = 0.4, Joint_RightArm = { 24, 0, 26 }, Sub_RightArm_Fore = { 8, 0, 0 }, Joint_Head = { 0, -20, 0 } },
		{ T = 0.75, Joint_RightArm = { 30, 0, 58 }, Joint_Head = { 0, -30, 0 }, Joint_Core = { 0, -4, -5 }, Joint_CorePos = { 0.12, 0, 0 } },
		{ T = 0.9, Joint_RightArm = { 26, 0, 54 }, Joint_Head = { 0, -30, 0 }, Joint_Core = { 0, -4, -4 }, Joint_CorePos = { 0.1, 0, 0 } },
		{ T = 1.05, Joint_RightArm = { 34, 0, 68 }, Joint_Head = { 0, -34, 0 }, Joint_Core = { 0, -6, -8 }, Joint_CorePos = { 0.22, -0.03, 0 } },
		{ T = 1.2, Joint_RightArm = { 30, 0, 64 }, Joint_Head = { 0, -34, 0 }, Joint_Core = { 0, -6, -7 }, Joint_CorePos = { 0.2, -0.03, 0 } },
		{ T = 1.4, Joint_RightArm = { 36, 0, 74 }, Joint_Head = { 2, -36, 4 }, Joint_Core = { 0, -7, -10 }, Joint_CorePos = { 0.28, -0.05, 0 } },
		{ T = 1.65, Ease = "Snap", Joint_RightArm = { 34, 0, -8 }, Sub_RightArm_Fore = { 80, 0, 0 }, Joint_Head = { -10, -10, 0 }, Joint_Core = { 0, 6, 6 }, Joint_CorePos = { -0.1, -0.04, 0 } },
		{ T = 2.0, Joint_RightArm = { 30, 0, -4 }, Sub_RightArm_Fore = { 66, 0, 0 }, Joint_Head = { -12, -14, 0 }, Joint_Core = { 0, 3, 2 } },
		{ T = 2.5, Joint_RightArm = { 6, 0, 0 }, Sub_RightArm_Fore = { 10, 0, 0 } },
	}),
	-- it is HEAVY: the shoulder rolls under it, up it comes, the body leaning off against it, and it is let drop
	TitanHammerArm = habit(3.2, {
		{ T = 0.45, Joint_CorePos = { 0, -0.1, 0 }, Joint_Core = { -4, 0, -5 }, Joint_RightArm = { -8, 0, 8 }, Joint_Head = { -10, -12, 0 } },
		{ T = 1.1, Joint_CorePos = { -0.12, -0.04, 0 }, Joint_Core = { 4, 0, 8 }, Joint_RightArm = { 34, 0, 16 }, Sub_RightArm_Fore = { 22, 0, 0 }, Joint_Head = { -4, -18, -4 }, Joint_LeftArm = { -10, 0, -18 } },
		{ T = 1.6, Joint_CorePos = { -0.14, -0.04, 0 }, Joint_Core = { 6, 0, 9 }, Joint_RightArm = { 46, 0, 18 }, Sub_RightArm_Fore = { 34, 0, 0 }, Joint_Head = { -6, -20, -4 }, Joint_LeftArm = { -12, 0, -22 } },
		{ T = 1.85, Joint_CorePos = { -0.12, -0.03, 0 }, Joint_Core = { 5, 0, 8 }, Joint_RightArm = { 44, 0, 18 }, Sub_RightArm_Fore = { 32, 0, 0 }, Joint_Head = { -6, -18, -4 }, Joint_LeftArm = { -12, 0, -20 } },
		{ T = 2.05, Ease = "Snap", Stop = true, Joint_CorePos = { 0.06, -0.2, 0 }, Joint_Core = { -6, 0, -7 }, Joint_RightArm = { 2, 0, 2 }, Joint_Head = { -14, -10, 0 }, Joint_LeftArm = { 8, 0, -8 } },
		{ T = 2.35, Joint_CorePos = { 0.03, -0.1, 0 }, Joint_Core = { -3, 0, -3 }, Joint_Head = { -6, -5, 0 } },
		{ T = 2.8, Joint_Core = { 1, 0, 1 } },
	}),
	-- hot: up in front of its face, shaken out, and shaken again
	InfernoGauntlet = habit(2.6, {
		{ T = 0.35, Joint_RightArm = { 40, 0, 4 }, Sub_RightArm_Fore = { 88, 0, 0 }, Joint_Head = { -8, -14, 0 } },
		{ T = 0.75, Joint_RightArm = { 44, 0, 2 }, Sub_RightArm_Fore = { 92, 0, 0 }, Joint_Head = { -12, -14, 0 }, Sub_Head_Jaw = { -10, 0, 0 } },
		{ T = 0.9, Joint_RightArm = { 36, 24, 24 }, Sub_RightArm_Fore = { 50, 0, 0 }, Joint_Head = { 2, -18, 4 }, Joint_Core = { 2, 0, 2 } },
		{ T = 1.02, Joint_RightArm = { 34, -24, 28 }, Sub_RightArm_Fore = { 68, 0, 0 }, Joint_Head = { 4, -20, 4 }, Joint_Core = { 2, 0, 3 } },
		{ T = 1.14, Joint_RightArm = { 36, 24, 28 }, Sub_RightArm_Fore = { 46, 0, 0 }, Joint_Head = { 4, -20, 4 }, Joint_Core = { 2, 0, 3 } },
		{ T = 1.26, Joint_RightArm = { 34, -20, 26 }, Sub_RightArm_Fore = { 64, 0, 0 }, Joint_Head = { 2, -20, 4 }, Joint_Core = { 2, 0, 3 } },
		{ T = 1.6, Joint_RightArm = { 40, 0, 6 }, Sub_RightArm_Fore = { 86, 0, 0 }, Joint_Head = { -10, -12, 0 } },
		{ T = 1.85, Joint_RightArm = { 42, 0, 6 }, Sub_RightArm_Fore = { 92, 0, 0 }, Joint_Head = { -12, -10, 0 } },
		{ T = 2.2, Joint_RightArm = { 12, 0, 6 }, Sub_RightArm_Fore = { 20, 0, 0 } },
	}),

	-------------------------------------------------------------------------------- CORES
	-- old timber: it stretches till it creaks, one way and then the other
	WoodenBody = habit(3.0, {
		{ T = 0.7, Joint_CorePos = { 0, 0.05, 0 }, Joint_Core = { 9, 0, 0 }, Joint_Head = { 8, 0, 0 }, Joint_RightArm = { -16, 0, 22 }, Joint_LeftArm = { -16, 0, -22 } },
		{ T = 1.2, Joint_CorePos = { 0, 0.03, 0 }, Joint_Core = { 7, 15, 3 }, Joint_Head = { 4, -8, 0 }, Joint_RightArm = { -8, 0, 26 }, Joint_LeftArm = { -18, 0, -18 } },
		{ T = 1.4, Joint_CorePos = { 0, 0.03, 0 }, Joint_Core = { 7, 17, 3 }, Joint_Head = { 4, -9, 0 }, Joint_RightArm = { -8, 0, 26 }, Joint_LeftArm = { -18, 0, -18 } },
		{ T = 2.0, Joint_CorePos = { 0, 0.03, 0 }, Joint_Core = { 6, -15, -3 }, Joint_Head = { 4, 8, 0 }, Joint_RightArm = { -18, 0, 18 }, Joint_LeftArm = { -8, 0, -26 } },
		{ T = 2.2, Joint_CorePos = { 0, 0.02, 0 }, Joint_Core = { 6, -17, -3 }, Joint_Head = { 4, 9, 0 }, Joint_RightArm = { -18, 0, 18 }, Joint_LeftArm = { -8, 0, -26 } },
		{ T = 2.6, Joint_CorePos = { 0, -0.08, 0 }, Joint_Core = { -4, -2, 0 }, Joint_Head = { -6, 0, 0 } },
	}),
	-- the whole body is an eye: it darts, stares, darts
	PeeperOrb = habit(2.5, {
		{ T = 0.12, Joint_Core = { 2, 22, 0 }, Joint_Head = { 0, -8, 0 } },
		{ T = 0.6, Joint_Core = { 3, 23, 0 }, Joint_Head = { 0, -8, 0 } },
		{ T = 0.72, Joint_Core = { -5, -20, 0 }, Joint_Head = { 0, 8, 0 } },
		{ T = 1.1, Joint_Core = { -5, -21, 0 }, Joint_Head = { 0, 8, 0 } },
		{ T = 1.22, Joint_Core = { 9, -8, 0 }, Joint_Head = { 0, 4, 0 } },
		{ T = 1.7, Joint_Core = { 10, -7, 0 }, Joint_Head = { 0, 4, 0 } },
		{ T = 1.84, Joint_Core = { -3, 4, 0 } },
		{ T = 2.1, Joint_Core = { -1, 0, 0 } },
	}),
	-- it squares up: chest out, shoulders rolled back, plates settled with a drop
	ReinforcedCore = habit(2.6, {
		{ T = 0.5, Joint_CorePos = { 0, -0.12, 0 }, Joint_Core = { -5, 0, 0 }, Joint_RightArm = { 14, 0, -6 }, Joint_LeftArm = { 14, 0, 6 }, Joint_Head = { -6, 0, 0 } },
		{ T = 1.0, Joint_CorePos = { 0, 0.1, 0 }, Joint_Core = { 7, 0, 0 }, Joint_RightArm = { -14, 0, 24 }, Joint_LeftArm = { -14, 0, -24 }, Joint_Head = { 6, 0, 0 } },
		{ T = 1.5, Joint_CorePos = { 0, 0.11, 0 }, Joint_Core = { 8, 0, 0 }, Joint_RightArm = { -18, 0, 26 }, Joint_LeftArm = { -18, 0, -26 }, Joint_Head = { 4, 0, 0 } },
		{ T = 1.7, Ease = "Snap", Joint_CorePos = { 0, -0.12, 0 }, Joint_Core = { -2, 0, 0 }, Joint_RightArm = { 6, 0, 12 }, Joint_LeftArm = { 6, 0, -12 }, Joint_Head = { -5, 0, 0 } },
		{ T = 2.0, Joint_CorePos = { 0, -0.03, 0 }, Joint_RightArm = { 2, 0, 5 }, Joint_LeftArm = { 2, 0, -5 } },
	}),
	-- the Titan's heart still beats: two thumps that shake everything hung on it, and two more
	ReactorHeart = habit(2.6, {
		{ T = 0.3, Joint_CorePos = { 0, -0.05, 0 }, Joint_Core = { -3, 0, 0 }, Joint_Head = { -6, 0, 0 } },
		{ T = 0.4, Joint_CorePos = { 0, 0.14, 0 }, Joint_Core = { 6, 0, 0 }, Joint_Head = { 3, 0, 0 }, Joint_RightArm = { 4, 0, 12 }, Joint_LeftArm = { 4, 0, -12 } },
		{ T = 0.56, Joint_CorePos = { 0, -0.02, 0 }, Joint_Core = { 0, 0, 0 }, Joint_Head = { -4, 0, 0 }, Joint_RightArm = { 0, 0, 3 }, Joint_LeftArm = { 0, 0, -3 } },
		{ T = 0.66, Joint_CorePos = { 0, 0.1, 0 }, Joint_Core = { 4, 0, 0 }, Joint_Head = { 2, 0, 0 }, Joint_RightArm = { 3, 0, 9 }, Joint_LeftArm = { 3, 0, -9 } },
		{ T = 0.95, Joint_CorePos = { 0, -0.03, 0 }, Joint_Core = { -2, 0, 0 }, Joint_Head = { -14, 0, 0 } },
		{ T = 1.4, Joint_CorePos = { 0, -0.05, 0 }, Joint_Core = { -3, 0, 0 }, Joint_Head = { -16, 0, 0 } },
		{ T = 1.5, Joint_CorePos = { 0, 0.14, 0 }, Joint_Core = { 6, 0, 0 }, Joint_Head = { -4, 0, 0 }, Joint_RightArm = { 4, 0, 12 }, Joint_LeftArm = { 4, 0, -12 } },
		{ T = 1.66, Joint_CorePos = { 0, -0.02, 0 }, Joint_Head = { -8, 0, 0 }, Joint_RightArm = { 0, 0, 3 }, Joint_LeftArm = { 0, 0, -3 } },
		{ T = 1.76, Joint_CorePos = { 0, 0.1, 0 }, Joint_Core = { 4, 0, 0 }, Joint_Head = { -2, 0, 0 }, Joint_RightArm = { 3, 0, 9 }, Joint_LeftArm = { 3, 0, -9 } },
		{ T = 2.1, Joint_CorePos = { 0, -0.02, 0 }, Joint_Core = { -1, 0, 0 } },
	}),
	-- glass rings: a shiver runs through it and dies away
	CrystalShell = habit(2.0, {
		{ T = 0.4, Joint_CorePos = { 0, 0.06, 0 }, Joint_Core = { 3, 0, 0 }, Joint_Head = { 6, 0, 0 }, Joint_RightArm = { 0, 0, 8 }, Joint_LeftArm = { 0, 0, -8 } },
		{ T = 0.5, Joint_CorePos = { 0, 0.05, 0 }, Joint_Core = { 2, 5, 4 }, Joint_Head = { 4, -6, -5 }, Joint_RightArm = { 0, 0, 14 }, Joint_LeftArm = { 0, 0, -4 } },
		{ T = 0.6, Joint_CorePos = { 0, 0.05, 0 }, Joint_Core = { 2, -5, -4 }, Joint_Head = { 4, 6, 5 }, Joint_RightArm = { 0, 0, 4 }, Joint_LeftArm = { 0, 0, -14 } },
		{ T = 0.7, Joint_CorePos = { 0, 0.04, 0 }, Joint_Core = { 1, 4, 3.4 }, Joint_Head = { 3, -5, -4 }, Joint_RightArm = { 0, 0, 12 }, Joint_LeftArm = { 0, 0, -3 } },
		{ T = 0.8, Joint_CorePos = { 0, 0.03, 0 }, Joint_Core = { 1, -3.4, -2.8 }, Joint_Head = { 3, 4, 3 }, Joint_RightArm = { 0, 0, 3 }, Joint_LeftArm = { 0, 0, -10 } },
		{ T = 0.91, Joint_CorePos = { 0, 0.02, 0 }, Joint_Core = { 0, 2.4, 2 }, Joint_Head = { 2, -3, -2 }, Joint_RightArm = { 0, 0, 7 } },
		{ T = 1.03, Joint_Core = { 0, -1.6, -1.2 }, Joint_Head = { 1, 2, 1 }, Joint_LeftArm = { 0, 0, -5 } },
		{ T = 1.4, Joint_CorePos = { 0, -0.05, 0 }, Joint_Core = { -2, 0, 0 }, Joint_Head = { -4, 0, 0 } },
	}),
	-- volcanic glass, slow as rock: it swells, holds it, and everything sinks
	ObsidianHeart = habit(3.6, {
		{ T = 1.1, Joint_CorePos = { 0, 0.12, 0 }, Joint_Core = { 8, 0, 0 }, Joint_Head = { 10, 0, 0 }, Joint_RightArm = { -6, 0, 18 }, Joint_LeftArm = { -6, 0, -18 } },
		{ T = 1.6, Joint_CorePos = { 0, 0.14, 0 }, Joint_Core = { 9, 0, 0 }, Joint_Head = { 12, 0, 0 }, Joint_RightArm = { -8, 0, 20 }, Joint_LeftArm = { -8, 0, -20 } },
		{ T = 2.3, Joint_CorePos = { 0, -0.24, 0 }, Joint_Core = { -9, 0, 0 }, Joint_Head = { -20, 0, 0 }, Joint_RightArm = { 10, 0, 2 }, Joint_LeftArm = { 10, 0, -2 }, Sub_Head_Jaw = { -12, 0, 0 } },
		{ T = 2.8, Joint_CorePos = { 0, -0.22, 0 }, Joint_Core = { -8, 0, 0 }, Joint_Head = { -20, 0, 0 }, Joint_RightArm = { 9, 0, 2 }, Joint_LeftArm = { 9, 0, -2 }, Sub_Head_Jaw = { -8, 0, 0 } },
	}),

	-------------------------------------------------------------------------------- WINGS
	-- too small to lift it, and it tries anyway: a burst of beating, up on its toes, and it gives up
	TinyBatWings = habit(2.2, {
		{ T = 0.2, Joint_CorePos = { 0, -0.14, 0 }, Joint_Core = { -5, 0, 0 }, Sub_Back_R = { 0, 0, 40 }, Sub_Back_L = { 0, 0, -40 } },
		{ T = 0.3, Joint_CorePos = { 0, 0.04, 0 }, Joint_Core = { 2, 0, 0 }, Sub_Back_R = { 0, 0, -30 }, Sub_Back_L = { 0, 0, 30 }, Joint_Head = { 10, 0, 0 } },
		{ T = 0.4, Joint_CorePos = { 0, 0.1, 0 }, Joint_Core = { 3, 0, 0 }, Sub_Back_R = { 0, 0, 44 }, Sub_Back_L = { 0, 0, -44 }, Joint_Head = { 14, 0, 0 } },
		{ T = 0.5, Joint_CorePos = { 0, 0.13, 0 }, Joint_Core = { 3, 0, 1 }, Sub_Back_R = { 0, 0, -30 }, Sub_Back_L = { 0, 0, 30 }, Joint_Head = { 15, 0, 0 } },
		{ T = 0.6, Joint_CorePos = { 0, 0.14, 0 }, Joint_Core = { 3, 0, -1 }, Sub_Back_R = { 0, 0, 44 }, Sub_Back_L = { 0, 0, -44 }, Joint_Head = { 16, 0, 0 } },
		{ T = 0.7, Joint_CorePos = { 0, 0.15, 0 }, Joint_Core = { 3, 0, 1 }, Sub_Back_R = { 0, 0, -30 }, Sub_Back_L = { 0, 0, 30 }, Joint_Head = { 16, 0, 0 } },
		{ T = 0.8, Joint_CorePos = { 0, 0.14, 0 }, Joint_Core = { 3, 0, -1 }, Sub_Back_R = { 0, 0, 40 }, Sub_Back_L = { 0, 0, -40 }, Joint_Head = { 14, 0, 0 } },
		{ T = 0.92, Joint_CorePos = { 0, 0.08, 0 }, Joint_Core = { 1, 0, 0 }, Sub_Back_R = { 0, 0, -20 }, Sub_Back_L = { 0, 0, 20 }, Joint_Head = { 6, 0, 0 } },
		{ T = 1.15, Joint_CorePos = { 0, -0.18, 0 }, Joint_Core = { -5, 0, 0 }, Sub_Back_R = { 0, 0, 10 }, Sub_Back_L = { 0, 0, -10 }, Joint_Head = { -16, 0, 0 } },
		{ T = 1.6, Joint_CorePos = { 0, -0.08, 0 }, Joint_Core = { -3, 0, 0 }, Joint_Head = { -12, 0, 0 } },
	}),
	-- they open, slowly, all the way, just to be seen
	VoidWings = habit(3.4, {
		{ T = 0.9, Joint_CorePos = { 0, -0.06, 0 }, Joint_Core = { -5, 0, 0 }, Joint_Head = { -14, 0, 0 }, Sub_Back_R = { 0, 0, 16 }, Sub_Back_L = { 0, 0, -16 } },
		{ T = 1.5, Joint_CorePos = { 0, 0.06, 0 }, Joint_Core = { 5, 0, 0 }, Joint_Head = { 6, 0, 0 }, Sub_Back_R = { 0, 0, 46 }, Sub_Back_L = { 0, 0, -46 }, Joint_RightArm = { -6, 0, 12 }, Joint_LeftArm = { -6, 0, -12 } },
		{ T = 2.2, Joint_CorePos = { 0, 0.06, 0 }, Joint_Core = { 5, 0, 0 }, Joint_Head = { 8, 0, 0 }, Sub_Back_R = { 0, 0, 50 }, Sub_Back_L = { 0, 0, -50 }, Joint_RightArm = { -6, 0, 12 }, Joint_LeftArm = { -6, 0, -12 } },
		{ T = 2.5, Sub_Back_R = { 0, 0, -14 }, Sub_Back_L = { 0, 0, 14 }, Joint_CorePos = { 0, -0.05, 0 }, Joint_Core = { -2, 0, 0 } },
		{ T = 2.9, Sub_Back_R = { 0, 0, -4 }, Sub_Back_L = { 0, 0, 4 } },
	}),
	-- it preens: a wing comes up, the head goes round to it and works along it, and both are ruffled out
	PhoenixWings = habit(3.4, {
		{ T = 0.6, Sub_Back_R = { 0, 0, 34 }, Joint_Core = { 0, -8, -3 }, Joint_Head = { -4, -46, -8 } },
		{ T = 0.95, Sub_Back_R = { 0, 0, 40 }, Joint_Core = { 0, -10, -4 }, Joint_Head = { -14, -58, -12 }, Sub_Head_Jaw = { -10, 0, 0 } },
		{ T = 1.15, Sub_Back_R = { 0, 0, 42 }, Joint_Core = { 0, -10, -4 }, Joint_Head = { -6, -60, -12 }, Sub_Head_Jaw = { 0, 0, 0 } },
		{ T = 1.35, Sub_Back_R = { 0, 0, 40 }, Joint_Core = { 0, -10, -4 }, Joint_Head = { -16, -56, -12 }, Sub_Head_Jaw = { -10, 0, 0 } },
		{ T = 1.55, Sub_Back_R = { 0, 0, 42 }, Joint_Core = { 0, -10, -4 }, Joint_Head = { -6, -58, -12 }, Sub_Head_Jaw = { 0, 0, 0 } },
		{ T = 2.0, Sub_Back_R = { 0, 0, 10 }, Sub_Back_L = { 0, 0, -10 }, Joint_Head = { 6, -6, 0 } },
		{ T = 2.15, Sub_Back_R = { 0, 0, 40 }, Sub_Back_L = { 0, 0, -40 }, Joint_CorePos = { 0, 0.06, 0 }, Joint_Core = { 3, 0, 0 }, Joint_Head = { 10, 0, 0 } },
		{ T = 2.3, Sub_Back_R = { 0, 0, -16 }, Sub_Back_L = { 0, 0, 16 }, Joint_Core = { -2, 0, 0 }, Joint_Head = { 2, 0, 0 } },
		{ T = 2.45, Sub_Back_R = { 0, 0, 30 }, Sub_Back_L = { 0, 0, -30 }, Joint_Core = { 1, 0, 0 } },
		{ T = 2.65, Sub_Back_R = { 0, 0, -8 }, Sub_Back_L = { 0, 0, 8 } },
	}),

	-------------------------------------------------------------------------------- TAILS
	-- the tail clanks about behind it, and it looks round to see what that was
	BentMetalTail = habit(2.8, {
		{ T = 0.3, Joint_Tail = { -6, 30, 0 } },
		{ T = 0.6, Joint_Tail = { -8, -32, 0 }, Joint_Core = { 0, 2, 0 } },
		{ T = 0.9, Joint_Tail = { -8, 32, 0 }, Joint_Core = { 0, -2, 0 }, Joint_Head = { 0, 8, 0 } },
		{ T = 1.25, Joint_Tail = { -14, -6, 0 }, Joint_Core = { 0, 10, 0 }, Joint_Head = { -4, 52, 6 } },
		{ T = 1.7, Joint_Tail = { -14, -8, 0 }, Joint_Core = { 0, 12, 0 }, Joint_Head = { -8, 58, 10 } },
		{ T = 1.85, Joint_Tail = { 6, 20, 0 }, Joint_Core = { 0, 12, 0 }, Joint_Head = { 2, 56, 4 } },
		{ T = 2.3, Joint_Tail = { 0, -6, 0 }, Joint_Head = { 0, 6, 0 } },
	}),
	-- the sting comes up over its back, feels the air, and strikes at nothing
	ScorpionTail = habit(3.0, {
		{ T = 0.7, Joint_Tail = { 16, 0, 0 }, Chain_Tail = { -4, 0, 0 }, Joint_Core = { -3, 0, 0 } },
		{ T = 1.1, Joint_Tail = { 18, 24, 0 }, Chain_Tail = { -5, 0, 0 }, Joint_Core = { -5, 3, 0 }, Joint_Head = { -8, 6, 0 } },
		{ T = 1.5, Joint_Tail = { 18, -24, 0 }, Chain_Tail = { -5, 0, 0 }, Joint_Core = { -5, -3, 0 }, Joint_Head = { -8, -6, 0 } },
		{ T = 1.8, Joint_Tail = { 26, 0, -8 }, Chain_Tail = { -10, 0, 0 }, Joint_Core = { 2, 0, 0 }, Joint_Head = { -10, 0, 0 } },
		{ T = 1.92, Ease = "Snap", Stop = true, Joint_Tail = { -40, 0, -26 }, Chain_Tail = { 14, 0, 0 }, Joint_CorePos = { 0, -0.12, 0 }, Joint_Core = { -12, 0, 0 }, Joint_Head = { -14, 0, 0 } },
		{ T = 2.15, Joint_Tail = { -34, 0, -24 }, Chain_Tail = { 12, 0, 0 }, Joint_CorePos = { 0, -0.09, 0 }, Joint_Core = { -9, 0, 0 }, Joint_Head = { -12, 0, 0 } },
		{ T = 2.6, Joint_Tail = { 8, 0, -4 }, Chain_Tail = { 0, 0, 0 } },
	}),

	--------------------------------------------------------------------------------- LEGS
	-- jelly: something sets it wobbling and it takes a while to stop
	JellyLegs = habit(2.6, {
		{ T = 0.25, Joint_CorePos = { 0, -0.28, 0 }, Joint_Core = { -2, 0, 3 }, Joint_Head = { -6, 0, 0 } },
		{ T = 0.45, Joint_CorePos = { 0.06, 0.1, 0 }, Joint_Core = { 2, 0, -5 }, Joint_Head = { 5, 0, 4 }, Joint_RightArm = { 8, 0, 14 }, Joint_LeftArm = { 8, 0, -14 } },
		{ T = 0.66, Joint_CorePos = { -0.06, -0.2, 0 }, Joint_Core = { -2, 0, 5 }, Joint_Head = { -4, 0, -4 }, Joint_RightArm = { 2, 0, 4 }, Joint_LeftArm = { 2, 0, -4 } },
		{ T = 0.87, Joint_CorePos = { 0.05, 0.07, 0 }, Joint_Core = { 1, 0, -4 }, Joint_Head = { 3, 0, 3 }, Joint_RightArm = { 5, 0, 9 }, Joint_LeftArm = { 5, 0, -9 } },
		{ T = 1.08, Joint_CorePos = { -0.04, -0.13, 0 }, Joint_Core = { -1, 0, 3 }, Joint_Head = { -2, 0, -2 } },
		{ T = 1.3, Joint_CorePos = { 0.03, 0.04, 0 }, Joint_Core = { 0, 0, -2 }, Joint_Head = { 1, 0, 1 } },
		{ T = 1.52, Joint_CorePos = { -0.02, -0.07, 0 }, Joint_Core = { 0, 0, 1.4 } },
		{ T = 1.76, Joint_CorePos = { 0, 0.02, 0 }, Joint_Core = { 0, 0, -0.7 } },
	}),
	-- it drifts up, turns a little on nothing, and comes down like a leaf
	DriftingWisp = habit(3.8, {
		{ T = 0.9, Joint_CorePos = { 0.12, 0.4, 0 }, Joint_Core = { 3, 12, -4 }, Joint_Head = { 8, 0, 0 }, Joint_RightArm = { 6, 0, 16 }, Joint_LeftArm = { 6, 0, -16 } },
		{ T = 1.7, Joint_CorePos = { -0.2, 0.55, 0 }, Joint_Core = { 2, -14, 6 }, Joint_Head = { 6, -6, 0 }, Joint_RightArm = { 4, 0, 20 }, Joint_LeftArm = { 4, 0, -20 } },
		{ T = 2.4, Joint_CorePos = { 0.16, 0.25, 0 }, Joint_Core = { 0, 6, -5 }, Joint_Head = { 0, 4, 0 }, Joint_RightArm = { 2, 0, 12 }, Joint_LeftArm = { 2, 0, -12 } },
		{ T = 3.0, Joint_CorePos = { -0.06, -0.06, 0 }, Joint_Core = { -2, 0, 2 }, Joint_Head = { -4, 0, 0 } },
	}),
	-- half here: it leans out of true, further than anything alive would, and is upright again
	PhantomLegs = habit(3.4, {
		{ T = 0.9, Joint_CorePos = { 0.2, -0.04, 0 }, Joint_Core = { 3, 6, -11 }, Joint_Head = { 0, 0, 16 } },
		{ T = 1.5, Joint_CorePos = { 0.24, -0.05, 0 }, Joint_Core = { 5, 8, -13 }, Joint_Head = { 0, 0, 20 }, Joint_LeftArm = { 0, 0, -16 } },
		{ T = 1.62, Joint_CorePos = { 0, 0, 0 }, Joint_Core = { 0, 0, 0 }, Joint_Head = { 0, 0, 0 } },
		{ T = 2.1, Joint_CorePos = { 0, 0.02, 0 }, Joint_Head = { -4, 0, 0 } },
		{ T = 2.6, Joint_Head = { -10, 14, 0 }, Joint_Core = { 0, 3, 0 } },
	}),
	-- a knee sticks: it drops onto it, and kicks it straight with a jolt that goes through everything
	ScrapLegs = habit(2.4, {
		{ T = 0.18, Ease = "Snap", Joint_CorePos = { 0.08, -0.26, 0 }, Joint_Core = { -3, 0, -7 }, Joint_Head = { -8, 0, 5 }, Joint_RightArm = { 4, 0, 16 }, Joint_LeftArm = { 6, 0, -10 } },
		{ T = 0.6, Joint_CorePos = { 0.08, -0.24, 0 }, Joint_Core = { -4, -4, -7 }, Joint_Head = { -24, -14, 2 }, Joint_RightArm = { 4, 0, 10 }, Joint_LeftArm = { 6, 0, -6 } },
		{ T = 1.0, Joint_CorePos = { 0.09, -0.27, 0 }, Joint_Core = { -5, -5, -8 }, Joint_Head = { -26, -16, 2 }, Joint_RightArm = { 4, 0, 10 }, Joint_LeftArm = { 6, 0, -6 } },
		{ T = 1.1, Ease = "Snap", Joint_CorePos = { -0.03, 0.08, 0 }, Joint_Core = { 3, 0, 4 }, Joint_Head = { 6, 0, -4 }, Joint_RightArm = { 0, 0, 14 }, Joint_LeftArm = { 0, 0, -16 } },
		{ T = 1.3, Joint_CorePos = { 0, -0.05, 0 }, Joint_Core = { -1, 0, -1.6 }, Joint_Head = { -3, 0, 1 } },
		{ T = 1.55, Joint_Core = { 0, 0, 0.8 } },
	}),
	-- wet dog: it starts at the head, goes through the whole of it and leaves by the tail
	MangyHoundLegs = habit(2.4, {
		{ T = 0.35, Joint_CorePos = { 0, -0.12, 0 }, Joint_Core = { -4, 0, 0 }, Joint_Head = { -16, 0, 0 } },
		{ T = 0.47, Joint_CorePos = { 0, -0.12, 0 }, Joint_Core = { -4, 0, 2 }, Joint_Head = { -12, 14, 26 } },
		{ T = 0.59, Joint_CorePos = { 0, -0.11, 0 }, Joint_Core = { -3, 0, -7 }, Joint_Head = { -12, -14, -28 }, Joint_Tail = { 0, 8, 0 } },
		{ T = 0.71, Joint_CorePos = { 0, -0.1, 0 }, Joint_Core = { -3, 0, 9 }, Joint_Head = { -11, 14, 28 }, Joint_Tail = { 0, -18, 0 } },
		{ T = 0.83, Joint_CorePos = { 0, -0.1, 0 }, Joint_Core = { -2, 0, -9 }, Joint_Head = { -10, -12, -24 }, Joint_Tail = { 0, 26, 0 } },
		{ T = 0.95, Joint_CorePos = { 0, -0.08, 0 }, Joint_Core = { -2, 0, 7 }, Joint_Head = { -8, 8, 14 }, Joint_Tail = { 0, -28, 0 } },
		{ T = 1.08, Joint_CorePos = { 0, -0.05, 0 }, Joint_Core = { -1, 0, -4 }, Joint_Head = { -4, -3, -5 }, Joint_Tail = { 0, 24, 0 } },
		{ T = 1.22, Joint_Core = { 0, 0, 2 }, Joint_Head = { 4, 0, 0 }, Joint_Tail = { 0, -14, 0 } },
		{ T = 1.5, Joint_Head = { 10, 0, 0 }, Joint_Tail = { 0, 5, 0 }, Sub_Head_Jaw = { -8, 0, 0 } },
	}),
	-- it felt something on the web: dead still and low, a twitch round to it, a twitch back
	VenomousSpiderLegs = habit(3.0, {
		{ T = 0.16, Joint_CorePos = { 0, -0.34, 0 }, Joint_Core = { -4, 0, 0 }, Joint_Head = { -4, 0, 0 } },
		{ T = 0.85, Joint_CorePos = { 0, -0.34, 0 }, Joint_Core = { -4, 0, 0 }, Joint_Head = { -4, 0, 0 } },
		{ T = 0.95, Joint_CorePos = { 0, -0.34, 0 }, Joint_Core = { -4, 15, 0 }, Joint_Head = { -4, 14, 0 } },
		{ T = 1.45, Joint_CorePos = { 0, -0.35, 0 }, Joint_Core = { -4, 15, 0 }, Joint_Head = { -5, 15, 0 } },
		{ T = 1.55, Joint_CorePos = { 0, -0.34, 0 }, Joint_Core = { -4, -10, 0 }, Joint_Head = { -4, -12, 0 } },
		{ T = 2.05, Joint_CorePos = { 0, -0.34, 0 }, Joint_Core = { -4, -10, 0 }, Joint_Head = { -4, -13, 0 } },
		{ T = 2.4, Joint_CorePos = { 0, 0.05, 0 }, Joint_Core = { 1, 0, 0 } },
	}),
}
