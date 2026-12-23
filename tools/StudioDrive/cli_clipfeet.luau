-- client: from the test body's next clip start to its end (+0.5 s): each leg's biggest swing, and how far
-- each foot slid while ON THE FLOOR (within 0.05 of where it stood). Prints [CF]
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
if _G.BODY then m = workspace:FindFirstChild(_G.BODY, true) end -- (some other body: a boss)
local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local foot = m:GetAttribute("FootOffset")
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
local kneeAt, ankleAt = m:GetAttribute("KneeOffset"), m:GetAttribute("AnkleOffset")
local function footOf(base, s) -- (through the knee and ankle, when it has them)
	local function side(v) return s:sub(-1) == "L" and Vector3.new(-v.X, v.Y, v.Z) or v end
	local f, from = base * fr(mot["Sub_Legs_" .. s]), Vector3.zero
	if mot["Knee_" .. s] then f *= fr(mot["Knee_" .. s]); from = side(kneeAt) end
	if mot["Ankle_" .. s] then f *= fr(mot["Ankle_" .. s]); from = side(ankleAt) end
	return f:PointToWorldSpace(side(foot) - from)
end
local left = _G.CF_N or 1 -- (how many clips to report)
local c; c = m:GetAttributeChangedSignal("ActionSeq"):Connect(function()
	left -= 1
	if left <= 0 then c:Disconnect() end
	local name, dur = m:GetAttribute("ActionName"), m:GetAttribute("ActionDuration") or 1
	local t0, ang, slide, lifted, anchor, floorY, rows = os.clock(), {}, {}, {}, {}, nil, {}
	RS:BindToRenderStep("ClipFeet", Enum.RenderPriority.Last.Value + 52, function()
		local base = root.CFrame * fr(mot.Joint_Core) * fr(mot.Joint_Legs)
		for _, s in { "R", "L", "FR", "FL", "BR", "BL" } do
			local j = mot["Sub_Legs_" .. s]
			if j then
				local _, a = j.Transform:ToAxisAngle()
				ang[s] = math.max(ang[s] or 0, math.deg(math.abs(a)))
				local f = footOf(base, s)
				floorY = floorY or f.Y -- (where the feet stood when the clip began)
				if f.Y > floorY + 0.05 then
					lifted[s] = true; anchor[s] = nil -- (a swing: a new spot when it lands)
				else
					if not anchor[s] then anchor[s] = f end
					local d = Vector3.new(f.X - anchor[s].X, 0, f.Z - anchor[s].Z).Magnitude
					slide[s] = math.max(slide[s] or 0, d)
					if _G.CF_TRACE == s and d > 0.02 then table.insert(rows, string.format("%.2f:%.2f", os.clock() - t0, d)) end
				end
			end
		end
		if os.clock() - t0 > dur + 0.5 then
			RS:UnbindFromRenderStep("ClipFeet")
			local o = {}
			for s, a in ang do table.insert(o, string.format("%s swing %.0f slide %.3f%s", s, a, slide[s] or 0, lifted[s] and " (lifted)" or "")) end
			table.sort(o)
			print("[CF]", name, "|", table.concat(o, " | "))
			if #rows > 0 then print("[CF] trace", _G.CF_TRACE, table.concat(rows, " ", 1, math.min(#rows, 60))) end
		end
	end)
end)
print("[CF] armed")
