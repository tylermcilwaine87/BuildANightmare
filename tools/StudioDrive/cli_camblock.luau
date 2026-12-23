-- client: gives the game its own camera back, then lists what stands between it and your fighter. [CB]
_G.CAM_ID = (_G.CAM_ID or 0) + 1
local cam = workspace.CurrentCamera
cam.CameraType = Enum.CameraType.Custom
cam.FieldOfView = 74
task.wait(1.5)
local s = cam.CameraSubject
print("[CB] subject", s and s:GetFullName(), "camera", cam.CFrame.Position, "fighter", s and s:IsA("Humanoid") and s.RootPart.Position)
if s and s:IsA("Humanoid") then
	local r = s.RootPart.Position
	for dx = -2, 2, 2 do for dy = -4, 6, 2 do
		local p = r + cam.CFrame.RightVector * dx + Vector3.new(0, dy, 0)
		for _, x in cam:GetPartsObscuringTarget({ p }, { s.Parent, game.Players.LocalPlayer.Character }) do
			print("[CB]", dx, dy, x:GetFullName(), x.Size, "alpha", x.Transparency, x.LocalTransparencyModifier)
		end
	end end
end
print("[CB] done")
