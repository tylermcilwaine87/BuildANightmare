--[[
	UGChallengeService  (ModuleScript)
	Location: ServerScriptService/Server/Services/UGChallengeService

	NIGHTMARE UNDERGROUND — THE CHAMPION'S CHALLENGE: a ladder of AI-controlled Nightmares
	(Config.Underground.Challenge.Ladder), fought one at a time, each harder than the last.
	The district's CHAMPION'S CHALLENGE terminal (DuelRequest "UGChampion": State / Fight)
	shows the ladder; you fight the next rung (or any you've beaten again).

	A challenge fight is a real Underground fight in a real Underground ring: your Nightmare,
	possessed, against the champion, under the same rules (UndergroundFightService: strikes,
	stamina, guard height, parries, slips, knockdowns). It isn't a DuelService match: this
	service runs it (countdown, the clock, the result) and drives the champion:
	  * the champion is a Nightmare built from its parts (NightmareAssembler), tagged "Enemy",
	    with a combat brain of its own and no Handler (NightmareAIService:Register(model,
	    nil)); its strikes, guard and slips are UndergroundFightService's, given its body
	  * its AI here: walks you down to range, circles, answers what it sees you throw (after
	    its Reaction: guards at the right height, or slips and counters), and throws strings
	    from its list when it has the stamina, as often as its Aggression says
	  * one round: a knockout, a TKO, or at the bell whoever has more of their health left
	Beating a rung for the first time pays its Prize; beating the last one is told to the whole
	server and unlocks THE BELT (UGCosmetics). profile.Underground.ChallengeBest = the highest
	rung beaten. The client gets the normal Underground fight HUD (DuelEvent "State",
	Mode "Underground") and its banners.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorldDefinitions = require(Shared:WaitForChild("WorldDefinitions"))
local NightmareAssembler = require(Shared:WaitForChild("NightmareAssembler"))

local UGChallengeService = {}

local UG = Config.Underground
local CH = UG.Challenge
local LADDER = CH.Ladder

local fights: { [Player]: any } = {} -- [player] = their challenge fight

function UGChallengeService:Init(services)
	self.Services = services
end

function UGChallengeService:IsFighting(player: Player?): boolean
	return player ~= nil and fights[player] ~= nil
end

-- In the corner before FIGHT (or done): no strikes yet (UndergroundFightService:CanAct).
function UGChallengeService:IsFrozen(player): boolean
	local fight = player and fights[player]
	return fight ~= nil and fight.State ~= "Live"
end

local function best(self, player: Player): number
	local profile = self.Services.PlayerDataService:Get(player)
	return profile and profile.Underground and profile.Underground.ChallengeBest or 0
end

-- The ladder as the terminal shows it.
function UGChallengeService:State(player: Player)
	local beaten = best(self, player)
	local rungs = {}
	for i, def in LADDER do
		rungs[i] = { Name = def.Name, Nick = def.Nick, Prize = def.Prize, Beaten = i <= beaten, Next = i == beaten + 1, Locked = i > beaten + 1 }
	end
	return { Ok = true, Best = beaten, Rungs = rungs, Fighting = fights[player] ~= nil }
end

------------------------------------------------------------------------------------------
-- The champion's body
------------------------------------------------------------------------------------------
local function buildChampion(self, def, at: CFrame, id: string)
	local build = { Name = def.Name, Parts = def.Parts }
	local model, info = NightmareAssembler.Build(build, { Name = "Champion_" .. def.Id })
	local stats = table.clone(info.Stats)
	stats.AttackPower = stats.AttackPower * def.Power
	info.Abilities, info.OnHit = {}, {}
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = info.HipHeight
	humanoid.MaxHealth = def.Health
	humanoid.Health = def.Health
	humanoid.WalkSpeed = 0
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.Parent = model
	for _, state in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.Seated } do
		humanoid:SetStateEnabled(state, false)
	end
	for key, value in {
		NightmareName = def.Name, DisplayName = def.Name, Archetype = info.Archetype, Defence = stats.Defence, AttackPower = stats.AttackPower,
		AttackSpeed = stats.AttackSpeed, MoveSpeed = stats.MoveSpeed, Reach = stats.Reach, StaggerPower = stats.StaggerPower,
		StaggerResist = stats.StaggerResist, StaggerMax = Config.Stagger.Max.Nightmare, Stagger = 0, ActionSeq = 0, Shield = 0,
		UGFighter = true, UGChampion = def.Id, DuelId = id, DuelSide = 2,
	} do
		model:SetAttribute(key, value)
	end
	for _, slot in { "RightArm", "LeftArm" } do
		local partId = build.Parts[slot]
		local partDef = partId and require(Shared:WaitForChild("PartDefinitions")).Get(partId)
		model:SetAttribute(slot .. "Set", partDef and partDef.AnimationSet or nil)
	end
	CollectionService:AddTag(model, "Enemy")
	local position = at.Position + Vector3.new(0, info.HipHeight + info.HitboxSize.Y / 2 + 0.5, 0)
	model:PivotTo(CFrame.lookAt(position, position + at.LookVector))
	model.Parent = Workspace:FindFirstChild("Enemies") or Workspace
	self.Services.WorldBuilder.SetCollisionGroup(model, self.Services.WorldBuilder.CollisionGroups.UGFighters)
	pcall(function()
		model.PrimaryPart:SetNetworkOwner(nil)
	end)
	local brain = self.Services.NightmareAIService:Register(model, nil, stats, info)
	self.Services.UndergroundFightService:RegisterBot(model)
	return model, brain
end

------------------------------------------------------------------------------------------
-- The fight
------------------------------------------------------------------------------------------
local function send(self, fight, state: string, extra)
	local player = fight.Player
	if not player.Parent then
		return
	end
	local data = {
		State = state, Mode = "Underground", MatchId = fight.Id, Round = 1, BestOf = 1, MyScore = 0, OpponentScore = 0,
		MyName = player.DisplayName, OpponentName = fight.Def.Name, PhaseEndsAt = fight.PhaseEndsAt,
		ArenaTheme = fight.Arena and fight.Arena.Theme, Challenge = true,
	}
	for k, v in extra or {} do
		data[k] = v
	end
	self.Services.DuelService.DuelEvent:FireClient(player, "State", data)
end

local function banner(self, player: Player, title: string, subtitle: string?)
	if player.Parent then
		self.Services.DuelService.DuelEvent:FireClient(player, "Banner", { Title = title, Subtitle = subtitle or "" })
	end
end

function UGChallengeService:Fight(player: Player, index)
	index = tonumber(index)
	local def = index and LADDER[index]
	if not def then
		return { Ok = false, Error = "There's no such champion." }
	end
	local services = self.Services
	if fights[player] or services.DuelService:IsInMatch(player) then
		return { Ok = false, Error = "Finish the fight you're in first." }
	end
	-- (Studio: a test may open the whole ladder; nothing is saved by it)
	local open = RunService:IsStudio() and Workspace:GetAttribute("DevLadderOpen") == true
	if index > best(self, player) + 1 and not open then
		return { Ok = false, Error = ("Beat %s first."):format(LADDER[best(self, player) + 1].Name) }
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return { Ok = false, Error = "You can't fight right now." }
	end
	services.UndergroundService:Leave(player, nil) -- (out of any queue, stops watching a fight)
	services.UGTournamentService:Leave(player)
	local key, arena = services.UndergroundService:ReserveArena()
	if not key then
		return { Ok = false, Error = "Every Underground ring is taken. Try again soon." }
	end
	local id = HttpService:GenerateGUID(false)
	local fight = { Player = player, Index = index, Def = def, Key = key, Arena = arena, Id = id, State = "Countdown", Token = 0, Queue = {}, NextAttackAt = 0, Seen = 0 }
	fights[player] = fight

	-- your Handler to its booth; a fresh Nightmare in the red corner
	root.Anchored = false
	character:PivotTo(arena.Booths[1])
	root.Anchored = true
	character:SetAttribute("DuelId", id)
	character:SetAttribute("DuelSide", 1)
	services.NightmareSpawnService:ForceSpawn(player, nil)
	services.NightmareSpawnService:TeleportNightmare(player, arena.Starts[1])
	local mine = services.NightmareSpawnService:GetNightmare(player)
	if not mine then
		self:Finish(fight, nil, "Error")
		return { Ok = false, Error = "Your Nightmare isn't here." }
	end
	local myHumanoid = mine:FindFirstChildOfClass("Humanoid")
	myHumanoid.MaxHealth = UG.FighterHealth
	myHumanoid.Health = UG.FighterHealth
	myHumanoid.WalkSpeed = 0
	mine:SetAttribute("UGFighter", true)
	mine:SetAttribute("DuelId", id)
	mine:SetAttribute("DuelSide", 1)
	services.WorldBuilder.SetCollisionGroup(mine, services.WorldBuilder.CollisionGroups.UGFighters)
	services.UndergroundFightService:Register(mine, player)
	fight.Mine = mine

	-- the champion in the blue corner
	local ok, bot, brain = pcall(buildChampion, self, def, arena.Starts[2], id)
	if not ok then
		warn("[UGChallengeService] couldn't build " .. def.Name .. ": " .. tostring(bot))
		self:Finish(fight, nil, "Error")
		return { Ok = false, Error = "The champion didn't turn up. Try again." }
	end
	fight.Bot, fight.Brain = bot, brain
	brain.target = mine

	-- the countdown, then FIGHT
	fight.PhaseEndsAt = Workspace:GetServerTimeNow() + CH.CountdownTime
	send(self, fight, "Countdown")
	banner(self, player, ("CHAMPION'S CHALLENGE  ·  %d / %d"):format(index, #LADDER), ("%s, %s"):format(def.Name, def.Nick))
	task.delay(0.6, function()
		if fights[player] == fight then
			services.PossessionService:Bind(player)
			local body = services.NightmareSpawnService:GetNightmare(player)
			local h = body and body:FindFirstChildOfClass("Humanoid")
			if h then
				h.WalkSpeed = 0
			end
		end
	end)
	task.delay(CH.CountdownTime, function()
		if fights[player] ~= fight then
			return
		end
		fight.State = "Live"
		fight.PhaseEndsAt = Workspace:GetServerTimeNow() + CH.RoundTime
		fight.EndsAt = os.clock() + CH.RoundTime
		if myHumanoid.Parent then
			myHumanoid.WalkSpeed = mine:GetAttribute("MoveSpeed") or 16
		end
		bot:FindFirstChildOfClass("Humanoid").WalkSpeed = math.clamp((bot:GetAttribute("MoveSpeed") or 16) * 0.8, 10, 20)
		send(self, fight, "Live")
		banner(self, player, "FIGHT!", "")
	end)
	return { Ok = true }
end

-- Where the one still standing goes while the other is on the floor: back out of it, `far` studs off, and
-- never into the ropes (round to one side when they are right behind).
local function standOff(fight, from: Vector3, downed: Vector3, far: number): Vector3
	local away = (from - downed) * Vector3.new(1, 0, 1)
	away = away.Magnitude > 0.1 and away.Unit or Vector3.zAxis
	local center = fight.Arena.Center
	local best, least = from, math.huge
	for _, turn in { 0, 40, -40, 80, -80, 120, -120, 180 } do
		local at = downed + CFrame.Angles(0, math.rad(turn), 0) * away * far
		local out = math.max(math.abs(at.X - center.X), math.abs(at.Z - center.Z))
		if out <= 18 then
			return Vector3.new(at.X, from.Y, at.Z)
		elseif out < least then
			best, least = Vector3.new(at.X, from.Y, at.Z), out
		end
	end
	return best
end

-- The champion's turn: footwork, defence, offence (10 times a second while it's live).
function UGChallengeService:Think(fight, now: number)
	local bot, brain, mine = fight.Bot, fight.Brain, fight.Mine
	local services = self.Services
	local fightService = services.UndergroundFightService
	local ai = services.NightmareAIService
	local def = fight.Def
	local botRoot = bot.PrimaryPart
	local myRoot = mine and mine.Parent and mine:FindFirstChild("HumanoidRootPart")
	local humanoid = bot:FindFirstChildOfClass("Humanoid")
	if not botRoot or not myRoot or not humanoid or humanoid.Health <= 0 or bot:GetAttribute("Ragdolled") then
		return
	end
	local state = fightService:StateOf(bot)
	local offset = (myRoot.Position - botRoot.Position) * Vector3.new(1, 0, 1)
	local distance = offset.Magnitude
	local dir = distance > 0.01 and offset.Unit or Vector3.zAxis
	local reach = (bot:GetAttribute("Reach") or 5) * 0.6 + 4.5
	ai:Face(brain, myRoot.Position)

	-- (you're on the floor: it stops, backs off and lets you up. It used to walk onto you and swing, and
	-- you got up inside it.)
	if mine:GetAttribute("Ragdolled") then
		fight.Queue = {}
		fight.NextAttackAt = now + 0.9
		if services.BlockService:IsHolding(bot) then
			fightService:Guard(bot :: any, false)
		end
		if not ai:IsBusy(brain) then
			humanoid:MoveTo(distance < 8 and standOff(fight, botRoot.Position, myRoot.Position, 9) or botRoot.Position)
		end
		return
	end

	-- DEFENCE: it sees what you throw (your Nightmare's ActionSeq), and after its reaction time
	-- guards it at the right height, or slips it and comes back with a counter
	local seq = mine:GetAttribute("ActionSeq") or 0
	if seq ~= fight.Seen then
		fight.Seen = seq
		local action = tostring(mine:GetAttribute("ActionName") or "")
		local isStrike = action:sub(1, 3) == "UG_" and action ~= "UG_Feint" and action:sub(1, 8) ~= "UG_Intro" and action:sub(1, 10) ~= "UG_Victory"
			or action:sub(1, 5) == "Rage_" or action:sub(1, 5) == "Beast" or action == "Gym_Roundhouse"
		if isStrike and distance <= reach + 3 then
			local low = action == "UG_LiverHook" or action == "UG_BodyBlast"
			local roll = math.random()
			task.delay(def.Reaction * (0.8 + math.random() * 0.4), function()
				if fights[fight.Player] ~= fight or fight.State ~= "Live" or bot:GetAttribute("Ragdolled") then
					return
				end
				if roll < def.Slip then
					fight.Queue = {}
					fightService:Dodge(bot :: any, ({ "Left", "Right", "Back" })[math.random(1, 3)])
					-- (out of the slip: the counter)
					task.delay(0.32, function()
						if fights[fight.Player] == fight and fight.State == "Live" then
							fight.Queue = { "L", "L" }
						end
					end)
				elseif roll < def.Slip + def.Guard then
					fight.Queue = {}
					fightService:Guard(bot :: any, true, low)
					task.delay(0.55 + math.random() * 0.3, function()
						fightService:Guard(bot :: any, false)
					end)
				end
			end)
		end
	end
	if services.BlockService:IsHolding(bot) then
		humanoid:MoveTo(botRoot.Position)
		return
	end

	-- OFFENCE: a string from its list when it's in range, has the breath and it's time
	if #fight.Queue > 0 then
		if not ai:IsBusy(brain) then
			local key = table.remove(fight.Queue, 1)
			if not fightService:BotPress(bot, key) then
				fight.Queue = {}
			end
		end
	elseif distance <= reach and now >= fight.NextAttackAt and state and not state.Gassed and state.Stamina >= 30 and not ai:IsBusy(brain) then
		local pick = def.Strings[math.random(1, #def.Strings)]
		for i = 1, #pick do
			table.insert(fight.Queue, pick:sub(i, i))
		end
		fight.NextAttackAt = now + (1.6 - def.Aggression) * (0.7 + math.random() * 0.6) + #pick * 0.35
	end

	-- FOOTWORK: walk you down, give ground when you're on top of it, circle at range
	if ai:IsBusy(brain) then
		return
	end
	if distance > reach then
		humanoid:MoveTo(myRoot.Position - dir * (reach * 0.7))
	elseif distance < reach * 0.45 then
		humanoid:MoveTo(botRoot.Position - dir * 4)
	elseif now >= (fight.CircleAt or 0) then
		fight.CircleAt = now + 0.8 + math.random() * 0.8
		local right = dir:Cross(Vector3.yAxis)
		humanoid:MoveTo(botRoot.Position + right * (math.random() < 0.5 and -3 or 3))
	end
end

-- won: true / false / nil (a draw); why: "KO" / "TKO" / "Decision" / "Left" / "Error"
function UGChallengeService:Finish(fight, won: boolean?, why: string)
	local player = fight.Player
	if fight.Done then
		return
	end
	fight.Done = true
	fight.State = "Ended"
	local services = self.Services
	local def = fight.Def
	-- the result
	if player.Parent and why ~= "Error" and why ~= "Left" then
		local profile = services.PlayerDataService:Get(player)
		local career = profile and profile.Underground
		if won then
			local first = career and (career.ChallengeBest or 0) < fight.Index
			if career and first then
				career.ChallengeBest = fight.Index
				profile.Coins = (profile.Coins or 0) + def.Prize
				services.NightmareBuildService:PushState(player)
			end
			banner(self, player, ("YOU BEAT %s"):format(def.Name), ("%s%s"):format(why == "Decision" and "on the bell" or ("by " .. why), first and ("  ·  +" .. def.Prize .. " coins") or ""))
			if first and fight.Index == #LADDER then
				for _, other in Players:GetPlayers() do
					services.DuelService.DuelEvent:FireClient(other, "RequestResult", { Text = ("%s HAS BEATEN IRONJAW: the Champion's Challenge is conquered!"):format(string.upper(player.DisplayName)) })
				end
			end
			-- (a champion of the ladder celebrates like one)
			local body = services.NightmareSpawnService:GetNightmare(player)
			local brain = body and services.NightmareAIService:GetBrainByModel(body)
			local UGCosmetics = require(Shared:WaitForChild("UGCosmetics"))
			local pose = UGCosmetics.VictoryFor(profile)
			if brain and not body:GetAttribute("Ragdolled") then
				services.NightmareAIService:PlayAction(brain, pose.Clip, 0, pose.Duration)
			end
		elseif won == false then
			banner(self, player, ("%s WINS"):format(def.Name), why == "Decision" and "on the bell: try again" or ("by " .. why .. ": try again"))
			-- (it steps back from you first, then has its moment)
			local bot, mine = fight.Bot, fight.Mine
			local botRoot, myRoot = bot and bot.PrimaryPart, mine and mine.PrimaryPart
			local botHumanoid = bot and bot:FindFirstChildOfClass("Humanoid")
			if botRoot and myRoot and botHumanoid then
				local ai, brain = services.NightmareAIService, fight.Brain
				task.spawn(function()
					-- (the punch it was throwing comes to its end, then it walks, and once it is there it celebrates)
					local ends, walked = os.clock() + 1.6, 0
					while bot.Parent and brain and walked < 1.4 and (walked > 0 or os.clock() < ends) do
						if not ai:IsBusy(brain) then
							-- (from where you are now: you may still be falling past it)
							local spot = standOff(fight, botRoot.Position, myRoot.Position, 8)
							botHumanoid:MoveTo(spot)
							ai:Face(brain, myRoot.Position)
							walked += 0.1
							if walked > 0.5 and ((spot - botRoot.Position) * Vector3.new(1, 0, 1)).Magnitude < 1.2 then
								break
							end
						end
						task.wait(0.1)
					end
					if brain and bot.Parent and not bot:GetAttribute("Ragdolled") then
						botHumanoid:MoveTo(botRoot.Position)
						ai:PlayAction(brain, "UG_Victory", 0, 2.6)
					end
				end)
			end
		else
			banner(self, player, "A DRAW", "level at the bell")
		end
	end
	send(self, fight, "Ended")
	task.delay(why == "Error" and 0 or CH.ResultsTime, function()
		self:Cleanup(fight)
	end)
end

-- Gave up (the fight menu's FORFEIT: DuelService:Forfeit): a loss.
function UGChallengeService:Forfeit(player: Player)
	local fight = fights[player]
	if fight and not fight.Done then
		self:Finish(fight, false, "Forfeit")
	end
end

function UGChallengeService:Cleanup(fight)
	local player = fight.Player
	local services = self.Services
	if fights[player] == fight then
		fights[player] = nil
	end
	if fight.Bot then
		services.UndergroundFightService:UnregisterBot(fight.Bot)
		services.NightmareAIService:Unregister(fight.Bot)
		fight.Bot:Destroy()
	end
	if fight.Key then
		services.UndergroundService:ReleaseArena(fight.Key)
	end
	if not player.Parent then
		return
	end
	services.PossessionService:End(player, "MatchOver")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character then
		character:SetAttribute("DuelId", nil)
		character:SetAttribute("DuelSide", nil)
	end
	if root then
		root.Anchored = false
		character:PivotTo(services.DistrictService:Arrival())
	end
	services.NightmareSpawnService:ForceSpawn(player, nil) -- (a fresh one at full health, out of the ring)
	services.DuelService.DuelEvent:FireClient(player, "State", { State = "None" })
end

------------------------------------------------------------------------------------------
-- Requests and the clock
------------------------------------------------------------------------------------------
-- Studio (DevBridge): set how far up the ladder a test player has got ("Best", n), so any rung
-- can be fought in a test.
function UGChallengeService:Dev(player: Player, what: string, value)
	if not RunService:IsStudio() then
		return nil
	end
	local profile = self.Services.PlayerDataService:Get(player)
	if what == "Best" and profile then
		profile.Underground = profile.Underground or {}
		profile.Underground.ChallengeBest = math.clamp(tonumber(value) or 0, 0, #LADDER)
		return profile.Underground.ChallengeBest
	end
	return nil
end

function UGChallengeService:Request(player: Player, action, index)
	if action == "State" then
		return self:State(player)
	elseif action == "Fight" then
		return self:Fight(player, index)
	end
	return { Ok = false, Error = "Unknown request." }
end

function UGChallengeService:Start()
	local fightService = self.Services.UndergroundFightService
	-- a TKO (the third knockdown, or floored with nothing left) ends it
	fightService.KnockdownHook = function(_attacker, target, rule)
		for _, fight in fights do
			if fight.State == "Live" and rule and rule.TKO then
				if target == fight.Bot then
					self:Finish(fight, true, "TKO")
				elseif target == fight.Mine then
					self:Finish(fight, false, "TKO")
				end
			elseif fight.State == "Live" and (target == fight.Bot or target == fight.Mine) then
				banner(self, fight.Player, "KNOCKDOWN!", target == fight.Bot and fight.Def.Name .. " is down" or "you're down: get up!")
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		local fight = fights[player]
		if fight then
			self:Finish(fight, nil, "Left")
		end
	end)
	local step = 0
	RunService.Heartbeat:Connect(function(dt)
		step += dt
		if step < 0.1 then
			return
		end
		step = 0
		local now = os.clock()
		for player, fight in fights do
			if fight.State == "Live" and not fight.Done then
				local mine = fight.Mine
				local myHumanoid = mine and mine.Parent and mine:FindFirstChildOfClass("Humanoid")
				local botHumanoid = fight.Bot and fight.Bot.Parent and fight.Bot:FindFirstChildOfClass("Humanoid")
				if not player.Parent then
					self:Finish(fight, nil, "Left")
				elseif not botHumanoid or botHumanoid.Health <= 0 or fight.Bot:GetAttribute("UGKO") then
					self:Finish(fight, true, "KO")
				elseif not myHumanoid or myHumanoid.Health <= 0 or mine:GetAttribute("UGKO") then
					self:Finish(fight, false, "KO")
				elseif now >= fight.EndsAt then
					local a = myHumanoid.Health / myHumanoid.MaxHealth
					local b = botHumanoid.Health / botHumanoid.MaxHealth
					local result: boolean? = nil
					if math.abs(a - b) >= 0.02 then
						result = a > b
					end
					self:Finish(fight, result, "Decision")
				else
					local ok, err = pcall(self.Think, self, fight, now)
					if not ok then
						warn("[UGChallengeService] champion: " .. tostring(err))
					end
				end
			end
		end
	end)
end

return UGChallengeService
