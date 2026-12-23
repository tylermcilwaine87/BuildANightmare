local P = game.Players.LocalPlayer
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
if _G.BODY then m = workspace:FindFirstChild(_G.BODY, true) end -- (some other body: a boss)
local cam = workspace.CurrentCamera
cam.CameraType = Enum.CameraType.Scriptable
local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
local hidden = {}
for _, g in P.PlayerGui:GetChildren() do if g:IsA("ScreenGui") and g.Enabled then g.Enabled = false; table.insert(hidden, g) end end
local t0 = os.clock()
local smoothDir = nil
local floorY = nil -- (_G.CAM_FLOOR: anywhere but the gait floor, e.g. a ring: the eye stays over the floor under it now)
if _G.CAM_FLOOR then
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = { m }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -30, 0), rp)
	floorY = hit and hit.Position.Y
end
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
	smoothDir = smoothDir and (root.CFrame.UpVector.Y > 0.9 and _G.CAM_HOLD ~= true and smoothDir:Lerp(side, 0.05) or smoothDir) or side -- (held while it is down)
	cam.FieldOfView = _G.CAM_FOV or 40
	local eye = p + smoothDir * (_G.CAM_DIST or 14) + Vector3.new(0, -1.5, 0)
	if p.Y > 595 then eye = Vector3.new(eye.X, math.max(eye.Y, 602.6) + (_G.CAM_UP or 0), eye.Z) end -- (over the gait floor: not under it when the body is down)
	if floorY then
		cam.CFrame = CFrame.lookAt(Vector3.new(eye.X, floorY + 2 + (_G.CAM_UP or 0), eye.Z), Vector3.new(p.X, math.max(p.Y - (_G.CAM_LOOK or 2.2), floorY + 1.2), p.Z))
		return
	end
	cam.CFrame = CFrame.lookAt(eye, Vector3.new(p.X, math.max(p.Y - (_G.CAM_LOOK or 2.2), p.Y > 595 and 602.2 or -math.huge), p.Z))
end)
print("[GAITV] camera on")
