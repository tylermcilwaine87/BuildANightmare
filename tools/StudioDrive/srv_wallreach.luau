-- server: with a boss arena up (start a fight first): how far from the middle a body can stand before the wall, in 24
-- directions at chest height, against the radius the attacks are kept inside (ClampToArena: Radius - 3). Prints [WALL]
local boss for _, e in game:GetService("CollectionService"):GetTagged("Boss") do if e:IsDescendantOf(workspace) then boss = e end end
local P = game.Players:GetPlayers()[1]
local mine = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P)
local rp = RaycastParams.new() rp.FilterDescendantsInstances = { boss, P.Character, mine } rp.RespectCanCollide = true
local c, feet = _G.WALL_CENTER or boss.PrimaryPart.Position, P.Character.PrimaryPart.Position.Y
local out = {}
for a = 0, 345, 15 do
	local way = CFrame.Angles(0, math.rad(a), 0).LookVector
	local hit = workspace:Raycast(Vector3.new(c.X, feet, c.Z), way * 140, rp)
	table.insert(out, hit and string.format("%d:%.0f(%s)", a, hit.Distance, hit.Instance.Name) or a .. ":none")
end
print("[WALL]", boss:GetAttribute("BossId"), "from", c, table.concat(out, " "))
