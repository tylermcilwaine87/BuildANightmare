-- client: the camera set where the lab boss (srv_titan, WALK) next turns a corner: 26 studs off, low, for 14 s; prints [CCAM] as it turns
local RS = game:GetService("RunService")
local m = workspace:FindFirstChild("LabBoss", true)
local root, cam, t0 = m.PrimaryPart, workspace.CurrentCamera, os.clock()
_G.CAM_SECONDS = 0
local look, turned = root.CFrame.LookVector, false
RS:BindToRenderStep("CornerCam", Enum.RenderPriority.Last.Value + 90, function()
	cam.CameraType = Enum.CameraType.Scriptable
	local p = Vector3.new(root.Position.X, 601 + 5, root.Position.Z)
	cam.CFrame = CFrame.lookAt(p + Vector3.new(19, 6, 19), p)
	if not turned and root.CFrame.LookVector:Dot(look) < 0.97 then turned = true print("[CCAM] turning", os.clock() - t0) end
	if os.clock() - t0 > 14 then RS:UnbindFromRenderStep("CornerCam") end
end)
