-- client: one leg (_G.TRACK_LEG, "R") for _G.TRACK_N frames (50): root-relative ankle z (ahead -), its height and
-- the toes' height over the floor under them, the foot's pitch (toes up +), the knee's bend. Prints [AT]
local P = game.Players.LocalPlayer
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local root = m:FindFirstChild("HumanoidRootPart")
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local s = _G.TRACK_LEG or "R"
local function fr(j) return j.C0 * j.Transform * j.C1:Inverse() end
local toe, sole = m:GetAttribute("ToeLength") or 1, (m:GetAttribute("AnkleOffset") - m:GetAttribute("FootOffset")).Y
local rows, n, last = {}, 0, nil
local floorY = 601
game:GetService("RunService"):BindToRenderStep("AnkTrace", Enum.RenderPriority.Last.Value + 53, function(dt)
	n += 1
	local a = root.CFrame * fr(mot.Joint_Core) * fr(mot.Joint_Legs) * fr(mot["Sub_Legs_" .. s]) * fr(mot["Knee_" .. s]) * fr(mot["Ankle_" .. s])
	local p = root.CFrame:PointToObjectSpace(a.Position)
	local tip = a:PointToWorldSpace(Vector3.new(0, -sole, -toe))
	local _, k = mot["Knee_" .. s].Transform:ToAxisAngle()
	table.insert(rows, string.format("%.2f/%.2f/%.2f/%+.0f/%.0f/%.2f", p.Z, a.Position.Y - floorY - sole, tip.Y - floorY, math.deg(math.asin(a.LookVector.Y)), math.deg(k), last and (Vector3.new(a.Position.X - last.X, 0, a.Position.Z - last.Z)).Magnitude or 0))
	last = a.Position
	if n >= (_G.TRACK_N or 50) then
		game:GetService("RunService"):UnbindFromRenderStep("AnkTrace")
		for i = 1, #rows, 10 do print("[AT]", table.concat(rows, "  ", i, math.min(i + 9, #rows))) end
	end
end)
