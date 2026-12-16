-- client: for _G.WATCH_SECONDS, the test body's biggest head and core turn and core shift (prints [HW])
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local head, core, shift, t0, base = 0, 0, 0, os.clock(), nil
RS:BindToRenderStep("HeadWatch", Enum.RenderPriority.Last.Value + 50, function()
	local h = mot.Joint_Head and mot.Joint_Head.Transform
	if h then local _, a = h:ToAxisAngle(); head = math.max(head, math.deg(math.abs(a))) end
	local c = mot.Joint_Core.Transform
	local body = mot.Joint_Core.Part1
	local rel = m.PrimaryPart.CFrame:ToObjectSpace(body.CFrame)
	local tilt = math.deg(math.acos(math.clamp(rel.UpVector.Y, -1, 1)))
	core = math.max(core, tilt)
	base = base or c.Position
	shift = math.max(shift, (c.Position - base).Magnitude)
	if os.clock() - t0 > (_G.WATCH_SECONDS or 2) then
		RS:UnbindFromRenderStep("HeadWatch")
		print("[HW]", _G.HW_LABEL or "", string.format("head %.0f deg torso tilt %.0f deg core shift %.2f", head, core, shift))
	end
end)
