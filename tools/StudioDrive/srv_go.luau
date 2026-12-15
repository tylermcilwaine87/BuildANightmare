local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
local h = m:FindFirstChildOfClass("Humanoid")
local root = m.PrimaryPart
print("[ROOTJ] server owner", tostring(root:GetNetworkOwner()), root:CanSetNetworkOwnership())
local o = root.Position
h.WalkSpeed = _G.WS or 6
h:MoveTo(o + Vector3.new(0, 0, -60))
