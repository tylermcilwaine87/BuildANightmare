-- server: puts the champion (winded, so it won't swing) in front of the player's fighter in the running
-- Underground fight, and logs what the player's own inputs do for 9 s. [UP]
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local mine = B:Invoke("NightmareSpawnService", "GetNightmare", P)
local bot
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x ~= mine and x:GetAttribute("DuelId") == mine:GetAttribute("DuelId") and x:FindFirstChild("HumanoidRootPart") and not game.Players:GetPlayerFromCharacter(x) then bot = x end end
task.spawn(function()
	local a, b = mine.PrimaryPart, bot.PrimaryPart
	local h = bot:FindFirstChildOfClass("Humanoid"); h.Health = h.MaxHealth
	local t0, seq, hp, was = os.clock(), mine:GetAttribute("ActionSeq"), h.Health, false
	local place = 0
	print("[UP] watching")
	while os.clock() - t0 < 9 do
		if os.clock() >= place and not bot:GetAttribute("Gripped") and not bot:GetAttribute("Ragdolled") then
			-- (kept in front, in reach: this is about the inputs, not the chase)
			place = os.clock() + 0.4
			B:Invoke("UndergroundFightService", "DevState", bot, 20)
			bot:PivotTo(CFrame.lookAt(a.Position + a.CFrame.LookVector * Vector3.new(1, 0, 1) * 5.5, a.Position))
		end
		local s = mine:GetAttribute("ActionSeq")
		if s ~= seq then seq = s; print(string.format("[UP] %.2f", os.clock() - t0), "mine:", mine:GetAttribute("ActionName")) end
		local g = bot:GetAttribute("Gripped") == true
		if g ~= was then was = g; print(string.format("[UP] %.2f", os.clock() - t0), g and "GRIPPED" or "let go") end
		if h.Health < hp - 0.5 then print(string.format("[UP] %.2f", os.clock() - t0), "champion -" .. math.floor(hp - h.Health)); end
		hp = h.Health
		task.wait()
	end
	print("[UP] done, down:", bot:GetAttribute("Ragdolled") == true)
end)
