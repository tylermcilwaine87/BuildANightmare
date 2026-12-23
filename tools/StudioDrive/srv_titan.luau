-- server: a boss with no brain on the gait floor (_G.BOSS, ScrapTitan), named "LabBoss", to walk, pose and
-- break by hand. _G.WALK = true walks it round and round. The player's own body is put out of the way.
local id = _G.BOSS or "ScrapTitan"
local P = game.Players:GetPlayers()[1]
local old = workspace:FindFirstChild("LabBoss"); if old then old:Destroy() end
local floor = workspace:FindFirstChild("GaitFloor") or Instance.new("Part")
floor.Name = "GaitFloor"; floor.Anchored = true; floor.Size = Vector3.new(400, 2, 400); floor.CFrame = CFrame.new(0, 600, 0); floor.Material = Enum.Material.SmoothPlastic; floor.Color = Color3.fromRGB(120, 120, 130); floor.Parent = workspace
local defs = require(game.ReplicatedStorage.Shared.BossDefinitions)
local def = defs.Get(id)
local module; for _, d in game.ServerScriptService:GetDescendants() do if d.Name == id and d:IsA("ModuleScript") then module = d end end
local m, hip = require(module).BuildModel(CFrame.new(0, 601, 0), def.HitboxSize)
m.Name = "LabBoss"
local h = Instance.new("Humanoid"); h.RigType = Enum.HumanoidRigType.R15; h.HipHeight = hip; h.MaxHealth = 4000; h.Health = 4000; h.WalkSpeed = def.WalkSpeed
h.BreakJointsOnDeath = false; h.RequiresNeck = false; h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff; h.Parent = m
for _, s in { "FallingDown", "Ragdoll", "Climbing", "Seated" } do h:SetStateEnabled(Enum.HumanoidStateType[s], false) end
for k, v in { DisplayName = "Lab", BossId = id, Phase = 1, ActionSeq = 0, KnockbackImmune = true } do m:SetAttribute(k, v) end
m.Parent = workspace
game:GetService("CollectionService"):AddTag(m, "Enemy")
m.PrimaryPart:SetNetworkOwner(nil)
P.Character:PivotTo(CFrame.new(-60, 606, 60))
local nm = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P); if nm then nm:PivotTo(CFrame.new(-70, 606, 70)) end
print("[LAB]", id, "standing", h.HipHeight)
-- (it comes round as it does in a fight: Bosses/Turning)
local turning = require(module.Parent.Turning).new(m, h, m.PrimaryPart, _G.TURN_RATE or def.TurnRate or 200)
if _G.WALK then task.spawn(function()
	local pts = { Vector3.new(0, 0, -45), Vector3.new(40, 0, -45), Vector3.new(40, 0, 20), Vector3.new(0, 0, 20) }
	local i = 0
	while m.Parent do
		i = i % #pts + 1
		local goal = pts[i] + Vector3.new(0, 601, 0)
		turning:Toward(goal)
		repeat h.WalkSpeed = (_G.WALK_SPEED or def.WalkSpeed) * turning:Pace(); h:MoveTo(goal); task.wait(0.1) until not m.Parent or not _G.WALK or ((m.PrimaryPart.Position - pts[i]) * Vector3.new(1, 0, 1)).Magnitude < 4
		if not _G.WALK then h:MoveTo(m.PrimaryPart.Position) break end
	end
end) end
