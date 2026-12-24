-- server: on the Lab_ body, an idle habit begun and cut off part way by a real blow, then by a real order to walk; and the
-- blow and the walk alone, from standing, to compare. The client (cli_habitstop.luau) watches. [HSTOP]
local m; for _, x in workspace:GetDescendants() do if x:IsA("Model") and x.Name:find("^Lab_") then m = x break end end
local h, root = m:FindFirstChildOfClass("Humanoid"), m.PrimaryPart
local remote = require(game.ReplicatedStorage.Shared.Net).Get("CombatFeedback")
local HABITS = { "Idle_ShadowTentacle", "Idle_ObsidianHeart", "Idle_FrostHorns" }
local home, side = root.Position, 1
local function blow() remote:FireAllClients("Damage", { Target = m, Amount = math.floor(h.MaxHealth * 0.15), Position = root.Position, Dir = -root.CFrame.LookVector, React = "Heavy", Heavy = true }) end
local function walk() side = -side h.WalkSpeed = 8 h:MoveTo(home + Vector3.new(0, 0, 9 * side)) end
task.spawn(function()
	task.wait(1)
	for _, way in { { "blow", blow }, { "walk", walk } } do
		for i = 0, #HABITS do
			if i > 0 then m:SetAttribute("PlayHabit", HABITS[i]) task.wait(0.9) end
			m:SetAttribute("HabitStop", (i > 0 and HABITS[i] .. " cut by a " or "standing, a ") .. way[1])
			way[2]()
			task.wait(3)
			m:SetAttribute("HabitStop", nil)
			task.wait(1)
		end
	end
	m:SetAttribute("HabitStop", "done")
end)
