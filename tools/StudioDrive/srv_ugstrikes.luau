-- server: in the Underground champion fight that's on (srv_ugthrow.luau starts one), the player's fighter throws every
-- strike of the ring, _G.US_ROUNDS times each, at the champion standing winded _G.US_GAP studs off (root to root).
-- cli_strikegap.luau counts which touch. [US]
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local function call(s, f, ...) return B:Invoke(s, f, ...) end
local mine, bot = call("NightmareSpawnService", "GetNightmare", P), nil
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x ~= mine and x:GetAttribute("DuelId") == mine:GetAttribute("DuelId") and x:FindFirstChild("HumanoidRootPart") and not game.Players:GetPlayerFromCharacter(x) then bot = x end end
local mid = (mine.PrimaryPart.Position + bot.PrimaryPart.Position) / 2
-- (the part combinations, SL.. ZL.. TL.., need a biting, an electric and a tentacle part: only the abilities are looked at)
if _G.US_PARTS then mine:SetAttribute("Ability1Id", "ChargedBite") mine:SetAttribute("Ability2Id", "TentacleLash") end
task.spawn(function()
	local landed, thrown, refused = {}, 0, 0
	for _ = 1, _G.US_ROUNDS or 2 do
		for _, seq in _G.US_SEQS or { "L", "LL", "LLL", "LLLL", "H", "LH", "LLLH", "LHH", "LHLH", "LHLHH", "HH" } do
			if not bot.Parent or not bot:FindFirstChildOfClass("Humanoid") then print("[US] the fight ended: start a fresh Play") break end
			for _, x in { mine, bot } do local h = x:FindFirstChildOfClass("Humanoid") h.Health = h.MaxHealth end
			for _ = 1, 40 do if not mine:GetAttribute("Ragdolled") and not bot:GetAttribute("Ragdolled") then break end task.wait(0.1) end
			call("UndergroundFightService", "DevState", bot, 20)
			call("PossessionService", "AllowBurst", mine, 2)
			local a, b = mine.PrimaryPart, bot.PrimaryPart
			mine:PivotTo(CFrame.lookAt(Vector3.new(mid.X, a.Position.Y, mid.Z), Vector3.new(b.Position.X, a.Position.Y, b.Position.Z + 0.01)))
			task.wait(0.25)
			bot:PivotTo(CFrame.lookAt(a.Position + a.CFrame.LookVector * Vector3.new(1, 0, 1) * (_G.US_GAP or 7), a.Position))
			task.wait(0.25)
			local h = bot:FindFirstChildOfClass("Humanoid")
			local h0 = h.Health
			-- (_G.US_MOVE = "back" / "side" / "in": the champion walking that way, 14 studs/s, from before the strike till it lands)
			if _G.US_MOVE then
				local f = bot.PrimaryPart.CFrame
				local way = _G.US_MOVE == "side" and f.RightVector or _G.US_MOVE == "in" and f.LookVector or -f.LookVector
				local from = bot.PrimaryPart.Position
				local walk = game:GetService("RunService").Heartbeat:Connect(function() h.WalkSpeed = 14 h:MoveTo(from + way * 40) end)
				task.delay(0.9, function() walk:Disconnect() h:MoveTo(bot.PrimaryPart.Position) end)
				task.delay(0.45, function() local d = (bot.PrimaryPart.Position - from).Magnitude _G.US_WENT = (_G.US_WENT or 0) + d print(string.format("[US] %s: gone %.1f, speed %.0f, state %s", seq, d, bot.PrimaryPart.AssemblyLinearVelocity.Magnitude, h:GetState().Name)) end)
				task.wait(0.2)
			end
			if call("UndergroundFightService", "DevThrow", P, seq) then thrown += 1 else refused += 1 end
			task.wait(1.15)
			landed[seq] = (landed[seq] or 0) + (h.Health < h0 and 1 or 0)
		end
	end
	local o = {} for q, n in landed do table.insert(o, q .. " " .. n) end table.sort(o)
	if _G.US_WENT then print(string.format("[US] the champion had gone %.1f studs 0.45 s on (mean)", _G.US_WENT / math.max(thrown, 1))) _G.US_WENT = nil end
	print("[US] thrown", thrown, "refused", refused, "| landed:", table.concat(o, ", "))
end)
