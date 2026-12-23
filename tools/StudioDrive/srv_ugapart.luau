-- server: for 40 s, every time a fighter in the Underground fight goes down: how far the other one is from it
-- while it lies there and once it is up. [APART]
local P = game.Players:GetPlayers()[1]
task.spawn(function()
	local mine = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P)
	local bot
	for _, x in workspace:GetDescendants() do if x:IsA("Model") and x.Name:find("^Champion_") then bot = x end end
	local function gap() return ((mine.PrimaryPart.Position - bot.PrimaryPart.Position) * Vector3.new(1, 0, 1)).Magnitude end
	for _, x in { mine, bot } do
		x:GetAttributeChangedSignal("Ragdolled"):Connect(function()
			local down = x:GetAttribute("Ragdolled")
			local row = {}
			for _ = 1, down and 7 or 5 do
				if not (mine.Parent and bot.Parent) or x:GetAttribute("Ragdolled") ~= down then break end
				table.insert(row, string.format("%.1f", gap()))
				task.wait(0.3)
			end
			print("[APART]", x == mine and "mine" or "bot", down and "down" or "up", table.concat(row, " "))
		end)
	end
end)
