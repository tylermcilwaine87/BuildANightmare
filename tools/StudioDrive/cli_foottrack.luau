local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot = m:GetAttribute("FootOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = { m, P.Character }
local t0, rows, last = os.clock(), {}, nil
RS:BindToRenderStep("FootTrack", Enum.RenderPriority.Last.Value + 50, function(dt)
	local v = root.AssemblyLinearVelocity
	local sp = Vector3.new(v.X, 0, v.Z).Magnitude
	if os.clock() - t0 > (_G.TRACK_AFTER or 2) and sp > (_G.TRACK_MINSP or 3) and #rows < 90 then
		local base = root.CFrame * fr(mot.Joint_Core) * fr(mot.Joint_Legs)
		local f = (base * fr(mot["Sub_Legs_" .. (_G.TRACK_LEG or "L")]) * CFrame.new(foot)).Position
		local hit = workspace:Raycast(f + Vector3.new(0, 3, 0), Vector3.new(0, -10, 0), params)
		local h = hit and (f.Y - hit.Position.Y) or 99
		local dw = last and (Vector3.new(f.X, 0, f.Z) - last).Magnitude or 0
		last = Vector3.new(f.X, 0, f.Z)
		local lp = root.CFrame:PointToObjectSpace(f)
		table.insert(rows, string.format("%d h%.2f dw%.3f lz%.2f T%.2f", #rows, h, dw, lp.Z, mot["Sub_Legs_" .. (_G.TRACK_LEG or "L")].Transform.Y))
	end
	if #rows >= 90 then
		RS:UnbindFromRenderStep("FootTrack")
		for i = 1, 90, 6 do print("[FTRK]", table.concat(rows, " | ", i, math.min(i + 5, 90))) end
	end
end)
