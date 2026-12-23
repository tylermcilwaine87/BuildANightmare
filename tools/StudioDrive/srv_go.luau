local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
local h = m:FindFirstChildOfClass("Humanoid")
local root = m.PrimaryPart
-- (the AI leaves its facing lock on: driven by hand it would walk sideways and backwards)
if not _G.KEEP_AI then for _, a in root:GetChildren() do if a:IsA("AlignOrientation") then a.Enabled = false end end h.AutoRotate = true end
print("[ROOTJ] server owner", tostring(root:GetNetworkOwner()), root:CanSetNetworkOwnership())
local o = root.Position
h.WalkSpeed = _G.WS or 6
h:MoveTo(o + Vector3.new(0, 0, -60))
