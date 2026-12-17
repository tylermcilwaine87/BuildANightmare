-- client: for _G.FW_SECONDS from now: each leg's biggest swing, and how far
-- each foot slid while ON THE FLOOR (within 0.05 of where it stood). Prints [CF]
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot = m:GetAttribute("FootOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
task.spawn(function()
	-- (_G.FW_AFTER_UP: from when it gets up off the floor)
	if _G.FW_AFTER_UP then
		repeat task.wait() until m:GetAttribute("Ragdolled")
		repeat task.wait() until not m:GetAttribute("Ragdolled")
	end
	local name, dur = _G.FW_LABEL or "watch", (_G.FW_SECONDS or 5) - 0.5
	local t0, ang, slide, lifted, anchor, floorY, rows = os.clock(), {}, {}, {}, {}, nil, {}
	RS:BindToRenderStep("FeetWatch", Enum.RenderPriority.Last.Value + 52, function()
		local base = root.CFrame * fr(mot.Joint_Core) * fr(mot.Joint_Legs)
		for _, s in { "R", "L", "FR", "FL", "BR", "BL" } do
			local j = mot["Sub_Legs_" .. s]
			if j then
				local _, a = j.Transform:ToAxisAngle()
				ang[s] = math.max(ang[s] or 0, math.deg(math.abs(a)))
				local off = (s:sub(-1) == "L") and Vector3.new(-foot.X, foot.Y, foot.Z) or foot
				local f = (base * fr(j)):PointToWorldSpace(off)
				-- (the floor: under the root by its standing height, or where the feet stood when the clip
				-- began; a foot in the air at the start, a body getting up, set it too high)
				local hum = m:FindFirstChildOfClass("Humanoid")
				floorY = (_G.FW_AFTER_UP and hum) and (root.Position.Y - hum.HipHeight - root.Size.Y / 2) or floorY or f.Y
				if f.Y > floorY + 0.05 then
					lifted[s] = true; anchor[s] = nil -- (a swing: a new spot when it lands)
				else
					if not anchor[s] then anchor[s] = f end
					local d = Vector3.new(f.X - anchor[s].X, 0, f.Z - anchor[s].Z).Magnitude
					slide[s] = math.max(slide[s] or 0, d)
					if _G.CF_TRACE == s and math.abs(d - (rows.last or 0)) > 0.02 then rows.last = d; table.insert(rows, string.format("%.2f:%.2f", os.clock() - t0, d)) end
				end
			end
		end
		if os.clock() - t0 > dur + 0.5 then
			RS:UnbindFromRenderStep("FeetWatch")
			local o = {}
			for s, a in ang do table.insert(o, string.format("%s swing %.0f slide %.3f%s", s, a, slide[s] or 0, lifted[s] and " (lifted)" or "")) end
			table.sort(o)
			print("[CF]", name, "|", table.concat(o, " | "))
			if #rows > 0 then print("[CF] trace", _G.CF_TRACE, table.concat(rows, " ", 1, math.min(#rows, 60))) end
		end
	end)
end)
