-- client: for _G.WATCH_SECONDS, the test body's leg joint angles and planted-foot drift (prints [RW])
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot = m:GetAttribute("FootOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
local start, maxAng, maxDrift, maxCore, t0 = {}, {}, {}, 0, os.clock()
RS:BindToRenderStep("ReactWatch", Enum.RenderPriority.Last.Value + 50, function()
	local base = root.CFrame * fr(mot.Joint_Core) * fr(mot.Joint_Legs)
	maxCore = math.max(maxCore, mot.Joint_Core.Transform.Position.Magnitude)
	for _, s in { "R", "L", "FR", "FL", "BR", "BL" } do
		local j = mot["Sub_Legs_" .. s]
		if j then
			local _, ang = j.Transform:ToAxisAngle()
			maxAng[s] = math.max(maxAng[s] or 0, math.deg(math.abs(ang)))
			local f = (base * fr(j) * CFrame.new(foot)).Position
			start[s] = start[s] or f
			maxDrift[s] = math.max(maxDrift[s] or 0, (f - start[s]).Magnitude)
		end
	end
	if os.clock() - t0 > (_G.WATCH_SECONDS or 4) then
		RS:UnbindFromRenderStep("ReactWatch")
		local o = {}
		for s, a in maxAng do table.insert(o, string.format("%s maxAngle %.0f deg footDrift %.3f", s, a, maxDrift[s])) end
		table.insert(o, 1, _G.RW_LABEL or "")
		print("[RW]", table.concat(o, " | "), string.format("| core moved up to %.2f", maxCore))
	end
end)
