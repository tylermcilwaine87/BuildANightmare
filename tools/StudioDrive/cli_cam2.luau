local P = game.Players.LocalPlayer
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local cam = workspace.CurrentCamera
cam.CameraType = Enum.CameraType.Scriptable
local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
local hidden = {}
for _, g in P.PlayerGui:GetChildren() do if g:IsA("ScreenGui") and g.Enabled then g.Enabled = false; table.insert(hidden, g) end end
local t0 = os.clock()
local smoothDir = nil
_G.CAM_ID = (_G.CAM_ID or 0) + 1; local myId = _G.CAM_ID
local c; c = game:GetService("RunService").RenderStepped:Connect(function()
	if _G.CAM_ID ~= myId then c:Disconnect(); return end
	if os.clock() - t0 > (_G.CAM_SECONDS or 40) then c:Disconnect(); cam.CameraType = Enum.CameraType.Custom; for _, g in hidden do g.Enabled = true end; return end
	local p = root.Position
	local look = root.CFrame.LookVector
	local side = Vector3.new(-look.Z, 0, look.X).Unit
	-- (_G.CAM_ANGLE: degrees round from the side view toward the front; _G.CAM_DIST)
	local a = math.rad(_G.CAM_ANGLE or 0)
	side = (side * math.cos(a) + look * math.sin(a)).Unit
	smoothDir = smoothDir and smoothDir:Lerp(side, 0.05) or side
	cam.FieldOfView = _G.CAM_FOV or 40
	cam.CFrame = CFrame.lookAt(p + smoothDir * (_G.CAM_DIST or 14) + Vector3.new(0, -1.5, 0), p + Vector3.new(0, -2.2, 0))
end)
print("[GAITV] camera on")
