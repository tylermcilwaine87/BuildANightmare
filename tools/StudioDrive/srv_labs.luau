-- server: two brainless copies of each boss in _G.LABS (all four), side by side on the gait floor, named
-- "LabBoss_<BossId>_<1|2>", so cli_bossdeep can play all their clips at once. [LABS]
local P = game.Players:GetPlayers()[1]
for _, x in workspace:GetChildren() do if x.Name:find("^LabBoss") then x:Destroy() end end
local floor = workspace:FindFirstChild("GaitFloor") or Instance.new("Part")
floor.Name = "GaitFloor"; floor.Anchored = true; floor.Size = Vector3.new(400, 2, 400); floor.CFrame = CFrame.new(0, 600, 0); floor.Material = Enum.Material.SmoothPlastic; floor.Color = Color3.fromRGB(120, 120, 130); floor.Parent = workspace
local defs = require(game.ReplicatedStorage.Shared.BossDefinitions)
for b, id in _G.LABS or { "ScrapTitan", "StormBeast", "MirrorWarden", "AbyssalMaw" } do
	local def, module = defs.Get(id), nil
	for _, d in game.ServerScriptService:GetDescendants() do if d.Name == id and d:IsA("ModuleScript") then module = d end end
	for i = 1, 2 do
		local m, hip = require(module).BuildModel(CFrame.new((b - 2.5) * 45, 601, (i - 1.5) * 45), def.HitboxSize)
		m.Name = "LabBoss_" .. id .. "_" .. i
		local h = Instance.new("Humanoid"); h.RigType = Enum.HumanoidRigType.R15; h.HipHeight = hip; h.MaxHealth = 4000; h.Health = 4000; h.WalkSpeed = def.WalkSpeed
		h.BreakJointsOnDeath = false; h.RequiresNeck = false; h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff; h.Parent = m
		for _, s in { "FallingDown", "Ragdoll", "Climbing", "Seated" } do h:SetStateEnabled(Enum.HumanoidStateType[s], false) end
		for k, v in { DisplayName = "Lab", BossId = id, Phase = 1, ActionSeq = 0, KnockbackImmune = true } do m:SetAttribute(k, v) end
		m.Parent = workspace
		game:GetService("CollectionService"):AddTag(m, "Enemy")
		m.PrimaryPart:SetNetworkOwner(nil)
	end
end
P.Character:PivotTo(CFrame.new(0, 606, 0))
local nm = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P); if nm then nm:PivotTo(CFrame.new(0, 606, 60)) end
print("[LABS] up")
